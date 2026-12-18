import 'dart:async';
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
import 'package:qso_scribe_app/src/services/record_audio_capture_service.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_audio.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/vrn76_audio.dart';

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
      expect(reviewed.rig?.value, 'FT-65');
      expect(reviewed.receivedRst.value, '59');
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
      expect(radioDraft.rig?.value, 'FT-65');
      expect(radioDraft.receivedRst.value, '59');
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
