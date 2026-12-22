import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory root;
  late Directory origin;
  late Directory target;
  late AppDatabase from;
  late AppDatabase to;
  late QsoRepository source;
  late QsoRepository destination;
  late LocalBackupService export;
  late LocalBackupService restore;
  late File archive;
  late File audio;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    root = await Directory.systemTemp.createTemp('qso-backup-test');
    origin = await Directory(p.join(root.path, 'source-install')).create();
    target = await Directory(p.join(root.path, 'target-install')).create();
    from = AppDatabase(databasePath: p.join(origin.path, 'qso.sqlite'));
    to = AppDatabase(databasePath: p.join(target.path, 'qso.sqlite'));
    source = QsoRepository(from);
    destination = QsoRepository(to);
    export = LocalBackupService(from, () async => origin);
    restore = LocalBackupService(to, () async => target);
    archive = File(p.join(root.path, 'backup.qsobak'));
    final audioDir = await Directory(p.join(origin.path, 'audio')).create();
    audio = File(p.join(audioDir.path, 'recording.wav'));
    await audio.writeAsBytes([
      ...wavHeader(dataLength: 4, sampleRate: 16000, channels: 1),
      4,
      2,
      0,
      1,
    ]);
  });

  tearDown(() async {
    await (await from.instance).close();
    await (await to.instance).close();
    await root.delete(recursive: true);
  });

  QsoDraft qso(String id, String callsign) => QsoDraft(
    id: id,
    callsign: QsoField(value: callsign, userEdited: true),
    dateTime: QsoField(value: DateTime.utc(2026, 12, 14, 9)),
    band: const QsoField(value: '20m'),
    frequency: const QsoField(value: '14.250'),
    mode: const QsoField(value: 'USB'),
    sentRst: const QsoField(value: '59'),
    receivedRst: const QsoField(value: '57'),
    status: LogStatus.needsReview,
    notes: const QsoField(
      value: 'Synthetic fixture',
      confidence: 0.4,
      sourceText: 'fixture',
    ),
  );

  test(
    'round trip restores remapped audio, draft state, transcript links and safe settings',
    () async {
      final id = await source.saveQso(
        qso('with-audio', 'K1ABC').copyWith(
          audioPath: audio.path,
          recordingStatus: RecordingStatus.pending,
          recordingInterrupted: true,
          rawTranscript: 'Synthetic transcript',
          transcriptSegments: const [
            TranscriptSegment(
              speaker: TranscriptSpeaker.other,
              text: 'Synthetic transcript',
              isFinal: true,
              startOffset: Duration.zero,
              endOffset: Duration(milliseconds: 1),
            ),
          ],
        ),
      );
      await source.saveQso(qso('conflict', 'K1OLD'));
      await destination.saveQso(qso('conflict', 'K1NEW'));
      final originDb = await from.instance;
      final now = DateTime.now().toUtc().toIso8601String();
      await originDb.insert('import_jobs', {
        'id': 'job',
        'source_type': 'audio',
        'source_path': audio.path,
        'status': 'completed',
        'generated_qso_id': id,
        'created_at': now,
        'updated_at': now,
      });
      await originDb.insert('provider_profiles', {
        'id': 'private-provider',
        'name': 'Fixture',
        'type': 'openai',
        'api_key': 'fixture-ai-secret',
        'created_at': now,
        'updated_at': now,
      });
      await originDb.insert('app_settings', {
        'key': 'qrzApiKey',
        'value': 'fixture-qrz-secret',
      });
      await originDb.insert('app_settings', {
        'key': 'callsign',
        'value': 'K1OWN',
      });
      await originDb.insert('logbook_uploads', {
        'id': 'legacy-qrz',
        'qso_id': id,
        'logbook': 'qrz',
        'status': 'failed',
        'error_message': 'Duplicate QSO fixture-private-provider-response',
        'created_at': now,
        'updated_at': now,
      });
      final destinationDb = await to.instance;
      await destinationDb.insert('app_settings', {
        'key': 'qrzApiKey',
        'value': 'local-qrz',
      });
      await export.write(archive);
      final bytes = String.fromCharCodes(await archive.readAsBytes());
      expect(bytes, isNot(contains('fixture-ai-secret')));
      expect(bytes, isNot(contains('fixture-qrz-secret')));
      expect(bytes, isNot(contains('private-provider')));
      expect(bytes, isNot(contains('fixture-private-provider-response')));
      expect(bytes, isNot(contains('source-install')));

      final preview = await restore.inspect(archive);
      expect(preview.logs, 2);
      expect(preview.existingLogs, 1);
      expect(preview.audioFiles, 1);
      expect(preview.transcripts, 1);
      expect(await restore.restore(preview, restoreSettings: true), (
        added: 1,
        skipped: 1,
      ));
      final row = (await destination.findQso(id))!;
      expect(row.recordingStatus, RecordingStatus.pending);
      expect(row.recordingInterrupted, isTrue);
      expect(row.notes!.sourceText, 'fixture');
      expect(row.rawTranscript, 'Synthetic transcript');
      expect(row.transcriptSegments.single.audioPath, row.audioPath);
      expect(p.isWithin(target.path, row.audioPath!), isTrue);
      expect(
        await File(row.audioPath!).readAsBytes(),
        await audio.readAsBytes(),
      );
      expect((await destination.findQso('conflict'))!.callsign.value, 'K1NEW');
      final upload = (await destinationDb.query('logbook_uploads')).single;
      expect(upload['status'], 'pending');
      expect(upload['error_message'], isNull);
      final job = (await destinationDb.query('import_jobs')).single;
      expect(job['generated_qso_id'], id);
      expect(p.isWithin(target.path, job['source_path'] as String), isTrue);
      expect(job['source_path'], isNot(row.audioPath));
      final settings = {
        for (final setting in await destinationDb.query('app_settings'))
          setting['key']: setting['value'],
      };
      expect(settings['qrzApiKey'], 'local-qrz');
      expect(settings['callsign'], 'K1OWN');
      expect(await restore.restore(preview, restoreSettings: true), (
        added: 0,
        skipped: 2,
      ));
      expect(await destination.listQsos(), hasLength(2));
    },
  );

  test('truncated and corrupted backups cannot modify local data', () async {
    await source.saveQso(
      qso('remote', 'K1ABC').copyWith(audioPath: audio.path),
    );
    await destination.saveQso(qso('local', 'K1DEF'));
    await export.write(archive);
    final selected = await restore.inspect(archive);
    final bytes = await archive.readAsBytes();
    await archive.writeAsBytes(bytes.sublist(0, bytes.length - 1));
    await expectLater(restore.inspect(archive), throwsFormatException);
    bytes[bytes.length - 1] ^= 1;
    await archive.writeAsBytes(bytes);
    await expectLater(
      restore.restore(selected, restoreSettings: true),
      throwsFormatException,
    );
    expect((await destination.listQsos()).single.id, 'local');
  });

  test(
    'preflight rejects path traversal even when the manifest digest matches',
    () async {
      await source.saveQso(
        qso('remote', 'K1ABC').copyWith(audioPath: audio.path),
      );
      await export.write(archive);
      final bytes = await archive.readAsBytes();
      final oldLength = ByteData.sublistView(bytes, 8, 12).getUint32(0);
      final changed = utf8.encode(
        utf8
            .decode(bytes.sublist(44, 44 + oldLength))
            .replaceAll('0.wav', '../outside.wav'),
      );
      final length = ByteData(4)..setUint32(0, changed.length);
      await archive.writeAsBytes([
        ...bytes.sublist(0, 8),
        ...length.buffer.asUint8List(),
        ...sha256.convert(changed).bytes,
        ...changed,
        ...bytes.sublist(44 + oldLength),
      ]);
      await expectLater(restore.inspect(archive), throwsFormatException);
      expect(await destination.listQsos(), isEmpty);
      expect(await File(p.join(target.path, 'outside.wav')).exists(), isFalse);
    },
  );

  for (final version in [1, 3, 4]) {
    test(
      'opens a version $version backup without the v5 timeline columns',
      () async {
        await source.saveQso(
          qso('legacy', 'K1LEG').copyWith(
            audioPath: audio.path,
            transcriptSegments: const [
              TranscriptSegment(
                speaker: TranscriptSpeaker.other,
                text: 'Legacy voice',
                isFinal: true,
              ),
              TranscriptSegment(
                speaker: TranscriptSpeaker.channelReceive,
                text: 'Received',
                isFinal: true,
              ),
              TranscriptSegment(
                speaker: TranscriptSpeaker.localTransmit,
                text: '',
                isFinal: true,
              ),
              TranscriptSegment(
                speaker: TranscriptSpeaker.radioUncertain,
                text: 'Uncertain',
                isFinal: true,
              ),
            ],
          ),
        );
        await export.write(archive);
        final bytes = await archive.readAsBytes();
        final length = ByteData.sublistView(bytes, 8, 12).getUint32(0);
        final manifest =
            jsonDecode(utf8.decode(bytes.sublist(44, 44 + length))) as Map;
        final rows = manifest['rows'] as Map;
        if (version < 4) rows.remove('contest_serials');
        for (final row in (rows['transcript_segments'] as List).cast<Map>()) {
          row.remove('event_id');
          row.remove('recording_audio_offset_ms');
        }
        if (version == 1) {
          rows.remove('station_sessions');
          rows.remove('qsl_tracking');
          final row = (rows['qso_logs'] as List).single as Map;
          row.remove('station_session_id');
          row.remove('station_location');
          row.remove('recorded_at');
        }
        manifest['version'] = version;
        final legacy = utf8.encode(jsonEncode(manifest));
        final legacyLength = ByteData(4)..setUint32(0, legacy.length);
        await archive.writeAsBytes([
          ...bytes.sublist(0, 8),
          ...legacyLength.buffer.asUint8List(),
          ...sha256.convert(legacy).bytes,
          ...legacy,
          ...bytes.sublist(44 + length),
        ]);
        final preview = await restore.inspect(archive);
        expect(
          (await restore.restore(preview, restoreSettings: true)).added,
          1,
        );
        final saved = (await destination.findQso('legacy'))!;
        expect(saved.stationSessionId, isNull);
        expect(saved.callsign.value, 'K1LEG');
        expect(saved.transcriptSegments.map((turn) => turn.speaker), [
          TranscriptSpeaker.other,
          TranscriptSpeaker.channelReceive,
          TranscriptSpeaker.localTransmit,
          TranscriptSpeaker.radioUncertain,
        ]);
        expect(
          await File(saved.audioPath!).readAsBytes(),
          await audio.readAsBytes(),
        );
      },
    );
  }

  test(
    'a database failure rolls back inserted rows and staged audio',
    () async {
      // Restore insertion order follows the backup snapshot's table order.
      await source.saveQso(
        qso('good', 'K1ABC').copyWith(audioPath: audio.path),
      );
      await source.saveQso(qso('bad', 'K1DEF'));
      await export.write(archive);
      final preview = await restore.inspect(archive);
      final db = await to.instance;
      await db.execute('''
CREATE TRIGGER fail_restore BEFORE INSERT ON qso_logs
WHEN NEW.id = 'bad' BEGIN SELECT RAISE(ABORT, 'fixture'); END;
''');
      await expectLater(
        restore.restore(preview, restoreSettings: true),
        throwsA(isA<DatabaseException>()),
      );
      expect(await destination.listQsos(), isEmpty);
      expect(
        await Directory(p.join(target.path, 'restored-audio')).list().toList(),
        isEmpty,
      );
      await db.execute('DROP TRIGGER fail_restore');
      expect(await restore.restore(preview, restoreSettings: true), (
        added: 2,
        skipped: 0,
      ));
    },
  );
}
