import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'wav_audio.dart';

part 'review_noise_reduction.dart';

typedef ReviewAudioWindow = (Duration, Duration);

bool supportsReviewAudioClip(String path) =>
    const {'.wav', '.pcm'}.contains(p.extension(path).toLowerCase());

/// Writes just the selected PCM frames. Time is relative to the source WAV.
/// Both modes use the same sample boundaries and preserve rate and channels.
/// Returns false when cancelled. The caller owns the output and its cleanup.
Future<bool> writeReviewAudioClip(
  File source,
  File destination,
  ReviewAudioWindow window, {
  required bool reduceNoise,
  bool Function()? isCurrent,
}) async {
  final (start, end) = window;
  if (start.isNegative || end <= start) {
    throw ArgumentError.value(window, 'window');
  }
  final input = await source.open();
  try {
    final length = await input.length();
    final pcm = p.extension(source.path).toLowerCase() == '.pcm'
        ? (offset: 0, bytes: length, rate: defaultPcmSampleRate, channels: 1)
        : await _readPcmWav(input, length);
    final frameBytes = pcm.channels * 2;
    final frames = pcm.bytes ~/ frameBytes;
    if (pcm.bytes % frameBytes != 0 ||
        end.inMicroseconds > _ceilDiv(frames * 1000, pcm.rate) * 1000) {
      throw const FormatException('review_audio_range');
    }
    final first = _ceilDiv(start.inMicroseconds * pcm.rate, 1000000);
    final last = math.min(
      frames,
      _ceilDiv(end.inMicroseconds * pcm.rate, 1000000),
    );
    if (last <= first) throw const FormatException('review_audio_range');
    final selectedBytes = (last - first) * frameBytes;
    if (selectedBytes > 0xFFFFFFFF - 36) {
      throw const FormatException('review_audio_length');
    }
    if (isCurrent?.call() == false) return false;
    await input.setPosition(pcm.offset + first * frameBytes);
    final output = await destination.open(mode: FileMode.write);
    try {
      await output.writeFrom(
        wavHeader(
          dataLength: selectedBytes,
          sampleRate: pcm.rate,
          channels: pcm.channels,
        ),
      );
      final filters = reduceNoise
          ? List.generate(pcm.channels, (_) => _ReviewNoiseReduction(pcm.rate))
          : null;
      var remaining = selectedBytes;
      while (remaining > 0) {
        if (isCurrent?.call() == false) return false;
        final count = math.min(remaining, filters == null ? 16384 : 4096);
        final data = await input.read(count);
        if (data.length != count) {
          throw const FormatException('review_audio_truncated');
        }
        remaining -= count;
        if (filters == null) {
          await output.writeFrom(data);
        } else {
          await output.writeFrom(
            _reducePcm(data, filters, last - first, finish: remaining == 0),
          );
        }
      }
      return isCurrent?.call() != false;
    } finally {
      await output.close();
    }
  } finally {
    await input.close();
  }
}

Future<({int offset, int bytes, int rate, int channels})> _readPcmWav(
  RandomAccessFile input,
  int length,
) async {
  final header = ByteData.sublistView(await input.read(12));
  if (header.lengthInBytes != 12 ||
      header.getUint32(0) != 0x52494646 || // RIFF
      header.getUint32(8) != 0x57415645) {
    // WAVE
    throw const FormatException('review_audio_header');
  }
  final limit = header.getUint32(4, Endian.little) + 8;
  if (limit > length) throw const FormatException('review_audio_truncated');
  int? rate, channels, offset, bytes;
  var position = 12;
  while (position + 8 <= limit) {
    await input.setPosition(position);
    final chunk = ByteData.sublistView(await input.read(8));
    final size = chunk.getUint32(4, Endian.little);
    final body = position + 8;
    if (body + size > limit) break;
    switch (chunk.getUint32(0)) {
      case 0x666D7420: // fmt
        if (size < 16) throw const FormatException('review_audio_format');
        final format = ByteData.sublistView(await input.read(16));
        channels = format.getUint16(2, Endian.little);
        rate = format.getUint32(4, Endian.little);
        if (format.getUint16(0, Endian.little) != 1 ||
            format.getUint16(14, Endian.little) != 16 ||
            (channels != 1 && channels != 2) ||
            format.getUint16(12, Endian.little) != channels * 2 ||
            rate < 8000 ||
            rate > 192000) {
          throw const FormatException('review_audio_format');
        }
      case 0x64617461: // data
        offset ??= body;
        bytes ??= size;
    }
    if (rate != null && channels != null && offset != null && bytes != null) {
      return (offset: offset, bytes: bytes, rate: rate, channels: channels);
    }
    position = body + size + (size & 1);
  }
  throw const FormatException('review_audio_header');
}

int _ceilDiv(int value, int divisor) => (value + divisor - 1) ~/ divisor;
