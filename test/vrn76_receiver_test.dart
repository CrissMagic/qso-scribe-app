import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/local_speech_service.dart';
import 'package:qso_scribe_app/src/services/qwen_realtime_speech_provider.dart';
import 'package:qso_scribe_app/src/services/record_audio_capture_service.dart';
import 'package:qso_scribe_app/src/services/vrn76/radio_recording_evidence.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_audio.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_control.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_recording_health.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/vrn76_audio.dart';
import 'fixtures/vrn76_control.dart';

const _radio = MethodChannel('qso_scribe/vrn76');
const _mic = MethodChannel('com.llfbandit.record/messages');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'radio WAVs keep their boundaries during same-time cuts and audio loss',
    () async {
      var now = DateTime.utc(2026, 12, 26, 8);
      var link = 0;
      final calls = <String>[];
      final events = StreamController<Object?>.broadcast(sync: true);
      addTearDown(events.close);
      void event(String lane, String kind, {int? session, String? code}) {
        events.add({
          'session': session ?? link,
          'lane': lane,
          'attempt': 1,
          'event': kind,
          'code': code,
          if (kind == 'bytes') 'bytes': aocFrame(3, vrn76Tone),
        });
      }

      messenger.setMockMethodCallHandler(_radio, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') {
          link = (call.arguments as Map)['session'] as int;
          event('audio', 'connected');
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_radio, null));
      final receiver = Vrn76Receiver(
        methods: _radio,
        events: events.stream,
        supported: true,
        clock: () => now,
      );
      addTearDown(receiver.dispose);
      final directory = await Directory.systemTemp.createTemp('n76-cut-');
      addTearDown(() => directory.delete(recursive: true));
      final capture = RecordAudioCaptureService(
        radio: receiver,
        clock: () => now,
        applicationDirectory: () async => directory,
      );
      addTearDown(capture.dispose);
      expect(await receiver.connect(73), isTrue);
      receiver.authorizeRealtime(true);
      await capture.startCapture();
      final first = capture.currentAudioPath!;
      event('audio', 'bytes');
      final cut = await capture.rotate((_, _) async {});
      expect(cut.playable, isTrue);
      final second = capture.currentAudioPath!;
      expect(second, isNot(first));
      final firstBytes = await File(first).readAsBytes();
      expect(await measuredWavDurationMs(first), 64);

      now = now.add(const Duration(hours: 2));
      receiver.health.lifecycle(foreground: false);
      event('control', 'closed', code: 'sdp_failed');
      expect(receiver.connected, isTrue);
      expect(receiver.status.interrupted, isFalse);
      event('audio', 'bytes');
      expect(receiver.health.recordedMs, 128);
      final interruption = capture.commands.first;
      final dropped = await capture.rotate((_, _) async {
        event('audio', 'closed', code: 'link_lost');
      });
      expect(dropped.interrupted, isTrue);
      expect(dropped.playable, isTrue);
      expect(await interruption, 'recording_radio_interrupted');
      expect(await measuredWavDurationMs(second), 64);
      expect(await capture.stop(), isNull);
      expect(await File(first).readAsBytes(), firstBytes);
      expect(calls, ['connect']);

      final oldLink = link;
      expect(await receiver.reconnect(), isTrue);
      expect(receiver.allowRealtime, isFalse);
      event('audio', 'closed', session: oldLink, code: 'link_lost');
      expect(receiver.connected, isTrue);
      final summary = receiver.connectionDiagnostics(null);
      expect(summary, contains('written_pcm_ms=128'));
      expect(summary, contains('2026-12-26T10:00:00.000Z background'));
      expect(summary, contains('controlClosed sdp_failed'));
      expect(summary, contains('audioClosed link_lost'));
      expect(summary, contains('wavPreserved'));
      expect(summary, contains('reconnecting'));

      await capture.startCapture();
      for (var i = 0; i < 40; i++) {
        receiver.health.lifecycle(foreground: false);
        receiver.health.lifecycle(foreground: true);
      }
      expect(
        receiver.health.events,
        hasLength(Vrn76RecordingHealth.eventLimit),
      );
      expect(receiver.health.recordedMs, 0);
      event('audio', 'bytes');
      expect(await measuredWavDurationMs((await capture.stop())!), 64);
    },
  );

  test(
    'TX status expires across refresh, actual file swap and stop without PCM',
    () async {
      final base = DateTime.utc(2026);
      var now = base;
      final events = StreamController<Object?>.broadcast(sync: true);
      addTearDown(events.close);
      var session = 0;
      void event(String lane, String kind, [Uint8List? bytes]) => events.add({
        'session': session,
        'lane': lane,
        'event': kind,
        'attempt': 1,
        'bytes': ?bytes,
      });
      messenger.setMockMethodCallHandler(_radio, (call) async {
        if (call.method == 'decodeName') return 'Fixture';
        if (call.method == 'connect') {
          session = (call.arguments as Map)['session'] as int;
          event('audio', 'connected');
          event('control', 'connecting');
          event('control', 'connected');
        } else if (call.method == 'query') {
          final operation = (call.arguments as Map)['operation'];
          if (vrn76QuietReplies[operation] case final wire?) {
            await Future<void>.value();
            final reply = operation == 'status'
                ? wire.replaceFirst('00 80 30', '00 c0 30')
                : wire;
            event('control', 'bytes', vrn76Wire(reply));
          }
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_radio, null));
      final receiver = Vrn76Receiver(
        methods: _radio,
        events: events.stream,
        supported: true,
        clock: () => now,
      );
      addTearDown(receiver.dispose);
      final ready = receiver.directions.firstWhere(
        (direction) => direction == RadioDirection.transmit,
      );
      expect(await receiver.connect(0), isTrue);
      await ready.timeout(const Duration(seconds: 3));
      expect(receiver.direction, RadioDirection.transmit);
      final directory = await Directory.systemTemp.createTemp(
        'qso-radio-expiry-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final capture = RecordAudioCaptureService(
        radio: receiver,
        clock: () => now,
        applicationDirectory: () async => directory,
      );
      addTearDown(capture.dispose);
      await capture.startCapture();
      final frames = <AudioFrame>[];
      final subscription = capture.frames.listen(frames.add);
      addTearDown(subscription.cancel);
      void reportTx() => event(
        'control',
        'bytes',
        vrn76Wire('ff 01 00 05 00 02 00 09 01 c0 30 00 44'),
      );
      now = base.add(const Duration(seconds: 2));
      reportTx();
      now = base.add(const Duration(seconds: 7));
      expect(receiver.direction, RadioDirection.unknown);
      reportTx();
      now = base.add(const Duration(seconds: 10));
      DateTime? switched;
      final cut = await capture.rotate((_, _) async {
        now = base.add(const Duration(seconds: 12));
      }, onBoundary: (value) => switched = value);
      expect(switched, now);
      expect(cut.startedAt, now);
      expect(cut.playable, isFalse);
      expect(
        cut.radioEvidence.map(
          (turn) => (turn.startOffset!.inSeconds, turn.endOffset!.inSeconds),
        ),
        [(0, 6), (7, 11)],
      );
      reportTx();
      now = base.add(const Duration(seconds: 18));
      expect(await capture.stop(), isNull);
      expect(
        capture.radioEvidence.single.endOffset,
        const Duration(seconds: 4),
      );
      expect(capture.radioEvidence.single.startOffset, Duration.zero);
      expect(frames, isEmpty);
    },
  );

  test(
    'radio speech reaches loopback realtime only for a requested and authorized recording',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final received = Completer<Uint8List>();
      final client = Completer<WebSocket>();
      server.listen((request) async {
        final socket = await WebSocketTransformer.upgrade(request);
        client.complete(socket);
        socket.listen((raw) {
          final message = jsonDecode(raw as String) as Map<String, dynamic>;
          switch (message['type']) {
            case 'session.update':
              expect(message['session']['sample_rate'], 16000);
              socket.add(jsonEncode({'type': 'session.updated'}));
            case 'input_audio_buffer.append':
              if (!received.isCompleted) {
                received.complete(base64Decode(message['audio'] as String));
              }
            case 'session.finish':
              socket.add(jsonEncode({'type': 'session.finished'}));
          }
        });
      });

      final folder = await Directory.systemTemp.createTemp('n76-realtime-');
      addTearDown(() => folder.delete(recursive: true));
      final database = AppDatabase(
        databasePath: p.join(folder.path, 'capture.db'),
      );
      addTearDown(() async => (await database.instance).close());
      final events = StreamController<Object?>.broadcast(sync: true);
      addTearDown(events.close);
      var generation = 0;
      void audioEvent(String event, [Uint8List? bytes]) {
        events.add({
          'session': generation,
          'lane': 'audio',
          'event': event,
          'bytes': ?bytes,
          if (event == 'closed') 'code': 'link_lost',
        });
      }

      messenger.setMockMethodCallHandler(_radio, (call) async {
        if (call.method == 'connect') {
          generation = (call.arguments as Map)['session'] as int;
          audioEvent('connected');
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_radio, null));
      final receiver = Vrn76Receiver(
        methods: _radio,
        events: events.stream,
        supported: true,
      );
      addTearDown(receiver.dispose);
      final recorder = RecordAudioCaptureService(
        radio: receiver,
        applicationDirectory: () async => folder,
      );
      addTearDown(recorder.dispose);
      var resolved = 0;
      final scope = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          vrn76ReceiverProvider.overrideWithValue(receiver),
          audioCaptureServiceProvider.overrideWithValue(recorder),
          streamingSpeechResolverProvider.overrideWithValue(() async {
            resolved++;
            return QwenRealtimeSpeechProvider(
              apiKey: 'fixture',
              modelName: 'fixture',
              webSocketUrl: 'ws://127.0.0.1:${server.port}/realtime',
              readyTimeout: const Duration(seconds: 2),
            );
          }),
          qsoIntakeServiceProvider.overrideWith(
            (_) => throw StateError('unexpected cloud structuring'),
          ),
        ],
      );
      addTearDown(scope.dispose);
      final capture = scope.read(qsoCaptureProvider.notifier);
      final pcmFixture = await File(
        'test/fixtures/vrn76_speech.sbc',
      ).readAsBytes();
      final wire = aocFrame(3, pcmFixture);
      expect(await receiver.connect(0), isTrue);
      expect(
        await capture.startRecordingQso(mode: TranscriptionMode.streaming),
        isTrue,
      );
      expect(
        scope.read(recordingSessionProvider).mode,
        TranscriptionMode.localAfterQso,
      );
      expect(
        (await capture.future).warningMessage,
        'vrn76_realtime_permission_needed',
      );
      audioEvent('bytes', wire);
      expect((await capture.finishRecordedQso())!.audioPath, isNotNull);

      receiver.authorizeRealtime(true);
      expect(
        await capture.startRecordingQso(mode: TranscriptionMode.afterQso),
        isTrue,
      );
      expect(
        scope.read(recordingSessionProvider).mode,
        TranscriptionMode.localAfterQso,
      );
      audioEvent('bytes', wire);
      await capture.finishRecordedQso();
      expect(resolved, 0);

      expect(
        await capture.startRecordingQso(mode: TranscriptionMode.streaming),
        isTrue,
      );
      final socket = await client.future;
      audioEvent('bytes', wire.sublist(0, 805));
      audioEvent('bytes', wire.sublist(805));
      final pcm = await received.future.timeout(const Duration(seconds: 2));
      expect(pcm.length, greaterThan(32000));
      expect(pcm.any((byte) => byte != 0), isTrue);
      Future<void> subtitle(bool isFinal) async {
        final shown = Completer<void>();
        final listener = scope.listen(qsoCaptureProvider, (_, next) {
          if (next.value?.transcriptSegments.any(
                    (s) => s.text == 'Radio test' && s.isFinal == isFinal,
                  ) ==
                  true &&
              !shown.isCompleted) {
            shown.complete();
          }
        });
        try {
          socket.add(
            jsonEncode({
              'type':
                  'conversation.item.input_audio_transcription.${isFinal ? 'completed' : 'text'}',
              'item_id': 'fixture',
              isFinal ? 'transcript' : 'text': 'Radio test',
            }),
          );
          await shown.future.timeout(const Duration(seconds: 2));
        } finally {
          listener.close();
        }
      }

      await subtitle(false);
      await subtitle(true);
      expect(receiver.asrFrames, 1);
      expect(receiver.asrPartialResults, 1);
      expect(receiver.asrFinalResults, 1);
      final interrupted = recorder.interruptions.first;
      audioEvent('closed');
      await interrupted;
      final draft = (await capture.finishRecordedQso(interrupted: true))!;
      expect(draft.rawTranscript, contains('Radio test'));
      expect(draft.transcriptSegments.single.text, 'Radio test');
      expect(draft.recordingInterrupted, isTrue);
      expect(await measuredWavDurationMs(draft.audioPath!), greaterThan(1000));
      expect(await receiver.reconnect(), isTrue);
      expect(receiver.allowRealtime, isFalse);
      expect(resolved, 1);
    },
  );

  test(
    'quiet SPP readings survive audio failure and a control-only retry',
    () async {
      final initialTime = DateTime.utc(2026, 12, 26, 8);
      var now = initialTime;
      final events = StreamController<Object?>.broadcast(sync: true);
      final receiver = Vrn76Receiver(
        methods: _radio,
        events: events.stream,
        supported: true,
        clock: () => now,
      );
      addTearDown(events.close);
      addTearDown(receiver.dispose);
      var session = 0;
      final operations = <String>[];
      void control(
        String event, {
        int attempt = 1,
        Object? bytes,
        String? code,
      }) {
        events.add({
          'session': session,
          'lane': 'control',
          'attempt': attempt,
          'event': event,
          'bytes': bytes,
          'code': code,
        });
      }

      messenger.setMockMethodCallHandler(_radio, (call) async {
        if (call.method == 'decodeName') {
          return String.fromCharCodes(call.arguments as Uint8List);
        }
        final args = call.arguments as Map;
        switch (call.method) {
          case 'connect':
            session = args['session'] as int;
            control('connected');
            events.add({
              'session': session,
              'lane': 'audio',
              'event': 'closed',
              'code': 'sdp_failed',
            });
          case 'retryControl':
            control('connected', attempt: args['attempt'] as int);
          case 'query':
            final attempt = args['attempt'] as int;
            final operation = args['operation'] as String;
            operations.add(operation);
            if (operation == 'channel') expect(args['channel'], 19);
            final wire = vrn76QuietReplies[operation];
            if (wire != null) {
              await Future<void>.value();
              final bytes = vrn76Wire(wire);
              control('bytes', attempt: attempt, bytes: bytes.sublist(0, 3));
              control('bytes', attempt: attempt, bytes: bytes.sublist(3));
            }
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_radio, null));

      final ready = receiver.changes.firstWhere(
        (s) => const {
          Vrn76ControlStage.ready,
          Vrn76ControlStage.partial,
          Vrn76ControlStage.failed,
        }.contains(s.controlStage),
      );
      expect(await receiver.connect(0), isFalse);
      final initial = await ready;
      expect(
        initial.controlStage,
        Vrn76ControlStage.ready,
        reason: receiver.connectionDiagnostics(null),
      );
      expect(initial.phase, Vrn76Phase.closed);
      expect(initial.tuning?.selected?.frequencyHz, 438512500);
      expect(initial.tuning?.selected?.number, 20);
      expect(initial.tuning?.selected?.name, 'Fixture');
      expect(initial.tuning?.template?.name, 'n76');
      expect(initial.battery?.percent, 0);
      expect(initial.signal, isNull);
      expect(initial.frames, 0);
      expect(initial.allowRealtime, isFalse);
      expect(receiver.firmware, '0x0930');
      expect(
        receiver.readingFreshness(Vrn76Reading.status),
        Vrn76Freshness.fresh,
      );
      now = now.add(vrn76StatusLifetime);
      expect(
        receiver.readingFreshness(Vrn76Reading.status),
        Vrn76Freshness.stale,
      );
      expect(
        receiver.readingFreshness(Vrn76Reading.frequency),
        Vrn76Freshness.fresh,
      );
      now = initialTime.add(vrn76TuningLifetime);
      expect(receiver.status.tuning, isNull);
      expect(
        receiver.readingFreshness(Vrn76Reading.frequency),
        Vrn76Freshness.stale,
      );

      control('closed', code: 'link_lost');
      expect(receiver.status.controlStage, Vrn76ControlStage.failed);
      expect(receiver.status.tuning, isNull);
      expect(receiver.readingTimes[Vrn76Reading.frequency], initialTime);
      expect(
        receiver.readingFreshness(Vrn76Reading.frequency),
        Vrn76Freshness.unavailable,
      );
      final retried = receiver.changes.firstWhere(
        (s) => s.controlStage == Vrn76ControlStage.ready,
      );
      await receiver.retryControl();
      control('closed', code: 'link_lost');
      expect((await retried).tuning?.selected?.number, 20);
      expect(operations.where((op) => op == 'info'), hasLength(2));
      final diagnostics = receiver.connectionDiagnostics(null);
      expect(diagnostics, contains('control_attempts=2'));
      expect(diagnostics, contains('audio_stage=closed'));
      expect(diagnostics, contains('valid_sbc_frames=0'));
      expect(diagnostics, isNot(contains('438512500')));
      expect(diagnostics, isNot(contains('Fixture')));
    },
  );

  test(
    'SBC replay decodes a 1 kHz tone across escaped and fragmented input',
    () {
      final parser = Vrn76Audio();
      final pcm = BytesBuilder();
      final wire = aocFrame(3, vrn76Tone);
      expect(wire, contains(0x7d));
      for (final byte in wire) {
        pcm.add(parser.receive(Uint8List.fromList([byte])));
      }
      expect(parser.frames, 16);
      expect(parser.rejected, 0);
      expect(parser.samples, 1024);
      final audio = ByteData.sublistView(pcm.toBytes());
      final samples = [
        for (var i = 0; i < audio.lengthInBytes; i += 2)
          audio.getInt16(i, Endian.little),
      ];
      expect(
        samples.skip(128).map((s) => s.abs()).reduce((a, b) => a > b ? a : b),
        greaterThan(1000),
      );
      final positiveCrossings = [
        for (var i = 129; i < samples.length; i++)
          if (samples[i - 1] < 0 && samples[i] >= 0) i,
      ];
      expect(positiveCrossings.length, inInclusiveRange(54, 57));
    },
  );

  test('rejects broken framing and CRC, recovers, ignores TX echo', () {
    final parser = Vrn76Audio();
    final wire = aocFrame(0, vrn76Tone);
    expect(parser.receive(wire.sublist(25)), isEmpty);
    expect(parser.receive(Uint8List.fromList([0x7e, 0, 0x7d, 0x7e])), isEmpty);
    expect(parser.receive(aocFrame(9, vrn76Tone)), isEmpty);
    expect(parser.receive(aocFrame(2, List.filled(8, 0))), isEmpty);
    final corrupt = Uint8List.fromList(vrn76Tone.sublist(0, 32));
    corrupt[3] ^= 1;
    expect(parser.receive(aocFrame(0, corrupt)), isEmpty);
    expect(parser.rejected, 2);
    expect(parser.receive(wire), hasLength(2048));
    expect(parser.frames, 16);
  });

  test(
    'radio station cuts WAVs and seals loss without microphone or cloud',
    () async {
      final folder = await Directory.systemTemp.createTemp('vrn76-station-');
      addTearDown(() => folder.delete(recursive: true));
      final database = AppDatabase(
        databasePath: p.join(folder.path, 'capture.sqlite'),
      );
      addTearDown(() async => (await database.instance).close());
      final events = StreamController<Object?>.broadcast(sync: true);
      addTearDown(events.close);
      var session = 0;
      final operations = <String>[];
      final microphone = <String>[];
      messenger.setMockMethodCallHandler(_mic, (call) async {
        microphone.add(call.method);
        throw StateError('recording touched microphone');
      });
      messenger.setMockMethodCallHandler(_radio, (call) async {
        operations.add(call.method);
        if (call.method == 'connect') {
          session = (call.arguments as Map)['session'] as int;
          events.add({
            'session': session,
            'lane': 'audio',
            'event': 'connected',
          });
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(_radio, null);
        messenger.setMockMethodCallHandler(_mic, null);
      });
      final receiver = Vrn76Receiver(
        methods: _radio,
        events: events.stream,
        supported: true,
      );
      addTearDown(receiver.dispose);
      var clock = DateTime.utc(2026, 12, 18, 10);
      final recorder = RecordAudioCaptureService(
        radio: receiver,
        clock: () => clock,
        applicationDirectory: () async => folder,
      );
      addTearDown(recorder.dispose);
      final speech = _LocalSpeech();
      final live = _LiveSpeech();
      addTearDown(live.events.close);
      var liveSessions = 0;
      final scope = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          vrn76ReceiverProvider.overrideWithValue(receiver),
          audioCaptureServiceProvider.overrideWithValue(recorder),
          recordingClockProvider.overrideWithValue(() => clock),
          localSpeechServiceProvider.overrideWithValue(speech),
          streamingSpeechResolverProvider.overrideWithValue(() async {
            liveSessions++;
            return live;
          }),
          qsoIntakeServiceProvider.overrideWith(
            (_) => throw StateError('cloud structuring accessed'),
          ),
        ],
      );
      addTearDown(scope.dispose);
      Future<void> sendTone(int generation) async {
        final bytes = aocFrame(0, vrn76Tone);
        events.add({
          'session': generation,
          'lane': 'audio',
          'event': 'bytes',
          'bytes': bytes,
        });
      }

      expect(await receiver.connect(0), isTrue);
      expect(receiver.status.phase, Vrn76Phase.waiting);
      events.add({
        'session': session,
        'lane': 'control',
        'attempt': 1,
        'event': 'closed',
        'code': 'link_lost',
      });
      expect(receiver.status.controlStage, Vrn76ControlStage.failed);
      expect(receiver.status.phase, Vrn76Phase.waiting);
      expect(receiver.status.tuning, isNull);
      final station = await scope
          .read(stationRepositoryProvider)
          .start(
            const StationParameters(frequency: '145.500'),
            allowCloud: true,
          );
      final capture = scope.read(stationCaptureProvider.notifier);
      await capture.start(station, realtime: true);
      expect(
        scope.read(recordingSessionProvider).mode,
        TranscriptionMode.localAfterQso,
      );
      await sendTone(session);
      expect(receiver.status.level, greaterThan(0));
      clock = clock.add(const Duration(seconds: 10));
      await capture.next(station);
      await sendTone(session);
      final oldSession = session;
      final interrupted = recorder.interruptions.first;
      events.add({
        'session': session,
        'lane': 'audio',
        'event': 'closed',
        'code': 'link_lost',
      });
      await interrupted;
      expect(receiver.status.interrupted, isTrue);
      await capture.interrupt();

      final repository = scope.read(qsoRepositoryProvider);
      final records = await repository.stationRecordings(station.id);
      expect(records, hasLength(2));
      final first = records.singleWhere((row) => !row.recordingInterrupted);
      final last = records.singleWhere((row) => row.recordingInterrupted);
      for (final row in records) {
        expect(row.stationSessionId, station.id);
        expect(row.recordingStatus, RecordingStatus.pending);
        expect(row.frequency.value, '145.500');
        expect(row.vrn76Audio, isTrue);
        expect(await measuredWavDurationMs(row.audioPath!), 64);
      }
      expect(first.recordedAt!.isBefore(last.recordedAt!), isTrue);
      final log = scope.read(qsoLogProvider.notifier);
      final reviewed = (await log.processRecording(last.id!, local: true))!;
      expect(reviewed.rig, isNull);
      expect(reviewed.receivedRst.value, isEmpty);
      expect(
        reviewed.transcriptSegments.single.speaker,
        TranscriptSpeaker.radioUncertain,
      );
      expect(reviewed.status, LogStatus.needsReview);
      expect(reviewed.audioPath, last.audioPath);
      expect(speech.paths, [last.audioPath]);
      expect(await receiver.reconnect(), isTrue);
      await sendTone(oldSession);
      expect(receiver.status.frames, 0);
      await sendTone(session);
      expect(receiver.status.frames, 16);
      expect(await measuredWavDurationMs(last.audioPath!), 64);
      expect(liveSessions, 0);
      expect(microphone, isEmpty);
      expect(operations, ['connect', 'connect']);

      final settings = SettingsRepository(database);
      expect(await settings.loadRadioStyle(), (simulated: false, match: false));
      await settings.saveRadioStyle((simulated: true, match: true));
      expect(await SettingsRepository(database).loadRadioStyle(), (
        simulated: true,
        match: true,
      ));
      expect(await settings.loadVrn76HiddenFields(), {
        'number',
        'name',
        'updated',
      });
      await settings.setVrn76FieldVisible('number', true);
      await settings.setVrn76FieldVisible('updated', true);
      await settings.setVrn76FieldVisible('signal', false);
      await settings.setVrn76FieldVisible('name', false);
      await settings.setVrn76FieldVisible('signal', true);
      expect(await SettingsRepository(database).loadVrn76HiddenFields(), {
        'name',
      });

      receiver.authorizeRealtime(true);
      clock = clock.add(const Duration(minutes: 1));
      final qso = scope.read(qsoCaptureProvider.notifier);
      expect(
        await qso.startRecordingQso(mode: TranscriptionMode.streaming),
        isTrue,
      );
      await sendTone(session);
      for (final event in const [
        TranscriptSegment(
          id: 'first',
          text: '这里是 BH4ABC。我在深圳南山，用 FT-65，原装短天线。',
          isFinal: true,
          speaker: TranscriptSpeaker.unknown,
        ),
        TranscriptSegment(
          id: 'reply',
          text: '给你五九。',
          isFinal: true,
          speaker: TranscriptSpeaker.unknown,
        ),
      ]) {
        live.events.add(event);
      }
      final radioDraft = (await qso.finishRecordedQso())!;
      expect(liveSessions, 1);
      expect(live.frames, isNotEmpty);
      expect(radioDraft.rig, isNull);
      expect(radioDraft.receivedRst.value, isEmpty);
      expect(
        radioDraft.transcriptSegments.map((turn) => turn.speaker),
        everyElement(TranscriptSpeaker.radioUncertain),
      );
      expect(radioDraft.transcriptSegments, hasLength(2));
      expect(radioDraft.vrn76Audio, isTrue);
      expect(await measuredWavDurationMs(radioDraft.audioPath!), 64);
      expect(microphone, isEmpty);
    },
  );
}

class _LocalSpeech extends LocalSpeechService {
  final paths = <String>[];

  @override
  Future<List<TranscriptSegment>> transcribe(String path) async {
    paths.add(path);
    return const [
      TranscriptSegment(
        isFinal: true,
        speaker: TranscriptSpeaker.unknown,
        text: '这里是 BH4ABC。我在深圳南山，用 FT-65，原装短天线，给你五九。',
      ),
    ];
  }
}

class _LiveSpeech implements SpeechTranscriptionProvider {
  final events = StreamController<TranscriptSegment>.broadcast(sync: true);
  final frames = <AudioFrame>[];

  @override
  Stream<TranscriptSegment> get transcriptEvents => events.stream;

  @override
  Future<void> startSession() async {}

  @override
  Future<void> sendAudioFrame(AudioFrame frame) async => frames.add(frame);

  @override
  Future<void> stop() async {}
}
