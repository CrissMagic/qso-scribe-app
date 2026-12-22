import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/export_service.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/station_session_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/cloud_network.dart';
import 'package:qso_scribe_app/src/services/local_speech_service.dart';
import 'package:qso_scribe_app/src/services/qso_artifact_service.dart';
import 'package:qso_scribe_app/src/services/qso_intake_service.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _LocalSpeech extends LocalSpeechService {
  final paths = <String>[];
  final started = Completer<void>();
  Completer<List<TranscriptSegment>>? response;

  @override
  bool get isAndroid => true;

  @override
  Future<Map<String, Object?>> modelStatus() async => {
    'installed': true,
    'supported': true,
  };

  @override
  Future<List<TranscriptSegment>> transcribe(String path) async {
    paths.add(path);
    if (!started.isCompleted) started.complete();
    final current = response;
    if (current == null) throw PlatformException(code: 'local_asr_missing');
    return current.future;
  }
}

void main() {
  late Directory directory;
  late AppDatabase database;
  late QsoRepository repository;
  final started = DateTime.utc(2026, 12, 14, 7, 5);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('qso-offline-test');
    database = AppDatabase(databasePath: p.join(directory.path, 'qso.sqlite'));
    repository = QsoRepository(database);
  });

  tearDown(() async {
    await (await database.instance).close();
    await directory.delete(recursive: true);
  });

  QsoDraft recording(String path, RecordingStatus state) => QsoDraft(
    callsign: const QsoField(value: ''),
    dateTime: QsoField(value: started),
    band: const QsoField(value: ''),
    frequency: const QsoField(value: ''),
    mode: const QsoField(value: ''),
    sentRst: const QsoField(value: ''),
    receivedRst: const QsoField(value: ''),
    status: path == 'second.wav' ? LogStatus.failed : LogStatus.needsReview,
    audioPath: path,
    recordingStatus: state,
  );

  test(
    'selected local mode imports a WAV directly into review without cloud',
    () async {
      final source = File(p.join(directory.path, 'incoming.wav'));
      await source.writeAsBytes([
        ...wavHeader(dataLength: 4, sampleRate: 16000, channels: 1),
        0,
        0,
        1,
        0,
      ]);
      final speech = _LocalSpeech()
        ..response = (Completer<List<TranscriptSegment>>()
          ..complete([
            const TranscriptSegment(
              text: 'CQ from N0TEST',
              speaker: TranscriptSpeaker.unknown,
              isFinal: true,
            ),
          ]));
      final artifacts = QsoArtifactService(
        appDirectoryProvider: () async => directory,
      );
      final scope = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          localSpeechServiceProvider.overrideWithValue(speech),
          qsoArtifactServiceProvider.overrideWithValue(artifacts),
          qsoIntakeServiceProvider.overrideWithValue(
            QsoIntakeService(
              createDraftFromAudio:
                  ({required audioPath, qsoStartedAt}) async =>
                      throw StateError('cloud accessed'),
              createDraftFromText: (_, {dateTime, audioPath}) async =>
                  throw StateError('cloud accessed'),
              loadSettings: () async => const AppSettings.defaults(),
              artifactService: artifacts,
            ),
          ),
        ],
      );
      addTearDown(scope.dispose);
      await scope
          .read(appSettingsProvider.notifier)
          .setTranscriptionMode(TranscriptionMode.localAfterQso);
      await scope.read(importJobsProvider.future);
      final jobs = scope.read(importJobsProvider.notifier);
      expect(await jobs.shouldUseLocalAudioImport(source.path), isTrue);
      final imported = await jobs.prepareAudioImport(source.path, local: true);
      expect(imported.draft.status, LogStatus.needsReview);
      expect(imported.draft.rawTranscript, 'CQ from N0TEST');
      expect(imported.draft.locallyTranscribed, isTrue);
      expect(await File(imported.draft.audioPath!).exists(), isTrue);
      expect(await source.exists(), isTrue);
      expect(await repository.listQsos(), isEmpty);
      expect(speech.paths, [imported.draft.audioPath]);
    },
  );

  test(
    'a failed automatic local job does not block or duplicate the next job',
    () async {
      final local = _LocalSpeech();
      final scope = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          localSpeechServiceProvider.overrideWithValue(local),
          qsoIntakeServiceProvider.overrideWith(
            (_) => throw StateError('Cloud accessed'),
          ),
        ],
      );
      addTearDown(scope.dispose);
      await scope
          .read(appSettingsProvider.notifier)
          .setTranscriptionMode(TranscriptionMode.localAfterQso);
      final first = await repository.saveQso(
        recording('first.wav', RecordingStatus.pending),
      );
      final second = await repository.saveQso(
        recording('second.wav', RecordingStatus.pending),
      );
      final log = scope.read(qsoLogProvider.notifier);
      await scope.read(qsoLogProvider.future);
      final beforeTranscription = (await repository.findQso(second))!;
      await log.transcribeSavedRecordingOnDevice(first);
      expect(
        (await repository.findQso(first))?.recordingStatus,
        RecordingStatus.failed,
      );
      expect((await repository.findQso(first))?.audioPath, 'first.wav');
      local.response = Completer<List<TranscriptSegment>>()
        ..complete([
          const TranscriptSegment(
            text: 'This is the next recording',
            speaker: TranscriptSpeaker.unknown,
            isFinal: true,
          ),
        ]);
      await Future.wait([
        log.transcribeSavedRecordingOnDevice(second),
        log.transcribeSavedRecordingOnDevice(second),
      ]);
      expect(
        (await repository.findQso(second))?.rawTranscript,
        'This is the next recording',
      );
      expect(local.paths, ['first.wav', 'second.wav']);
      final completed = (await repository.findQso(second))!;
      await log.recordCompletedInSession(beforeTranscription);
      expect(
        scope.read(qsoSessionProvider).single.rawTranscript,
        completed.rawTranscript,
      );
      expect(
        (await repository.findQso(second))!.updatedAt,
        completed.updatedAt,
      );
    },
  );

  test(
    'local model failure and retry preserve the station segment and revisions',
    () async {
      final station = await StationSessionRepository(
        database,
      ).start(const StationParameters(), allowCloud: true);
      Future<String> saveSegment(String path, DateTime time) =>
          repository.saveQso(
            QsoDraft(
              callsign: const QsoField(value: 'N0FIX', userEdited: true),
              dateTime: QsoField(value: time, reviewed: true),
              band: const QsoField(value: ''),
              frequency: const QsoField(value: ''),
              mode: const QsoField(value: ''),
              sentRst: const QsoField(value: ''),
              receivedRst: const QsoField(value: '58', userEdited: true),
              status: LogStatus.needsReview,
              stationSessionId: station.id,
              recordedAt: time,
              recordingStatus: RecordingStatus.pending,
              audioPath: path,
            ),
          );

      final first = await saveSegment('first.wav', started);
      final time = started.add(const Duration(minutes: 2));
      final second = await saveSegment('second.wav', time);
      final local = _LocalSpeech();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          localSpeechServiceProvider.overrideWithValue(local),
          qsoIntakeServiceProvider.overrideWith(
            (_) => throw StateError('Cloud accessed'),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(appSettingsProvider.notifier)
          .setTranscriptionMode(TranscriptionMode.localAfterQso);
      final log = container.read(qsoLogProvider.notifier);
      await container.read(qsoLogProvider.future);
      final failed = (await log.processRecording(second))!;
      expect(failed.recordingStatus, RecordingStatus.failed);
      expect(failed.errorMessage, 'local_asr_missing');
      expect(failed.audioPath, 'second.wav');

      local.response = Completer<List<TranscriptSegment>>();
      final retry = log.processRecording(second);
      expect(identical(retry, log.processRecording(second)), isTrue);
      local.response!.complete([
        const TranscriptSegment(
          speaker: TranscriptSpeaker.unknown,
          isFinal: true,
          text: 'Worked N0OLD, sent 59, received 57.',
          startOffset: Duration(seconds: 1),
          endOffset: Duration(seconds: 4),
        ),
      ]);
      final saved = (await retry)!;
      expect(saved.recordingStatus, isNull);
      expect(saved.status, LogStatus.needsReview);
      expect(saved.errorMessage, isNull);
      expect(saved.locallyTranscribed, isTrue);
      expect(saved.audioPath, 'second.wav');
      expect(saved.stationSessionId, station.id);
      expect(saved.dateTime.value!.toUtc(), time);
      expect(saved.recordedAt!.toUtc(), time);
      expect(saved.callsign.value, 'N0FIX');
      expect(saved.receivedRst.value, '58');
      expect(saved.rawTranscript, contains('N0OLD'));
      expect(
        saved.transcriptSegments.single.startOffset,
        const Duration(seconds: 1),
      );
      expect(saved.transcriptSegments.single.audioPath, 'second.wav');
      expect((await repository.findQso(first))!.rawTranscript, isNull);
      expect(await repository.stationRecordings(station.id), hasLength(2));
      expect(await log.processRecording(second), isNotNull);
      expect(local.paths, ['second.wav', 'second.wav']);
      await expectLater(repository.saveQso(failed), throwsStateError);
    },
  );

  test(
    'local recognition cannot replace a newer single recording edit',
    () async {
      final id = await repository.saveQso(
        recording('single.wav', RecordingStatus.pending),
      );
      final local = _LocalSpeech()
        ..response = Completer<List<TranscriptSegment>>();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          localSpeechServiceProvider.overrideWithValue(local),
          qsoIntakeServiceProvider.overrideWith(
            (_) => throw StateError('Cloud accessed'),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(qsoLogProvider.future);
      final result = container
          .read(qsoLogProvider.notifier)
          .processRecording(id, local: true);
      final conflict = expectLater(result, throwsStateError);
      await local.started.future;
      final old = (await repository.findQso(id))!;
      await repository.saveQso(
        old.copyWith(
          receivedRst: const QsoField(value: '57', userEdited: true),
        ),
      );
      local.response!.complete([
        const TranscriptSegment(
          speaker: TranscriptSpeaker.unknown,
          isFinal: true,
          text: 'Received fifty-nine.',
        ),
      ]);
      await conflict;
      final edited = (await repository.findQso(id))!;
      expect(edited.receivedRst.value, '57');
      expect(edited.rawTranscript, isNull);
      expect(edited.recordingStatus, RecordingStatus.pending);
    },
  );

  test(
    'manual confirmation is searchable and exports without audio or AI',
    () async {
      final manual = QsoDraft(
        callsign: const QsoField(value: 'k1man/p', userEdited: true),
        dateTime: QsoField(value: started, reviewed: true),
        band: const QsoField(value: '20m'),
        frequency: const QsoField(value: '14.250', userEdited: true),
        mode: const QsoField(value: 'USB', userEdited: true),
        sentRst: const QsoField(value: '59', userEdited: true),
        receivedRst: const QsoField(value: '57', userEdited: true),
        status: LogStatus.confirmed,
        manualEntry: true,
      );
      await expectLater(
        repository.saveQso(
          manual.copyWith(frequency: const QsoField(value: '')),
        ),
        throwsStateError,
      );
      final id = await repository.saveQso(manual);
      final match = (await repository.listQsos(
        const QsoQuery(search: 'K1MAN'),
      )).single;
      expect(match.id, id);
      expect(match.manualEntry, isTrue);
      expect(match.audioPath, isNull);
      final result = await ExportService(
        repository,
      ).exportAdif(const ExportFilter(status: LogStatus.confirmed));
      expect(result.qsoIds, [id]);
      expect(result.content, contains('K1MAN/P'));
      expect(result.content, contains('<RST_RCVD:2>57'));
    },
  );

  test(
    'restart finds PCM samples, ignores an empty recording and preserves time',
    () async {
      final header = wavHeader(dataLength: 0, sampleRate: 16000, channels: 1);
      final valid = File(p.join(directory.path, 'interrupted.wav'));
      final empty = File(p.join(directory.path, 'empty.wav'));
      final invalid = File(p.join(directory.path, 'invalid.wav'));
      await valid.writeAsBytes([...header, 0, 1, 2, 3, 4], flush: true);
      await empty.writeAsBytes(header, flush: true);
      await invalid.writeAsBytes(List.filled(50, 99), flush: true);
      final found = await repository.saveQso(
        recording(valid.path, RecordingStatus.capturing),
      );
      final missing = await repository.saveQso(
        recording(empty.path, RecordingStatus.capturing),
      );
      final corrupt = await repository.saveQso(
        recording(invalid.path, RecordingStatus.capturing),
      );
      expect(await repository.listQsos(), isEmpty);
      await (await database.instance).close();
      database = AppDatabase(
        databasePath: p.join(directory.path, 'qso.sqlite'),
      );
      repository = QsoRepository(database);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          qsoArtifactServiceProvider.overrideWithValue(
            QsoArtifactService(appDirectoryProvider: () async => directory),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(recordingRecoveryProvider.future), 3);
      final restored = (await repository.findQso(found))!;
      expect(restored.recordingInterrupted, isTrue);
      expect(restored.recordingStatus, RecordingStatus.pending);
      expect(restored.dateTime.value!.toUtc(), started);
      expect(await valid.readAsBytes(), [
        ...wavHeader(dataLength: 4, sampleRate: 16000, channels: 1),
        0,
        1,
        2,
        3,
      ]);
      for (final id in [missing, corrupt]) {
        final unavailable = (await repository.findQso(id))!;
        expect(unavailable.audioPath, isNull);
        expect(unavailable.recordingStatus, isNull);
        expect(unavailable.recordingInterrupted, isTrue);
      }
      expect(await repository.interruptedCandidates(), isEmpty);
      expect(await repository.listQsos(), hasLength(3));
      container.read(qsoSessionProvider.notifier).record(restored);
      await container.read(qsoLogProvider.future);
      await container
          .read(qsoLogProvider.notifier)
          .discardInterruptedRecording(restored);
      expect(await repository.findQso(found), isNull);
      expect(await valid.exists(), isFalse);
      expect(container.read(qsoSessionProvider), isEmpty);
    },
  );

  test(
    'failed offline attempt is durable and duplicate attempts share one result',
    () async {
      final file = File(p.join(directory.path, 'offline.wav'));
      await file.writeAsBytes([
        ...wavHeader(dataLength: 4, sampleRate: 16000, channels: 1),
        0,
        1,
        2,
        3,
      ]);
      final initial = recording(file.path, RecordingStatus.pending).copyWith(
        callsign: const QsoField(value: 'K1MAN', userEdited: true),
        qth: const QsoField(value: '', userEdited: true, reviewed: true),
      );
      final id = await repository.saveQso(initial);
      var attempts = 0;
      final online = Completer<void>();
      Future<QsoDraft> transcribe({
        required String audioPath,
        DateTime? qsoStartedAt,
      }) async {
        attempts++;
        expect(qsoStartedAt!.toUtc(), started);
        if (attempts == 1) throw const SocketException('offline');
        await online.future;
        return initial.copyWith(
          callsign: const QsoField(value: 'K1NET'),
          qth: const QsoField(value: 'AI-generated QTH'),
          frequency: const QsoField(value: '14.250'),
          rawTranscript: 'Synthetic report',
        );
      }

      ProviderContainer makeContainer() => ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          cloudNetworkProvider.overrideWithValue(const _ReachableNetwork()),
          qsoIntakeServiceProvider.overrideWithValue(
            QsoIntakeService(
              createDraftFromAudio: transcribe,
              createDraftFromText: (_, {dateTime, audioPath}) async =>
                  throw StateError('unexpected text request'),
              loadSettings: () async => const AppSettings.defaults(),
              artifactService: QsoArtifactService(
                appDirectoryProvider: () async => directory,
              ),
            ),
          ),
        ],
      );
      final offline = makeContainer();
      await offline.read(qsoLogProvider.future);
      final failed = await offline
          .read(qsoLogProvider.notifier)
          .processRecording(id);
      expect(failed!.recordingStatus, RecordingStatus.failed);
      offline.dispose();
      await (await database.instance).close();
      database = AppDatabase(
        databasePath: p.join(directory.path, 'qso.sqlite'),
      );
      repository = QsoRepository(database);
      final restarted = makeContainer();
      addTearDown(restarted.dispose);
      expect(
        (await restarted.read(qsoLogProvider.future)).single.recordingStatus,
        RecordingStatus.failed,
      );
      expect(attempts, 1);
      final log = restarted.read(qsoLogProvider.notifier);
      final first = log.processRecording(id);
      expect(identical(first, log.processRecording(id)), isTrue);
      online.complete();
      final processed = (await first)!;
      expect(processed.id, id);
      expect(processed.recordingStatus, isNull);
      expect(processed.callsign.value, 'K1MAN');
      expect(processed.qth!.value, isEmpty);
      expect(processed.frequency.value, '14.250');
      expect(processed.rawTranscript, 'Synthetic report');
      await log.processRecording(id);
      expect(attempts, 2);
      expect(await repository.listQsos(), hasLength(1));
    },
  );

  test(
    'a recognition result cannot overwrite a save during its request',
    () async {
      final id = await repository.saveQso(
        recording('fixture.wav', RecordingStatus.pending),
      );
      final snapshot = (await repository.findQso(id))!;
      await repository.saveQso(
        snapshot.copyWith(
          callsign: const QsoField(value: 'K1EDIT', userEdited: true),
        ),
      );
      expect(
        await repository.replaceRecording(
          snapshot,
          snapshot.copyWith(callsign: const QsoField(value: 'K1AI')),
        ),
        isFalse,
      );
      expect((await repository.findQso(id))!.callsign.value, 'K1EDIT');
    },
  );
}

class _ReachableNetwork extends CloudNetwork {
  const _ReachableNetwork();

  @override
  Future<CloudNetworkStatus> current() async => CloudNetworkStatus.wifi;
}
