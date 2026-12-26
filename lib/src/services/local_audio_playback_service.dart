import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'review_audio_clip.dart';
import 'wav_audio.dart';

class LocalAudioPlaybackService {
  LocalAudioPlaybackService({
    MethodChannel channel = const MethodChannel(_channelName),
    Future<Directory> Function() temporaryDirectory = getTemporaryDirectory,
  }) : _channel = channel,
       _temporaryDirectory = temporaryDirectory;

  static const _channelName = 'qso_scribe/audio_playback';

  final MethodChannel _channel;
  final Future<Directory> Function() _temporaryDirectory;
  Object? _current;

  Future<void> play(
    String sourcePath, {
    Duration? startOffset,
    Duration? endOffset,
  }) async {
    if (startOffset?.isNegative == true || endOffset?.isNegative == true) {
      throw ArgumentError('audio offsets cannot be negative');
    }
    if (startOffset != null && endOffset != null && endOffset <= startOffset) {
      throw ArgumentError('audio end offset must be after start offset');
    }
    await _playRequest((active) async {
      final playablePath = await playableAudioPathFor(sourcePath);
      if (!active()) return;
      await _channel.invokeMethod<void>('play', {
        'path': playablePath,
        if (startOffset != null) 'startMs': startOffset.inMilliseconds,
        if (endOffset != null) 'endMs': endOffset.inMilliseconds,
      });
    });
  }

  Future<void> playReviewClip(
    String path,
    ReviewAudioWindow window, {
    required bool reduceNoise,
    required void Function() onReady,
  }) async {
    final (start, end) = window;
    if (start.isNegative || end <= start) {
      throw ArgumentError.value(window, 'window');
    }
    await _playRequest((active) async {
      if (!supportsReviewAudioClip(path)) {
        if (reduceNoise) throw const FormatException('review_audio_format');
        final playablePath = await playableAudioPathFor(path);
        if (!active()) return;
        onReady();
        await _channel.invokeMethod<void>('play', {
          'path': playablePath,
          'startMs': start.inMilliseconds,
          'endMs': end.inMilliseconds,
          'strictRange': true,
        });
        return;
      }

      // Android removes remnants of an interrupted process at cold start.
      final cache = await _temporaryDirectory();
      if (!active()) return;
      final root = await Directory(
        p.join(cache.path, 'qso-review-clips'),
      ).create();
      final workspace = await root.createTemp('clip-');
      try {
        final output = File(p.join(workspace.path, 'excerpt.wav'));
        if (!await writeReviewAudioClip(
              File(path),
              output,
              window,
              reduceNoise: reduceNoise,
              isCurrent: active,
            ) ||
            !active()) {
          return;
        }
        onReady();
        await _channel.invokeMethod<void>('play', {'path': output.path});
      } finally {
        if (await workspace.exists()) await workspace.delete(recursive: true);
      }
    });
  }

  Future<void> _playRequest(
    Future<void> Function(bool Function() active) run,
  ) async {
    final previous = _current;
    final request = _current = Object();
    bool active() => identical(_current, request);
    try {
      if (previous != null) await _channel.invokeMethod<void>('stop');
      if (active()) await run(active);
    } catch (_) {
      if (active()) rethrow;
    } finally {
      if (active()) _current = null;
    }
  }

  Future<void> stop() {
    _current = null;
    return _channel.invokeMethod<void>('stop');
  }
}
