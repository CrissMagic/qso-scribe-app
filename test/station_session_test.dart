import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_activation.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/cloud_network.dart';
import 'package:qso_scribe_app/src/services/qso_artifact_service.dart';
import 'package:qso_scribe_app/src/services/qso_intake_service.dart';
import 'package:qso_scribe_app/src/services/qso_quick_recap.dart';
import 'package:qso_scribe_app/src/services/record_audio_capture_service.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:record/record.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'audio journal and timer origin exclude the permission and startup wait',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'station-permission',
      );
      final requested = Completer<void>();
      final granted = Completer<void>();
      final mic = _Mic(
        onPermission: () async {
          requested.complete();
          await granted.future;
          return true;
        },
      );
      var now = DateTime.utc(2026, 12, 21, 5);
      final service = RecordAudioCaptureService(
        recorder: mic,
        applicationDirectory: () async => directory,
        clock: () => now,
      );
      DateTime? journalTime;
      final starting = service.startCapture(
        journal: (_, time) async {
          journalTime = time;
        },
      );
      try {
        await requested.future;
        expect(journalTime, isNull);
        now = now.add(const Duration(seconds: 7));
        granted.complete();
        expect(await starting, now);
        expect(journalTime, now);
        await mic.write(service, 21);
        expect(await service.stop(), isNotNull);
      } finally {
        await service.dispose();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'live capture keeps ten transport contexts isolated through delayed finals and a 42/8 cut',
    () async {
      final root = await Directory.systemTemp.createTemp('station-realtime');
      final database = AppDatabase(
        databasePath: p.join(root.path, 'qso.sqlite'),
      );
      var now = DateTime.utc(2026, 12, 14, 9);
      final origin = now;
      DateTime clock() => now;
      final mic = _Mic();
      final service = RecordAudioCaptureService(
        recorder: mic,
        applicationDirectory: () async => root,
        clock: clock,
      );
      final providers = <_LiveFixture>[];
      final structured = <String>[];
      final artifacts = QsoArtifactService(
        appDirectoryProvider: () async => root,
      );
      final container = ProviderContainer(
        overrides: [
          recordingClockProvider.overrideWithValue(clock),
          appDatabaseProvider.overrideWithValue(database),
          cloudNetworkProvider.overrideWithValue(const _ReachableNetwork()),
          audioCaptureServiceProvider.overrideWithValue(service),
          qsoArtifactServiceProvider.overrideWithValue(artifacts),
          streamingSpeechResolverProvider.overrideWithValue(() async {
            final provider = _LiveFixture();
            providers.add(provider);
            return provider;
          }),
          qsoIntakeServiceProvider.overrideWithValue(
            QsoIntakeService(
              createDraftFromAudio:
                  ({required audioPath, qsoStartedAt}) async =>
                      throw StateError('Expected retained live transcript'),
              createDraftFromText: (raw, {dateTime, audioPath}) async {
                structured.add(RegExp(r'K1LIVE\d+').firstMatch(raw)!.group(0)!);
                return QsoDraft(
                  callsign: const QsoField(value: 'K1GUESS'),
                  dateTime: QsoField(value: dateTime),
                  band: const QsoField(value: '20m'),
                  frequency: const QsoField(value: '99.999'),
                  mode: const QsoField(value: 'CW'),
                  sentRst: const QsoField(value: '59'),
                  receivedRst: const QsoField(value: '57'),
                  status: LogStatus.needsReview,
                  rawTranscript: raw,
                );
              },
              loadSettings: () async => const AppSettings.defaults(),
              artifactService: artifacts,
            ),
          ),
        ],
      );
      addTearDown(() async {
        for (final provider in providers) {
          provider.finish();
        }
        container.dispose();
        await service.dispose();
        await (await database.instance).close();
        await root.delete(recursive: true);
      });

      final stations = container.read(stationRepositoryProvider);
      final station = await stations.start(
        const StationParameters(
          frequency: '14.250',
          mode: 'USB',
          activation: StationActivation(
            FieldProgram.pota,
            reference: 'US-0005',
            number: 'FIELD-01',
          ),
        ),
        allowCloud: true,
      );
      final store = container.read(qsoRepositoryProvider);
      final capture = container.read(stationCaptureProvider.notifier);
      await capture.start(station, realtime: true);
      final first = container.read(stationLiveProvider)!.capture.currentDraft;
      final activity = first.mapDetails.withFieldActivity(
        pota: first.mapDetails.pota,
        sota: null,
        contactPota: 'CA-0008',
        contactSota: null,
        activationNumber: 'FIELD-01',
      );
      expect(await capture.updateActivity(first.id!, activity), isTrue);
      expect(
        (await store.findQso(first.id!))!.mapDetails.contactPota,
        'CA-0008',
      );
      for (var i = 1; i <= 10; i++) {
        await _until(() => providers.length >= i);
        final provider = providers[i - 1];
        await mic.write(service, i);
        await _until(() => provider.frames.isNotEmpty);
        expect(provider.frames, [i]);
        provider.sentence(i, finalText: false);
        final snapshot = container.read(stationLiveProvider)!;
        expect(snapshot.segmentNumber, i);
        final live = snapshot.capture;
        expect(live.currentDraft.mapDetails.pota, 'US-0005');
        expect(
          live.currentDraft.mapDetails.contactPota,
          i == 1 ? 'CA-0008' : null,
        );
        expect(live.transcriptSegments.single.isFinal, isFalse);
        expect(live.currentDraft.callsign.value, isEmpty);
        expect(live.currentDraft.sentRst.value, isEmpty);
        expect(live.currentDraft.receivedRst.value, isEmpty);
        now = now.add(Duration(seconds: i == 1 ? 42 : 8));
        if (i < 10) {
          await capture.next(station);
          expect(
            container.read(stationLiveProvider)!.capture.transcriptSegments,
            isEmpty,
          );
          expect(
            container.read(recordingSessionProvider).elapsed,
            Duration.zero,
          );
        } else {
          await capture.end(station);
        }
        if (i == 1) {
          expect(await capture.updateActivity(first.id!, activity), isFalse);
          expect(
            container.read(recordingSessionProvider).startedAt,
            origin.add(const Duration(seconds: 42)),
          );
          expect((await stations.list()).single.startedAt, origin);
        }
        if (i == 2) {
          expect(
            now.difference(station.startedAt),
            const Duration(seconds: 50),
          );
          final rows = await store.stationRecordings(station.id);
          expect(rows[1].recordedAt, origin.add(const Duration(seconds: 42)));
          expect(
            now.difference(rows[1].recordedAt!),
            const Duration(seconds: 8),
          );
          await store.saveQso(
            rows.first.copyWith(
              callsign: const QsoField(value: 'K1EDIT', userEdited: true),
            ),
          );
        }
      }
      expect(mic.starts, 1);
      expect(mic.stops, 1);
      expect(
        (await store.stationRecordings(station.id)).every(
          (row) => row.recordingStatus == RecordingStatus.finishingRealtime,
        ),
        isTrue,
      );
      // Finish the newer transports first. No result can move to another row.
      for (var i = 10; i >= 1; i--) {
        final provider = providers[i - 1];
        provider.sentence(i, finalText: true, operatorRecap: i == 2);
        provider.finish();
      }
      await _until(() => structured.length == 10);
      await container.read(stationQueueProvider.notifier).drain();
      final rows = await store.stationRecordings(station.id);
      expect(structured, List.generate(10, (i) => 'K1LIVE${i + 1}'));
      expect(rows.first.callsign.value, 'K1EDIT');
      expect(rows.first.mapDetails.contactPota, 'CA-0008');
      expect(
        rows.skip(1).map((row) => row.mapDetails.contactPota),
        everyElement(isNull),
      );
      expect(rows.map((row) => row.audioPath).toSet(), hasLength(10));
      for (final (index, row) in rows.indexed) {
        expect(
          row.transcriptSegments.single.text,
          contains('K1LIVE${index + 1}'),
        );
        expect(
          row.transcriptSegments.single.startOffset,
          const Duration(milliseconds: 250),
        );
        expect(row.frequency.value, '14.250');
        expect((await File(row.audioPath!).readAsBytes())[44], index + 1);
      }

      final target = rows[1];
      final recap = parseQuickRecap(
        target.rawTranscript!,
        defaultTime: now,
        existingDraft: target,
      )!;
      expect(recap.callsign.value, 'BG4ABC');
      expect(recap.frequency.value, '14.250');
      expect(recap.receivedRst.value, '57');
      final savedId = await container
          .read(qsoLogProvider.notifier)
          .save(recap.copyWith(status: LogStatus.confirmed));
      expect(savedId, target.id);
      final after = await store.stationRecordings(station.id);
      expect(after.map((row) => row.id), rows.map((row) => row.id));
      expect(
        after.map((row) => row.audioPath),
        rows.map((row) => row.audioPath),
      );
      expect(
        after.map((row) => row.rawTranscript),
        rows.map((row) => row.rawTranscript),
      );
      expect(
        after.map((row) => row.recordedAt),
        rows.map((row) => row.recordedAt),
      );
      expect(after.first.callsign.value, 'K1EDIT');
      expect(after[1].status, LogStatus.confirmed);
      expect(after[1].callsign.value, 'BG4ABC');
      expect(
        after[1].transcriptSegments.single.startOffset,
        const Duration(milliseconds: 250),
      );
      expect((await File(after[1].audioPath!).readAsBytes())[44], 2);
      await expectLater(store.saveQso(recap), throwsStateError);

      final local = await stations.start(
        const StationParameters(),
        allowCloud: false,
      );
      await capture.start(local, realtime: true);
      expect(container.read(stationLiveProvider)!.segmentNumber, 1);
      await mic.write(service, 11);
      await capture.interrupt();
      expect(providers, hasLength(10));
      expect(
        (await store.stationRecordings(local.id)).single.recordingInterrupted,
        isTrue,
      );
      expect(
        (await store.stationRecordings(local.id)).single.recordingStatus,
        RecordingStatus.pending,
      );
      now = now.add(const Duration(seconds: 2));
      await capture.start(local, realtime: true);
      expect(container.read(stationLiveProvider)!.segmentNumber, 2);
      await mic.write(service, 12);
      await capture.finishSegment(local);
      expect(container.read(stationLiveProvider), isNull);
      expect(await store.countStationSegments(local.id), 2);
    },
  );

  test(
    'ten cuts preserve audio ownership, queue order, retry and edits',
    () async {
      final root = await Directory.systemTemp.createTemp('station-session');
      final dbPath = p.join(root.path, 'qso.sqlite');
      var database = AppDatabase(databasePath: dbPath);
      final mic = _Mic();
      final service = RecordAudioCaptureService(
        recorder: mic,
        applicationDirectory: () async => root,
      );
      final artifact = QsoArtifactService(
        appDirectoryProvider: () async => root,
      );
      final releaseFirst = Completer<void>();
      final enteredFirst = Completer<void>();
      final requests = <int>[];
      var failSecond = true;
      final intake = QsoIntakeService(
        createDraftFromAudio: ({required audioPath, qsoStartedAt}) async {
          final wave = await File(audioPath).readAsBytes();
          final sample = wave[44];
          requests.add(sample);
          if (sample == 1) {
            enteredFirst.complete();
            await releaseFirst.future;
          }
          if (sample == 2 && failSecond) {
            throw const SocketException('fixture offline');
          }
          return QsoDraft(
            callsign: QsoField(value: 'K1FIX$sample'),
            dateTime: QsoField(value: qsoStartedAt),
            band: const QsoField(value: '20m'),
            frequency: const QsoField(value: '99.999'),
            mode: const QsoField(value: 'CW'),
            sentRst: const QsoField(value: '59'),
            receivedRst: const QsoField(value: '57'),
            status: LogStatus.needsReview,
            rawTranscript: 'Synthetic QSO $sample',
          );
        },
        createDraftFromText: (_, {dateTime, audioPath}) async =>
            throw StateError('Unexpected text request'),
        loadSettings: () async => const AppSettings.defaults(),
        artifactService: artifact,
      );

      ProviderContainer open() => ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          audioCaptureServiceProvider.overrideWithValue(service),
          qsoArtifactServiceProvider.overrideWithValue(artifact),
          qsoIntakeServiceProvider.overrideWithValue(intake),
          cloudNetworkProvider.overrideWithValue(const _ReachableNetwork()),
        ],
      );
      var container = open();
      addTearDown(() async {
        container.dispose();
        await service.dispose();
        await (await database.instance).close();
        await root.delete(recursive: true);
      });

      final stationRepo = container.read(stationRepositoryProvider);
      var station = await stationRepo.start(
        const StationParameters(
          name: 'Fixture A',
          frequency: '14.250',
          mode: 'USB',
          power: '5 W',
          location: 'Site A',
        ),
        allowCloud: true,
      );
      final capture = container.read(stationCaptureProvider.notifier);
      await capture.start(station);
      final repository = container.read(qsoRepositoryProvider);
      for (var sample = 1; sample <= 10; sample++) {
        await mic.write(service, sample);
        if (sample == 5) {
          await stationRepo.updateParameters(
            station.id,
            const StationParameters(
              name: 'Fixture B',
              frequency: '145.500',
              mode: 'FM',
              power: '10 W',
              location: 'Site B',
            ),
          );
          station = (await stationRepo.list()).single;
        }
        if (sample < 10) {
          await capture.next(station);
        } else {
          await capture.end(station);
        }
        if (sample == 1) await enteredFirst.future;
      }
      expect(mic.starts, 1);
      expect(mic.stops, 1);
      expect(requests, [1]);
      final pending = await repository.stationRecordings(station.id);
      expect(pending, hasLength(10));
      expect(pending.map((draft) => draft.audioPath).toSet(), hasLength(10));
      expect(pending.map((draft) => draft.recordedAt).toSet(), hasLength(10));
      for (final (index, draft) in pending.indexed) {
        expect((await File(draft.audioPath!).readAsBytes()).sublist(44), [
          index + 1,
          0,
          index + 1,
          0,
        ]);
        expect(draft.frequency.value, index < 5 ? '14.250' : '145.500');
        expect(draft.power?.value, index < 5 ? '5 W' : '10 W');
        expect(draft.stationLocation, index < 5 ? 'Site A' : 'Site B');
        expect(draft.recordedAt, draft.dateTime.value?.toUtc());
      }
      await container
          .read(qsoLogProvider.notifier)
          .save(
            pending.first.copyWith(
              callsign: const QsoField(value: 'K1MAN', userEdited: true),
            ),
          );
      releaseFirst.complete();
      await container.read(stationQueueProvider.notifier).drain();
      expect(requests, List.generate(10, (index) => index + 1));

      container.dispose();
      await (await database.instance).close();
      database = AppDatabase(databasePath: dbPath);
      container = open();
      final reopened = container.read(qsoRepositoryProvider);
      final rows = await reopened.stationRecordings(station.id);
      expect(rows.map((draft) => draft.id), pending.map((draft) => draft.id));
      expect(rows.first.callsign.value, 'K1MAN');
      expect(rows.first.recordingStatus, RecordingStatus.pending);
      expect(rows[1].recordingStatus, RecordingStatus.failed);
      expect(
        rows.skip(2).map((draft) => draft.callsign.value),
        List.generate(8, (index) => 'K1FIX${index + 3}'),
      );
      expect(
        (await container.read(stationRepositoryProvider).list()).single.endedAt,
        isNotNull,
      );
      failSecond = false;
      await container.read(qsoLogProvider.future);
      final log = container.read(qsoLogProvider.notifier);
      final retry = log.processRecording(rows[1].id!);
      expect(identical(retry, log.processRecording(rows[1].id!)), isTrue);
      expect((await retry)?.callsign.value, 'K1FIX2');
      expect(await reopened.stationRecordings(station.id), hasLength(10));
      expect(requests.last, 2);
    },
  );

  test(
    'local boundaries can be joined; backup restores association and disables cloud',
    () async {
      final root = await Directory.systemTemp.createTemp('station-local');
      final database = AppDatabase(
        databasePath: p.join(root.path, 'qso.sqlite'),
      );
      final target = await Directory(p.join(root.path, 'target')).create();
      final restored = AppDatabase(
        databasePath: p.join(target.path, 'qso.sqlite'),
      );
      final mic = _Mic();
      final service = RecordAudioCaptureService(
        recorder: mic,
        applicationDirectory: () async => root,
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          audioCaptureServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await service.dispose();
        await (await database.instance).close();
        await (await restored.instance).close();
        await root.delete(recursive: true);
      });
      final station = await container
          .read(stationRepositoryProvider)
          .start(
            const StationParameters(frequency: '14.250'),
            allowCloud: false,
          );
      final capture = container.read(stationCaptureProvider.notifier);
      await capture.start(station);
      await mic.write(service, 1);
      await capture.next(station);
      await mic.write(service, 2);
      await capture.end(station);
      final repository = container.read(qsoRepositoryProvider);
      final rows = await repository.stationRecordings(station.id);
      expect(rows.map((draft) => draft.recordingStatus), [
        RecordingStatus.pending,
        RecordingStatus.pending,
      ]);
      expect(container.read(stationQueueProvider), isNull);
      final output = File(p.join(root.path, 'audio', 'joined.wav'));
      await joinCapturedWavs(
        File(rows[0].audioPath!),
        File(rows[1].audioPath!),
        output,
      );
      await repository.joinStationSegments(rows[0], rows[1], output.path);
      final joined = (await repository.stationRecordings(station.id)).single;
      expect(joined.recordedAt, rows[0].recordedAt);
      expect((await output.readAsBytes()).sublist(44), [
        1,
        0,
        1,
        0,
        2,
        0,
        2,
        0,
      ]);
      final archive = File(p.join(root.path, 'station.qsobak'));
      await LocalBackupService(database, () async => root).write(archive);
      final backup = LocalBackupService(restored, () async => target);
      final preview = await backup.inspect(archive);
      expect(preview.audioFiles, 1);
      expect((await backup.restore(preview, restoreSettings: true)).added, 1);
      final db = await restored.instance;
      final session = (await db.query('station_sessions')).single;
      expect(session['id'], station.id);
      expect(session['allow_cloud'], 0);
      expect(
        (await db.query('qso_logs')).single['station_session_id'],
        station.id,
      );
    },
  );
}

