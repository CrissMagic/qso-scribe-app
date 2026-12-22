import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'v31 transcript enums upgrade losslessly and older writes cannot erase v32 timing',
    () async {
      final dir = await Directory.systemTemp.createTemp('qso-v31-upgrade');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, AppDatabase.databaseName);
      final source = AppDatabase(databasePath: path);
      const time = '2026-12-22T00:00:00.000Z';
      final repository = QsoRepository(source);
      final id = await repository.saveQso(
        const QsoDraft(
          callsign: QsoField(value: ''),
          dateTime: QsoField(value: null),
          band: QsoField(value: ''),
          frequency: QsoField(value: ''),
          mode: QsoField(value: ''),
          sentRst: QsoField(value: ''),
          receivedRst: QsoField(value: ''),
          status: LogStatus.needsReview,
          vrn76Audio: true,
          rawTranscript: '频道接收\n归属待确认',
        ),
      );
      final legacy = await source.instance;
      for (final action in ['delete', 'update']) {
        await legacy.execute('DROP TRIGGER guard_radio_timeline_$action');
      }
      await legacy.execute(
        'ALTER TABLE transcript_segments DROP COLUMN recording_audio_offset_ms',
      );
      await legacy.execute(
        'ALTER TABLE transcript_segments DROP COLUMN event_id',
      );
      for (final (speaker, text, start, end) in [
        ('channelReceive', '频道接收', 0, 1000),
        ('localTransmit', '', 4000, 6000),
        ('radioUncertain', '归属待确认', 1000, 2000),
      ]) {
        await legacy.insert('transcript_segments', {
          'qso_id': id,
          'speaker': speaker,
          'text': text,
          'is_final': 1,
          'start_offset_ms': start,
          'end_offset_ms': end,
          'created_at': time,
        });
      }
      final v31 = await legacy.query('transcript_segments', orderBy: 'id');
      await legacy.setVersion(17);
      await legacy.close();
      final upgraded = AppDatabase(databasePath: path);
      final db = await upgraded.instance;
      final v32Repo = QsoRepository(upgraded);
      final saved = (await v32Repo.findQso(id))!;
      expect(
        saved.transcriptSegments.map((turn) => turn.speaker.name),
        v31.map((turn) => turn['speaker']),
      );
      expect(await db.query('transcript_segments', orderBy: 'id'), [
        for (final row in v31)
          {...row, 'event_id': null, 'recording_audio_offset_ms': null},
      ]);
      await v32Repo.saveQso(
        saved.copyWith(
          transcriptSegments: [
            for (final turn in saved.transcriptSegments)
              turn.isRadioTransmitMarker
                  ? turn.copyWith(
                      id: 'stable-tx',
                      recordingAudioOffset: const Duration(seconds: 1),
                    )
                  : turn,
          ],
        ),
      );
      final protected = await db.query('transcript_segments', orderBy: 'id');
      await db.close();
      final rollback = await openDatabase(
        path,
        version: 17,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      );
      expect(await rollback.getVersion(), 17);
      await expectLater(
        rollback.delete('transcript_segments'),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        rollback.delete('qso_logs'),
        throwsA(isA<DatabaseException>()),
      );
      expect(
        await rollback.query('transcript_segments', orderBy: 'id'),
        protected,
      );
      await rollback.close();
      final reopened = await AppDatabase(databasePath: path).instance;
      addTearDown(reopened.close);
      expect(await reopened.getVersion(), 18);
      expect(
        await reopened.query('transcript_segments', orderBy: 'id'),
        protected,
      );
    },
  );

  for (final version in [12, 13]) {
    test(
      'SQLite v$version upgrades to the latest schema without changing old data',
      () async {
        final dir = await Directory.systemTemp.createTemp('qso-v12-upgrade');
        final path = p.join(dir.path, AppDatabase.databaseName);
        final columns = [
          if (version == 12) ...[
            'recording_status',
            'recording_interrupted',
            'manual_entry',
          ],
          'station_session_id',
          'station_location',
          'recorded_at',
        ];
        final created = await AppDatabase(databasePath: path).instance;
        await created.execute('DROP INDEX qso_station_session');
        await created.execute('DROP TABLE station_sessions');
        for (final column in columns) {
          await created.execute('ALTER TABLE qso_logs DROP COLUMN $column');
        }
        final log = {
          'id': 'legacy',
          'status': 'confirmed',
          'callsign': 'K1LEG',
          'callsign_confidence': 1.0,
          'callsign_user_edited': 1,
          'qso_datetime': '2026-12-09T00:00:00.000Z',
          'band': '20m',
          'frequency': '14.250',
          'mode': 'USB',
          'sent_rst': '59',
          'received_rst': '57',
          'raw_transcript': 'Legacy fixture',
          'created_at': '2026-12-09T00:00:00.000Z',
          'updated_at': '2026-12-09T00:00:00.000Z',
        };
        await created.insert('qso_logs', log);
        await created.insert('transcript_segments', {
          'qso_id': 'legacy',
          'speaker': 'other',
          'text': 'Legacy fixture',
          'is_final': 1,
          'created_at': '2026-12-09T00:00:00.000Z',
        });
        await created.insert('app_settings', {
          'key': 'qrzApiKey',
          'value': 'synthetic-key',
        });
        await created.setVersion(version);
        await created.close();
        final upgraded = await AppDatabase(databasePath: path).instance;
        addTearDown(() async {
          await upgraded.close();
          await dir.delete(recursive: true);
        });
        final row = (await upgraded.query('qso_logs')).single;
        expect(row, containsPair('recording_status', null));
        expect(row, containsPair('recording_interrupted', 0));
        expect(row, containsPair('manual_entry', 0));
        expect(row, containsPair('station_session_id', null));
        expect(row, containsPair('recorded_at', null));
        expect(await upgraded.getVersion(), AppDatabase.databaseVersion);
        expect(await upgraded.query('station_sessions'), isEmpty);
        for (final field in log.entries) {
          expect(row[field.key], field.value);
        }
        expect(
          (await upgraded.query('transcript_segments')).single['qso_id'],
          'legacy',
        );
        expect(
          (await upgraded.query(
            'app_settings',
            where: "key = 'qrzApiKey'",
          )).single['value'],
          'synthetic-key',
        );
      },
    );
  }

  test('真实 SQLite 文件从 v8 升级到当前版本并保留原有 QSO', () async {
    final tempDir = await Directory.systemTemp.createTemp(
      'qso_scribe_v8_to_v10_',
    );
    final databasePath = p.join(tempDir.path, AppDatabase.databaseName);
    Database? opened;
    try {
      final legacy = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 8,
          onCreate: (db, version) async {
            await db.execute('''
CREATE TABLE qso_logs (
  id TEXT PRIMARY KEY
)
''');
            await db.insert('qso_logs', {'id': 'legacy-qso'});
          },
        ),
      );
      await legacy.close();

      final database = await AppDatabase(databasePath: databasePath).instance;
      opened = database;

      expect(await database.getVersion(), AppDatabase.databaseVersion);
      expect(
        await database.query(
          'qso_logs',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: ['legacy-qso'],
        ),
        [
          {'id': 'legacy-qso'},
        ],
      );
      expect(
        await database.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          ['logbook_uploads'],
        ),
        isNotEmpty,
      );
      expect(
        await database.rawQuery(
          "SELECT name FROM pragma_table_info('qso_logs') WHERE name = ?",
          ['field_metadata'],
        ),
        isNotEmpty,
      );
      expect(
        await database.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name = ?",
          ['idx_logbook_uploads_qso'],
        ),
        isNotEmpty,
      );
    } finally {
      await opened?.close();
      await tempDir.delete(recursive: true);
    }
  });

  test('v10 原始转写升级为单个待确认分段并增加时间轴列', () async {
    final tempDir = await Directory.systemTemp.createTemp(
      'qso_scribe_v10_to_v11_',
    );
    final databasePath = p.join(tempDir.path, AppDatabase.databaseName);
    Database? opened;
    try {
      final legacy = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 10,
          onCreate: (db, version) async {
            await db.execute('''
CREATE TABLE qso_logs (
  id TEXT PRIMARY KEY,
  raw_transcript TEXT,
  updated_at TEXT NOT NULL
)
''');
            await db.execute('''
CREATE TABLE transcript_segments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  qso_id TEXT NOT NULL,
  speaker TEXT NOT NULL,
  text TEXT NOT NULL,
  is_final INTEGER NOT NULL,
  created_at TEXT NOT NULL
)
''');
            await db.insert('qso_logs', {
              'id': 'legacy-qso',
              'raw_transcript': 'K1ABC five nine',
              'updated_at': '2026-07-22T08:00:00.000Z',
            });
          },
        ),
      );
      await legacy.close();

      final database = await AppDatabase(databasePath: databasePath).instance;
      opened = database;

      final columns = await database.rawQuery(
        "SELECT name FROM pragma_table_info('transcript_segments')",
      );
      expect(
        columns.map((row) => row['name']),
        containsAll(['start_offset_ms', 'end_offset_ms']),
      );
      expect(
        await database.query(
          'transcript_segments',
          columns: [
            'qso_id',
            'speaker',
            'text',
            'is_final',
            'start_offset_ms',
            'end_offset_ms',
          ],
        ),
        [
          {
            'qso_id': 'legacy-qso',
            'speaker': 'unknown',
            'text': 'K1ABC five nine',
            'is_final': 1,
            'start_offset_ms': null,
            'end_offset_ms': null,
          },
        ],
      );
    } finally {
      await opened?.close();
      await tempDir.delete(recursive: true);
    }
  });
}
