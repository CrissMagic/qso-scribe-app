import 'dart:typed_data';

import 'sbc/sbc_decoder.dart';
import 'sbc/sbc_enums.dart';

/// BS AOC framing over ordered RFCOMM. The wire format has no packet number.
/// A new socket always starts with a fresh parser and synthesis filter.
class Vrn76Audio {
  static const sampleRate = 16000;
  static const _maxPacket = 8192;
  final _decoder = SbcDecoder();
  final _packet = Uint8List(_maxPacket);
  int _length = 0;
  bool _started = false;
  bool _escape = false;
  bool _discard = false;
  int frames = 0;
  int rejected = 0;
  int samples = 0;
  bool unsupportedFormat = false;

  Uint8List receive(Uint8List chunk) {
    final pcm = BytesBuilder(copy: false);
    for (final byte in chunk) {
      if (byte == 0x7e) {
        if (_escape) {
          _reject();
        } else if (!_discard && _length > 0) {
          _decodePacket(pcm);
        }
        _started = true;
        _discard = false;
        _escape = false;
        _length = 0;
      } else if (_started && !_discard) {
        if (_length == _maxPacket ||
            (_escape && byte != 0x5d && byte != 0x5e)) {
          _reject();
          _discard = true;
          _escape = false;
        } else if (!_escape && byte == 0x7d) {
          _escape = true;
        } else {
          _packet[_length++] = _escape ? byte ^ 0x20 : byte;
          _escape = false;
        }
      }
    }
    return pcm.takeBytes();
  }

  void _decodePacket(BytesBuilder pcm) {
    final type = _packet[0];
    if (type == 1) {
      _decoder.reset();
      return;
    }
    // ACK, TX echo (0x09) and other message types never enter the PCM path.
    if (type != 0 && type != 3) return;
    if (_length == 1) {
      _reject();
      return;
    }
    var offset = 1;
    while (offset < _length) {
      final remaining = Uint8List.sublistView(_packet, offset, _length);
      final header = _decoder.probe(remaining);
      if (header == null || header.getFrameSize() > remaining.length) {
        _reject();
        return;
      }
      final size = header.getFrameSize();
      final rate = header.getFrequencyHz();
      if (header.isMsbc ||
          header.mode != SbcMode.mono ||
          (rate != sampleRate && rate != sampleRate * 2)) {
        unsupportedFormat = true;
        _reject();
        offset += size;
        continue;
      }
      final decoded = _decoder.decode(
        Uint8List.sublistView(remaining, 0, size),
      );
      offset += size;
      if (!decoded.success) {
        _reject();
        continue;
      }
      final downsample = rate ~/ sampleRate;
      final input = decoded.pcmLeft;
      final output = ByteData(input.length ~/ downsample * 2);
      for (var sample = 0; sample < input.length; sample += downsample) {
        final value = downsample == 1
            ? input[sample]
            : (input[sample] + input[sample + 1]) ~/ 2;
        output.setInt16(sample ~/ downsample * 2, value, Endian.little);
      }
      pcm.add(output.buffer.asUint8List());
      frames++;
      samples += output.lengthInBytes ~/ 2;
    }
  }

  void _reject() {
    rejected++;
    _decoder.reset();
  }
}