class _ReachableNetwork extends CloudNetwork {
  const _ReachableNetwork();

  @override
  Future<CloudNetworkStatus> current() async => CloudNetworkStatus.wifi;
}

class _Mic implements AudioRecorder {
  _Mic({this.onPermission});
  final Future<bool> Function()? onPermission;
  final _pcm = StreamController<Uint8List>.broadcast();
  int starts = 0;
  int stops = 0;

  @override
  Future<bool> hasPermission({bool request = true}) async =>
      await onPermission?.call() ?? true;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    starts++;
    return _pcm.stream;
  }

  Future<void> write(RecordAudioCaptureService service, int sample) async {
    final delivered = service.frames.first;
    _pcm.add(Uint8List.fromList([sample, 0, sample, 0]));
    await delivered;
  }

  @override
  Future<String?> stop() async {
    stops++;
    return null;
  }

  @override
  Future<void> dispose() => _pcm.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _until(bool Function() condition) async {
  for (var attempt = 0; attempt < 500 && !condition(); attempt++) {
    await Future<void>.delayed(const Duration(milliseconds: 4));
  }
  expect(condition(), isTrue);
}

class _LiveFixture implements SpeechTranscriptionProvider {
  final _events = StreamController<TranscriptSegment>.broadcast(sync: true);
  final _finished = Completer<void>();
  final frames = <int>[];

  @override
  Stream<TranscriptSegment> get transcriptEvents => _events.stream;

  @override
  Future<void> startSession() async {}

  @override
  Future<void> sendAudioFrame(AudioFrame frame) async =>
      frames.add(frame.bytes.first);

  @override
  Future<void> stop() async {
    await _finished.future;
    await _events.close();
  }

  void finish() {
    if (!_finished.isCompleted) _finished.complete();
  }

  void sentence(
    int index, {
    required bool finalText,
    bool operatorRecap = false,
  }) {
    final text = operatorRecap
        ? 'Worked BG4ABC, 14.275 MHz, USB, sent 59, received 57. K1LIVE$index'
        : 'K1LIVE$index sent 59';
    _events.add(
      TranscriptSegment(
        id: 'utterance',
        speaker: operatorRecap
            ? TranscriptSpeaker.self
            : TranscriptSpeaker.other,
        text: finalText ? text : 'K1LI',
        isFinal: finalText,
        speechStartOffset: const Duration(milliseconds: 250),
        startOffset: const Duration(milliseconds: 250),
        endOffset: const Duration(milliseconds: 400),
      ),
    );
  }
}
