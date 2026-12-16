import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

const defaultPcmSampleRate = 16000;
const defaultPcmChannels = 1;
const defaultPcmBitsPerSample = 16;

Uint8List wavHeader({
  required int dataLength,
  required int sampleRate,
  required int channels,
  int bitsPerSample = defaultPcmBitsPerSample,
}) {
  final bytesPerSample = bitsPerSample ~/ 8;
  final blockAlign = channels * bytesPerSample;
  final byteRate = sampleRate * blockAlign;
  final dataSize = _uint32(dataLength);
  final header = ByteData(44);

  _writeAscii(header, 0, 'RIFF');
  header.setUint32(4, _uint32(36 + dataSize), Endian.little);
  _writeAscii(header, 8, 'WAVE');
  _writeAscii(header, 12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  _writeAscii(header, 36, 'data');
  header.setUint32(40, dataSize, Endian.little);

  return header.buffer.asUint8List();
}

Future<String> playableAudioPathFor(
  String sourcePath, {
  int sampleRate = defaultPcmSampleRate,
  int channels = defaultPcmChannels,
}) async {
  final source = File(sourcePath);
  if (!source.existsSync()) {
    throw StateError('audio_file_missing');
  }

  if (p.extension(source.path).toLowerCase() != '.pcm') {
    return source.path;
  }

  final target = File(p.setExtension(source.path, '.wav'));
  final sourceStat = await source.stat();
  if (await _isFreshWavSidecar(target, sourceStat)) {
    return target.path;
  }

  final sink = target.openWrite();
  sink.add(
    wavHeader(
      dataLength: sourceStat.size,
      sampleRate: sampleRate,
      channels: channels,
    ),
  );
  await source.openRead().pipe(sink);
  return target.path;
}

/// Reads the canonical PCM WAV used by local captures and PCM sidecars.
/// Other encodings remain unmeasured instead of guessing from file size.
Future<int?> measuredWavDurationMs(String path) async {
  if (p.extension(path).toLowerCase() != '.wav') return null;
  try {
    final file = await File(path).open();
    try {
      final header = await file.read(44);
      if (header.length != 44) return null;
      final data = ByteData.sublistView(header);
      final bytes = data.getUint32(40, Endian.little);
      final rate = data.getUint32(24, Endian.little);
      final channels = data.getUint16(22, Endian.little);
      if (rate == 0 ||
          channels == 0 ||
          bytes == 0 ||
          bytes % (channels * 2) != 0 ||
          await file.length() != bytes + 44) {
        return null;
      }
      final expected = wavHeader(
        dataLength: bytes,
        sampleRate: rate,
        channels: channels,
      );
      for (var i = 0; i < header.length; i++) {
        if (header[i] != expected[i]) return null;
      }
      return (bytes * 1000 / (rate * channels * 2)).ceil();
    } finally {
      await file.close();
    }
  } on FileSystemException {
    return null;
  }
}

/// Finalizes a recording written by this app. A killed process may leave a
/// zero-sized data chunk or a partial PCM frame even when samples survived.
Future<bool> finalizeCapturedWav(String path) async {
  final file = File(path);
  if (!await file.exists() || await file.length() < 44) return false;
  final audio = await file.open(mode: FileMode.append);
  try {
    await audio.setPosition(0);
    final header = await audio.read(44);
    if (header.length != 44) return false;
    final data = ByteData.sublistView(header);
    final rate = data.getUint32(24, Endian.little);
    final channels = data.getUint16(22, Endian.little);
    if (rate < 8000 || rate > 192000 || channels < 1 || channels > 2) {
      return false;
    }
    final template = wavHeader(
      dataLength: 0,
      sampleRate: rate,
      channels: channels,
    );
    for (var index = 0; index < 44; index++) {
      if ((index < 4 || (index >= 8 && index < 40)) &&
          header[index] != template[index]) {
        return false;
      }
    }
    final length = await audio.length() - 44;
    final aligned = length - length % (channels * 2);
    if (aligned <= 0 || aligned > 0xFFFFFFFF - 36) return false;
    await audio.truncate(44 + aligned);
    await audio.setPosition(0);
    await audio.writeFrom(
      wavHeader(dataLength: aligned, sampleRate: rate, channels: channels),
    );
    await audio.flush();
    return true;
  } finally {
    await audio.close();
  }
}

/// Joins sealed captures from the same recorder into a fresh file.
Future<void> joinCapturedWavs(File first, File second, File output) async {
  final headers = <Uint8List>[];
  var bytes = 0;
  for (final input in [first, second]) {
    final header = await input
        .openRead(0, 44)
        .expand((chunk) => chunk)
        .toList();
    if (header.length != 44) throw const FormatException('wav_header');
    final buffer = Uint8List.fromList(header);
    final length = ByteData.sublistView(buffer).getUint32(40, Endian.little);
    if (length == 0 || await input.length() != length + 44) {
      throw const FormatException('wav_length');
    }
    bytes += length;
    headers.add(buffer);
  }
  final a = ByteData.sublistView(headers[0]);
  final b = ByteData.sublistView(headers[1]);
  for (var i = 8; i < 40; i++) {
    if (a.getUint8(i) != b.getUint8(i)) {
      throw const FormatException('wav_format');
    }
  }
  if (bytes > 0xFFFFFFFF - 36) throw const FormatException('wav_length');
  final sink = output.openWrite();
  try {
    sink.add(
      wavHeader(
        dataLength: bytes,
        sampleRate: a.getUint32(24, Endian.little),
        channels: a.getUint16(22, Endian.little),
      ),
    );
    await sink.addStream(first.openRead(44));
    await sink.addStream(second.openRead(44));
  } finally {
    await sink.close();
  }
}

Future<bool> _isFreshWavSidecar(File target, FileStat sourceStat) async {
  if (!target.existsSync()) {
    return false;
  }
  final targetStat = await target.stat();
  return targetStat.size == sourceStat.size + 44 &&
      !targetStat.modified.isBefore(sourceStat.modified);
}

void _writeAscii(ByteData data, int offset, String value) {
  for (var index = 0; index < value.length; index += 1) {
    data.setUint8(offset + index, value.codeUnitAt(index));
  }
}

int _uint32(int value) => value.clamp(0, 0xFFFFFFFF).toInt();
