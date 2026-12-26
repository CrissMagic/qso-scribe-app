part of 'review_audio_clip.dart';

Uint8List _reducePcm(
  Uint8List data,
  List<_ReviewNoiseReduction> filters,
  int totalFrames, {
  required bool finish,
}) {
  final samples = ByteData.sublistView(data);
  final stride = 2 * filters.length;
  final before = filters.first.written;
  final output = ByteData(data.length + filters.first.hop * stride);
  for (final (channel, filter) in filters.indexed) {
    void emit(double sample, int index) {
      // Apply a short edge ramp and a soft knee only near full scale.
      final edge = math.min(index, totalFrames - 1 - index);
      final tapered = sample * math.min(1.0, edge / filter.edgeFrames);
      final magnitude = tapered.abs();
      final limited = magnitude <= 30000
          ? tapered
          : tapered.sign *
                (30000 + 2767 * (magnitude - 30000) / (magnitude - 27233));
      output.setInt16(
        (index - before) * stride + channel * 2,
        limited.round(),
        Endian.little,
      );
    }

    for (var i = channel * 2; i < data.length; i += stride) {
      filter.addSample(samples.getInt16(i, Endian.little), totalFrames, emit);
    }
    if (finish) filter.finish(totalFrames, emit);
  }
  return output.buffer.asUint8List(
    0,
    (filters.first.written - before) * stride,
  );
}

/// Short-time spectral attenuation with a conservative floor. Noise follows
/// falling band power quickly and rises slowly in the presence of speech.
/// The smoother applies attenuation only. There is no gate or gain makeup.
class _ReviewNoiseReduction {
  _ReviewNoiseReduction(this.rate)
    : size = 1 << ((rate * 32 ~/ 1000) - 1).bitLength,
      edgeFrames = rate * 3 ~/ 1000;

  final int rate;
  final int size;
  final int edgeFrames;
  int get hop => size ~/ 2;
  late final _time = Float64List(size);
  late final _real = Float64List(size);
  late final _imaginary = Float64List(size);
  late final _window = Float64List.fromList(
    List.generate(size, (i) => math.sin(math.pi * (i + 0.5) / size)),
  );
  late final _cos = Float64List.fromList(
    List.generate(hop, (i) => math.cos(2 * math.pi * i / size)),
  );
  late final _sin = Float64List.fromList(
    List.generate(hop, (i) => math.sin(2 * math.pi * i / size)),
  );
  late final _tail = Float64List(hop);
  late final _power = Float64List(hop + 1);
  late final _noise = Float64List(hop + 1);
  late final _gain = Float64List(hop + 1)..fillRange(0, hop + 1, 1);
  var _buffered = 0;
  var _primed = false;
  var written = 0;

  void addSample(int sample, int frames, void Function(double, int) emit) {
    _time[hop + _buffered++] = sample.toDouble();
    if (_buffered == hop) _step(frames, emit);
  }

  void finish(int frames, void Function(double, int) emit) {
    while (written < frames) {
      _time.fillRange(hop + _buffered, size, 0);
      _step(frames, emit);
    }
  }

  void _step(int frames, void Function(double, int) emit) {
    for (var i = 0; i < size; i++) {
      _real[i] = _time[i] * _window[i];
      _imaginary[i] = 0;
    }
    _fft(inverse: false);
    for (var i = 0; i <= hop; i++) {
      _power[i] = _real[i] * _real[i] + _imaginary[i] * _imaginary[i];
    }
    for (var i = 0; i <= hop; i++) {
      final power =
          0.5 * _power[i] +
          0.25 * (_power[math.max(i - 1, 0)] + _power[math.min(i + 1, hop)]);
      final noise = _noise[i];
      final follow = power < noise ? 0.2 : (power < 2 * noise ? 0.04 : 0.003);
      _noise[i] = !_primed ? power * 0.4 : noise + follow * (power - noise);
      final hz = i * rate / size;
      // Preserve more energy in the band that carries fricatives.
      final floor = hz >= 2400 ? 0.72 : (hz >= 300 ? 0.54 : 0.43);
      final fraction = 1 - 1.6 * _noise[i] / math.max(power, 1.0);
      final wanted = math.sqrt(math.max(floor * floor, fraction));
      final speed = wanted > _gain[i] ? 0.8 : 0.25;
      final gain = _gain[i] += speed * (wanted - _gain[i]);
      _real[i] *= gain;
      _imaginary[i] *= gain;
      if (i > 0 && i < hop) {
        _real[size - i] *= gain;
        _imaginary[size - i] *= gain;
      }
    }
    _fft(inverse: true);
    for (var i = 0; i < hop; i++) {
      if (_primed && written < frames) {
        emit(_tail[i] + _real[i] * _window[i] / size, written++);
      }
      _tail[i] = _real[i + hop] * _window[i + hop] / size;
      _time[i] = _time[i + hop];
    }
    _primed = true;
    _buffered = 0;
  }

  void _fft({required bool inverse}) {
    for (int i = 1, j = 0; i < size; i++) {
      var bit = hop;
      while ((j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
      if (i < j) {
        final real = _real[i];
        final imaginary = _imaginary[i];
        _real[i] = _real[j];
        _imaginary[i] = _imaginary[j];
        _real[j] = real;
        _imaginary[j] = imaginary;
      }
    }
    for (var width = 2; width <= size; width *= 2) {
      final half = width ~/ 2;
      final step = size ~/ width;
      for (var start = 0; start < size; start += width) {
        for (var k = 0; k < half; k++) {
          final i = start + k;
          final j = i + half;
          final cos = _cos[k * step];
          final sin = inverse ? _sin[k * step] : -_sin[k * step];
          final real = _real[j] * cos - _imaginary[j] * sin;
          final imaginary = _real[j] * sin + _imaginary[j] * cos;
          _real[j] = _real[i] - real;
          _imaginary[j] = _imaginary[i] - imaginary;
          _real[i] += real;
          _imaginary[i] += imaginary;
        }
      }
    }
  }
}
