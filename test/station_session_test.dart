import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qso_artifact_service.dart';
import 'package:qso_scribe_app/src/services/qso_intake_service.dart';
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

class _Mic implements AudioRecorder {
  final _pcm = StreamController<Uint8List>.broadcast();
  int starts = 0;
  int stops = 0;

  @override
  Future<bool> hasPermission({bool request = true}) async => true;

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
