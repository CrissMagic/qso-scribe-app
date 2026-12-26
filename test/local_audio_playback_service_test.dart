import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/services/local_audio_playback_service.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('rejects an inverted transcript segment range', () async {
    final service = LocalAudioPlaybackService();

    await expectLater(
      service.play(
        'C:\\audio\\qso.wav',
        startOffset: const Duration(seconds: 2),
        endOffset: const Duration(seconds: 1),
      ),
      throwsArgumentError,
    );
  });

  test(
    'stop and newer review requests cancel preparation and remove clips',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'review-playback-test-',
      );
      addTearDown(() => root.delete(recursive: true));
      final input = File('${root.path}/source.wav');
      await input.writeAsBytes([
        ...wavHeader(dataLength: 32000, sampleRate: 16000, channels: 1),
        ...Uint8List(32000),
      ]);
      const channel = MethodChannel('test/review-playback');
      final messenger = binding.defaultBinaryMessenger;
      final plays = <String>[];
      final started = Completer<void>();
      final ended = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'play') {
          plays.add(call.arguments['path'] as String);
          started.complete();
          await ended.future;
        } else if (started.isCompleted && !ended.isCompleted) {
          ended.complete();
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final delayedDirectory = Completer<Directory>();
      var requests = 0;
      final service = LocalAudioPlaybackService(
        channel: channel,
        temporaryDirectory: () async =>
            ++requests == 1 ? delayedDirectory.future : root,
      );
      var ready = 0;
      const window = (Duration(milliseconds: 100), Duration(milliseconds: 300));
      final older = service.playReviewClip(
        input.path,
        window,
        reduceNoise: true,
        onReady: () => ready++,
      );
      final latest = service.playReviewClip(
        input.path,
        window,
        reduceNoise: false,
        onReady: () => ready++,
      );
      await started.future;
      delayedDirectory.complete(root);
      await older;
      expect(ready, 1);
      expect(plays, hasLength(1));
      final clip = File(plays.single);
      expect(await clip.length(), 44 + 6400);
      await service.stop();
      await latest;
      expect(await clip.exists(), isFalse);
      expect(await input.length(), 44 + 32000);
      await expectLater(
        service.playReviewClip(
          '${root.path}/missing.wav',
          window,
          reduceNoise: true,
          onReady: () => ready++,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(ready, 1);
      expect(
        await Directory('${root.path}/qso-review-clips').list().toList(),
        isEmpty,
      );
    },
  );
}
