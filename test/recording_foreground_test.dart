import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/services/record_audio_capture_service.dart';
import 'package:qso_scribe_app/src/services/recording_foreground_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('recording_foreground_test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();

  Future<void> send(String method, [Object? value]) async {
    final reply = Completer<void>();
    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(MethodCall(method, value)),
      (_) => reply.complete(),
    );
    await reply.future;
  }

  late Directory root;
  late List<MethodCall> platformCalls;
  late RecordAudioCaptureService recording;
  final nativeTime = DateTime.fromMillisecondsSinceEpoch(1797911111000);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('qso-background-test-');
    platformCalls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      platformCalls.add(call);
      if (call.method == 'start') {
        return {
          'startedAt': nativeTime.millisecondsSinceEpoch,
          'notificationVisible': false,
        };
      }
      return null;
    });
    var time = nativeTime;
    recording = RecordAudioCaptureService(
      foreground: RecordingForegroundBridge(channel: channel),
      applicationDirectory: () async => root,
      clock: () {
        time = time.add(const Duration(seconds: 1));
        return time;
      },
    );
  });

  tearDown(() async {
    await recording.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  test(
    'the same protected input writes both WAVs and native stop seals the current file',
    () async {
      String? firstPath;
      String? secondPath;
      final before = Uint8List.fromList(List.generate(4096, (i) => i % 60));
      final during = Uint8List.fromList(
        List.generate(4096, (i) => (i + 100) % 256),
      );
      final after = Uint8List.fromList(
        List.generate(4096, (i) => 255 - i % 91),
      );
      final startedAt = await recording.startCapture(
        journal: (path, timestamp) async {
          expect(timestamp, nativeTime);
          firstPath = path;
        },
      );
      expect(startedAt, nativeTime);
      expect(recording.backgroundActive, isTrue);
      expect(recording.notificationHidden, isTrue);
      expect(platformCalls.first.arguments, containsPair('radio', false));

      await send('pcm', before);
      await send('pcm', during);
      final cut = await recording.rotate((path, _) async => secondPath = path);
      expect(cut.playable, isTrue);
      await send('pcm', after);

      final command = recording.commands.first;
      await send('stopRequested');
      expect(await command, isNull);
      expect(await recording.stop(), secondPath);
      expect((await File(firstPath!).readAsBytes()).skip(44), [
        ...before,
        ...during,
      ]);
      expect((await File(secondPath!).readAsBytes()).skip(44), after);
      expect(
        platformCalls.where((call) => call.method == 'start'),
        hasLength(1),
      );
      expect(
        platformCalls.where((call) => call.method == 'stop'),
        hasLength(1),
      );
      expect(recording.backgroundActive, isFalse);
    },
  );

  test(
    'a muted microphone reports an interruption and keeps the earlier PCM',
    () async {
      await recording.startCapture();
      final audio = Uint8List.fromList(List.filled(4096, 70));
      await send('pcm', audio);
      final command = recording.commands.first;
      await send('fault', 'recording_microphone_silenced');
      expect(await command, 'recording_microphone_silenced');
      await send('pcm', Uint8List(4096));
      final path = (await recording.stop())!;
      expect((await File(path).readAsBytes()).skip(44), audio);
    },
  );

  test(
    'an unavailable selected radio cannot fall back to the microphone',
    () async {
      await expectLater(
        recording.startCapture(fromRadio: true),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'reason',
            'vrn76_not_connected',
          ),
        ),
      );
      expect(platformCalls, isEmpty);
    },
  );
}
