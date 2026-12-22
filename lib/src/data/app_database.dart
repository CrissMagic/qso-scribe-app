import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({Database? database, String? databasePath})
    : _database = database,
      _databasePath = databasePath;

  static const databaseName = 'qso_scribe.db';
  static const databaseVersion = 18;

  Database? _database;
  final String? _databasePath;

  Future<Database> get instance async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }

    final configuredPath = _databasePath;
    final dbPath =
        configuredPath ??
        p.join((await getApplicationDocumentsDirectory()).path, databaseName);
    final opened = await openDatabase(
      dbPath,
      version: databaseVersion,
      onCreate: _create,
      onUpgrade: _upgrade,
      onDowngrade: (_, _, _) => throw StateError('database_requires_newer_app'),
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
    _database = opened;
    return opened;
  }

  static Future<void> _create(Database db, int version) async {
    await _createCoreTables(db);
    await _createStationSessions(db);
    await _addCloudUsageColumns(db);
    await _createQslTracking(db);
    await _createContestSerials(db);
    await _addRecordingTimeline(db);
    await _seedSettings(db);
  }

  static Future<void> _upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _migrateToV2(db);
    }
    if (oldVersion < 3) {
      await _migrateToV3(db);
    }
    if (oldVersion < 4) {
      await _migrateToV4(db);
    }
    if (oldVersion < 5) {
      await _migrateToV5(db);
    }
    if (oldVersion < 6) {
      await _migrateToV6(db);
    }
    if (oldVersion < 7) {
      await _migrateToV7(db);
    }
    if (oldVersion < 8) {
      await _migrateToV8(db);
    }
    if (oldVersion < 9) {
      await _migrateToV9(db);
    }
    if (oldVersion < 10) {
      await _migrateToV10(db);
    }
    if (oldVersion < 11) {
      await _migrateToV11(db);
    }
    if (oldVersion < 12) {
      final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
      for (final name in ['fmo_relay_uid', 'fmo_relay_name']) {
        if (!columns.any((row) => row['name'] == name)) {
          await db.execute('ALTER TABLE qso_logs ADD COLUMN $name TEXT');
        }
      }
    }
    if (oldVersion < 13) {
      final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
      if (!columns.any((row) => row['name'] == 'recording_status')) {
        await db.execute(
          'ALTER TABLE qso_logs ADD COLUMN recording_status TEXT',
        );
        await db.execute(
          'ALTER TABLE qso_logs ADD COLUMN recording_interrupted INTEGER NOT NULL DEFAULT 0',
        );
        await db.execute(
          'ALTER TABLE qso_logs ADD COLUMN manual_entry INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 14) await _createStationSessions(db);
    if (oldVersion < 15) await _addCloudUsageColumns(db);
    if (oldVersion < 16) await _createQslTracking(db);
    if (oldVersion < 17) await _createContestSerials(db);
    if (oldVersion < 18) await _addRecordingTimeline(db);
  }

  static Future<void> _addRecordingTimeline(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(transcript_segments)');
    if (!columns.any((column) => column['name'] == 'event_id')) {
      await db.execute(
        'ALTER TABLE transcript_segments ADD COLUMN event_id TEXT',
      );
    }
    if (!columns.any(
      (column) => column['name'] == 'recording_audio_offset_ms',
    )) {
      await db.execute(
        'ALTER TABLE transcript_segments ADD COLUMN recording_audio_offset_ms INTEGER',
      );
    }
    // The v31 client can lower user_version without a downgrade callback.
    // Older SQLite engines without table-valued PRAGMAs use the v5 backup
    // boundary; installing the trigger there would block v32 writes as well.
    try {
      await db.rawQuery('SELECT user_version FROM pragma_user_version');
    } on DatabaseException catch (error) {
      if (!error.toString().contains('no such table: pragma_user_version')) {
        rethrow;
      }
      return;
    }
    for (final operation in ['DELETE', 'UPDATE']) {
      await db.execute('''
CREATE TRIGGER IF NOT EXISTS guard_radio_timeline_${operation.toLowerCase()}
BEFORE $operation ON transcript_segments
WHEN (OLD.event_id IS NOT NULL OR OLD.recording_audio_offset_ms IS NOT NULL)
 AND (SELECT user_version FROM pragma_user_version) < 18
BEGIN
  SELECT RAISE(ABORT, 'recording_timeline_requires_newer_app');
END
''');
    }
  }

  static Future<void> _createContestSerials(Database db) => db.execute('''
CREATE TABLE IF NOT EXISTS contest_serials (
  station_session_id TEXT NOT NULL REFERENCES station_sessions(id) ON DELETE CASCADE,
  serial INTEGER NOT NULL CHECK (serial BETWEEN 1 AND 999999),
  owner_id TEXT NOT NULL,
  PRIMARY KEY (station_session_id, serial)
) WITHOUT ROWID
''');

  static Future<void> _createQslTracking(Database db) => db.execute('''
CREATE TABLE IF NOT EXISTS qsl_tracking (
  qso_id TEXT PRIMARY KEY NOT NULL REFERENCES qso_logs(id) ON DELETE CASCADE,
  outgoing TEXT NOT NULL CHECK (outgoing IN ('unmarked', 'pending', 'sent')),
  incoming TEXT NOT NULL CHECK (incoming IN ('unmarked', 'pending', 'received'))
)
''');

  static Future<void> _addCloudUsageColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(token_usage)');
    if (columns.isEmpty) await _migrateToV7(db);
    for (final (name, type) in [
      ('audio_ms', 'INTEGER'),
      ('outcome', 'TEXT'),
      ('price_scope', 'TEXT'),
    ]) {
      if (!columns.any((row) => row['name'] == name)) {
        await db.execute('ALTER TABLE token_usage ADD COLUMN $name $type');
      }
    }
  }

  static Future<void> _createStationSessions(Database db) async {
    await db.execute('''
CREATE TABLE station_sessions (
  id TEXT PRIMARY KEY,
  started_at TEXT NOT NULL,
  ended_at TEXT,
  parameters TEXT NOT NULL,
  allow_cloud INTEGER NOT NULL CHECK (allow_cloud IN (0, 1))
)
''');
    await db.execute('''
CREATE UNIQUE INDEX one_open_station_session
ON station_sessions ((1)) WHERE ended_at IS NULL
''');
    await db.execute('ALTER TABLE qso_logs ADD COLUMN station_session_id TEXT');
    await db.execute('ALTER TABLE qso_logs ADD COLUMN station_location TEXT');
    await db.execute('ALTER TABLE qso_logs ADD COLUMN recorded_at TEXT');
    await db.execute('''
CREATE INDEX qso_station_session ON qso_logs (station_session_id, recorded_at)
''');
  }

  static Future<void> _createCoreTables(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS app_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS provider_profiles (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  base_url TEXT,
  api_key TEXT,
  user_configured INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS model_assignments (
  task TEXT PRIMARY KEY,
  provider_id TEXT NOT NULL,
  model_id TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY(provider_id) REFERENCES provider_profiles(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS qso_logs (
  id TEXT PRIMARY KEY,
  status TEXT NOT NULL,
  callsign TEXT NOT NULL,
  callsign_confidence REAL NOT NULL,
  callsign_user_edited INTEGER NOT NULL,
  callsign_source_text TEXT,
  qso_datetime TEXT,
  fmo_relay_uid TEXT,
  fmo_relay_name TEXT,
  band TEXT NOT NULL,
  frequency TEXT NOT NULL,
  mode TEXT NOT NULL,
  sent_rst TEXT NOT NULL,
  received_rst TEXT NOT NULL,
  name TEXT,
  qth TEXT,
  qth_confidence REAL,
  notes TEXT,
  rig TEXT,
  antenna TEXT,
  power TEXT,
  audio_path TEXT,
  original_audio_deleted INTEGER NOT NULL DEFAULT 0,
  recording_status TEXT,
  recording_interrupted INTEGER NOT NULL DEFAULT 0,
  manual_entry INTEGER NOT NULL DEFAULT 0,
  raw_transcript TEXT,
  field_metadata TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_status ON qso_logs(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_datetime ON qso_logs(qso_datetime)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_band ON qso_logs(band)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_mode ON qso_logs(mode)',
    );

    await _createTranscriptSegmentTable(db);

    await db.execute('''
CREATE TABLE IF NOT EXISTS import_jobs (
  id TEXT PRIMARY KEY,
  source_type TEXT NOT NULL,
  source_path TEXT,
  raw_text TEXT,
  status TEXT NOT NULL,
  generated_qso_id TEXT,
  error_message TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY(generated_qso_id) REFERENCES qso_logs(id) ON DELETE SET NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS export_history (
  id TEXT PRIMARY KEY,
  format TEXT NOT NULL,
  file_path TEXT NOT NULL,
  qso_count INTEGER NOT NULL,
  filter_summary TEXT NOT NULL,
  created_at TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS ai_model_options (
  id TEXT PRIMARY KEY,
  provider_id TEXT NOT NULL,
  name TEXT NOT NULL,
  capabilities TEXT NOT NULL,
  enabled INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY(provider_id) REFERENCES provider_profiles(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS token_usage (
  id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  provider TEXT NOT NULL,
  model TEXT NOT NULL,
  task_type TEXT NOT NULL,
  prompt_tokens INTEGER,
  completion_tokens INTEGER,
  total_tokens INTEGER
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_token_usage_created ON token_usage(created_at)',
    );

    await _createLogbookUploadTable(db);
  }

  static Future<void> _createTranscriptSegmentTable(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS transcript_segments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  qso_id TEXT NOT NULL,
  speaker TEXT NOT NULL,
  text TEXT NOT NULL,
  is_final INTEGER NOT NULL,
  start_offset_ms INTEGER,
  end_offset_ms INTEGER,
  created_at TEXT NOT NULL,
  FOREIGN KEY(qso_id) REFERENCES qso_logs(id) ON DELETE CASCADE
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transcript_segments_qso ON transcript_segments(qso_id)',
    );
  }

  static Future<void> _migrateToV2(Database db) async {
    await db.transaction((txn) async {
      await _migrateQsoLogsDateTimeNullable(txn);
      await _createCoreTables(txn);
    });
  }

  static Future<void> _migrateToV3(Database db) async {
    await db.transaction((txn) async {
      final columns = await txn.rawQuery(
        'PRAGMA table_info(provider_profiles)',
      );
      final hasUserConfigured = columns.any(
        (row) => row['name'] == 'user_configured',
      );
      if (!hasUserConfigured) {
        await txn.execute(
          'ALTER TABLE provider_profiles ADD COLUMN user_configured INTEGER NOT NULL DEFAULT 0',
        );
      }
      await txn.update(
        'provider_profiles',
        {'user_configured': 1},
        where:
            "id NOT IN (?, ?, ?, ?, ?, ?, ?) OR (api_key IS NOT NULL AND api_key != '')",
        whereArgs: [
          'openai',
          'local-openai-compatible',
          'openai-compatible',
          'deepseek',
          'qwen',
          'zhipu',
          'gemini',
        ],
      );
    });
  }

  static Future<void> _migrateToV4(Database db) async {
    await db.transaction((txn) async {
      await txn.delete(
        'provider_profiles',
        where:
            "user_configured = 0 AND id IN ('openai', 'local-openai-compatible', 'openai-compatible', 'deepseek', 'qwen', 'zhipu', 'gemini')",
      );
      await txn.delete(
        'ai_model_options',
        where:
            "id IN ('openai:gpt-realtime', 'openai:whisper-1', 'openai:gpt-4.1-mini', 'local-openai-compatible:whisper-large-v3', 'local-openai-compatible:local-chat', 'deepseek:deepseek-chat', 'qwen:qwen-plus', 'zhipu:glm-4-plus', 'gemini:gemini-pro', 'gemini:gemini-speech')",
      );
      await txn.delete(
        'model_assignments',
        where:
            'provider_id NOT IN (SELECT id FROM provider_profiles) OR model_id NOT IN (SELECT id FROM ai_model_options)',
      );
      await txn.delete(
        'ai_model_options',
        where: 'provider_id NOT IN (SELECT id FROM provider_profiles)',
      );
    });
  }

  // v5：固定供应商重构的一次性重置。
  // 清空旧的自定义供应商/模型/分配配置；此后新增供应商不再需要任何 schema 变更，
  // 供应商身份完全由 provider_catalog 中的稳定 key 表达。
  static Future<void> _migrateToV5(Database db) async {
    await db.transaction((txn) async {
      await txn.delete('model_assignments');
      await txn.delete('ai_model_options');
      await txn.delete('provider_profiles');
    });
  }

  // v6：qso_logs 增加 power（发射功率）列。
  static Future<void> _migrateToV6(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
    final hasPower = columns.any((row) => row['name'] == 'power');
    if (!hasPower) {
      await db.execute('ALTER TABLE qso_logs ADD COLUMN power TEXT');
    }
  }

  // v7：新增 token_usage 表记录 AI 请求消耗。
  static Future<void> _migrateToV7(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS token_usage (
  id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  provider TEXT NOT NULL,
  model TEXT NOT NULL,
  task_type TEXT NOT NULL,
  prompt_tokens INTEGER,
  completion_tokens INTEGER,
  total_tokens INTEGER
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_token_usage_created ON token_usage(created_at)',
    );
  }

  // v8：记录原始音频曾存在但已按保留策略删除，用于复核页明确展示。
  static Future<void> _migrateToV8(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
    final hasOriginalAudioDeleted = columns.any(
      (row) => row['name'] == 'original_audio_deleted',
    );
    if (!hasOriginalAudioDeleted) {
      await db.execute(
        'ALTER TABLE qso_logs ADD COLUMN original_audio_deleted INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  // v9：记录外部日志网站单条上传结果；不改变本地 QSO 主状态。
  static Future<void> _migrateToV9(Database db) async {
    await _createLogbookUploadTable(db);
  }

  // v10：以单列 JSON 保存全部 QSO 字段的置信度、复核、编辑和来源元数据。
  static Future<void> _migrateToV10(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
    final hasFieldMetadata = columns.any(
      (row) => row['name'] == 'field_metadata',
    );
    if (!hasFieldMetadata) {
      await db.execute('ALTER TABLE qso_logs ADD COLUMN field_metadata TEXT');
    }
  }

  // v11：持久化转写分段的近似音频起止偏移，并将旧原文补为单个待确认分段。
  static Future<void> _migrateToV11(Database db) async {
    await db.transaction((txn) async {
      await _createTranscriptSegmentTable(txn);
      final segmentColumns = await txn.rawQuery(
        'PRAGMA table_info(transcript_segments)',
      );
      if (!segmentColumns.any((row) => row['name'] == 'start_offset_ms')) {
        await txn.execute(
          'ALTER TABLE transcript_segments ADD COLUMN start_offset_ms INTEGER',
        );
      }
      if (!segmentColumns.any((row) => row['name'] == 'end_offset_ms')) {
        await txn.execute(
          'ALTER TABLE transcript_segments ADD COLUMN end_offset_ms INTEGER',
        );
      }

      final qsoColumns = await txn.rawQuery('PRAGMA table_info(qso_logs)');
      final hasRawTranscript = qsoColumns.any(
        (row) => row['name'] == 'raw_transcript',
      );
      if (!hasRawTranscript) {
        return;
      }
      final createdAtExpression =
          qsoColumns.any((row) => row['name'] == 'updated_at')
          ? 'q.updated_at'
          : "strftime('%Y-%m-%dT%H:%M:%fZ', 'now')";
      await txn.execute('''
INSERT INTO transcript_segments (
  qso_id,
  speaker,
  text,
  is_final,
  start_offset_ms,
  end_offset_ms,
  created_at
)
SELECT
  q.id,
  'unknown',
  q.raw_transcript,
  1,
  NULL,
  NULL,
  $createdAtExpression
FROM qso_logs q
WHERE q.raw_transcript IS NOT NULL
  AND q.raw_transcript != ''
  AND NOT EXISTS (
    SELECT 1
    FROM transcript_segments segment
    WHERE segment.qso_id = q.id
  )
''');
    });
  }

  static Future<void> _createLogbookUploadTable(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS logbook_uploads (
  id TEXT PRIMARY KEY,
  qso_id TEXT NOT NULL,
  logbook TEXT NOT NULL,
  status TEXT NOT NULL,
  remote_id TEXT,
  error_message TEXT,
  uploaded_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE(qso_id, logbook),
  FOREIGN KEY(qso_id) REFERENCES qso_logs(id) ON DELETE CASCADE
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_logbook_uploads_qso ON logbook_uploads(qso_id)',
    );
  }

  static Future<void> _migrateQsoLogsDateTimeNullable(
    DatabaseExecutor db,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info(qso_logs)');
    Map<String, Object?>? dateTimeColumn;
    for (final row in columns) {
      if (row['name'] == 'qso_datetime') {
        dateTimeColumn = row;
        break;
      }
    }
    if (dateTimeColumn == null || dateTimeColumn['notnull'] != 1) {
      return;
    }

    await db.execute('ALTER TABLE qso_logs RENAME TO qso_logs_v1');
    await db.execute('''
CREATE TABLE qso_logs (
  id TEXT PRIMARY KEY,
  status TEXT NOT NULL,
  callsign TEXT NOT NULL,
  callsign_confidence REAL NOT NULL,
  callsign_user_edited INTEGER NOT NULL,
  callsign_source_text TEXT,
  qso_datetime TEXT,
  band TEXT NOT NULL,
  frequency TEXT NOT NULL,
  mode TEXT NOT NULL,
  sent_rst TEXT NOT NULL,
  received_rst TEXT NOT NULL,
  name TEXT,
  qth TEXT,
  qth_confidence REAL,
  notes TEXT,
  rig TEXT,
  antenna TEXT,
  power TEXT,
  audio_path TEXT,
  original_audio_deleted INTEGER NOT NULL DEFAULT 0,
  raw_transcript TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
INSERT INTO qso_logs (
  id,
  status,
  callsign,
  callsign_confidence,
  callsign_user_edited,
  callsign_source_text,
  qso_datetime,
  band,
  frequency,
  mode,
  sent_rst,
  received_rst,
  name,
  qth,
  qth_confidence,
  notes,
  rig,
  antenna,
  audio_path,
  original_audio_deleted,
  raw_transcript,
  created_at,
  updated_at
)
SELECT
  id,
  status,
  callsign,
  callsign_confidence,
  callsign_user_edited,
  callsign_source_text,
  qso_datetime,
  band,
  frequency,
  mode,
  sent_rst,
  received_rst,
  name,
  qth,
  qth_confidence,
  notes,
  rig,
  antenna,
  audio_path,
  0,
  raw_transcript,
  created_at,
  updated_at
FROM qso_logs_v1
''');
    await _rebuildTranscriptSegments(db);
    await _rebuildImportJobs(db);
    await db.execute('DROP TABLE qso_logs_v1');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_status ON qso_logs(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_datetime ON qso_logs(qso_datetime)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_band ON qso_logs(band)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qso_logs_mode ON qso_logs(mode)',
    );
  }

  static Future<void> _rebuildTranscriptSegments(DatabaseExecutor db) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'transcript_segments'",
    );
    if (tables.isEmpty) {
      return;
    }
    await db.execute(
      'ALTER TABLE transcript_segments RENAME TO transcript_segments_v1',
    );
    await db.execute('''
CREATE TABLE transcript_segments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  qso_id TEXT NOT NULL,
  speaker TEXT NOT NULL,
  text TEXT NOT NULL,
  is_final INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY(qso_id) REFERENCES qso_logs(id) ON DELETE CASCADE
)
''');
    await db.execute('''
INSERT INTO transcript_segments (
  id,
  qso_id,
  speaker,
  text,
  is_final,
  created_at
)
SELECT
  id,
  qso_id,
  speaker,
  text,
  is_final,
  created_at
FROM transcript_segments_v1
''');
    await db.execute('DROP TABLE transcript_segments_v1');
  }

  static Future<void> _rebuildImportJobs(DatabaseExecutor db) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'import_jobs'",
    );
    if (tables.isEmpty) {
      return;
    }

    final columns = await db.rawQuery('PRAGMA table_info(import_jobs)');
    final hasGeneratedQsoId = columns.any(
      (row) => row['name'] == 'generated_qso_id',
    );
    final hasErrorMessage = columns.any(
      (row) => row['name'] == 'error_message',
    );

    await db.execute('ALTER TABLE import_jobs RENAME TO import_jobs_v1');
    await db.execute('''
CREATE TABLE import_jobs (
  id TEXT PRIMARY KEY,
  source_type TEXT NOT NULL,
  source_path TEXT,
  raw_text TEXT,
  status TEXT NOT NULL,
  generated_qso_id TEXT,
  error_message TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY(generated_qso_id) REFERENCES qso_logs(id) ON DELETE SET NULL
)
''');
    await db.execute('''
INSERT INTO import_jobs (
  id,
  source_type,
  source_path,
  raw_text,
  status,
  generated_qso_id,
  error_message,
  created_at,
  updated_at
)
SELECT
  id,
  source_type,
  source_path,
  raw_text,
  status,
  ${hasGeneratedQsoId ? 'generated_qso_id' : 'NULL'},
  ${hasErrorMessage ? 'error_message' : 'NULL'},
  created_at,
  updated_at
FROM import_jobs_v1
''');
    await db.execute('DROP TABLE import_jobs_v1');
  }

  static Future<void> _seedSettings(DatabaseExecutor db) async {
    final defaults = <String, String>{
      'localeMode': 'system',
      'transcriptionMode': 'recordOnly',
      'failureHandling': 'alert',
      'audioRetentionPolicy': 'keep',
      'checkUpdatesOnStartup': 'true',
      'setupCompleted': 'false',
    };

    for (final entry in defaults.entries) {
      await db.insert('app_settings', {
        'key': entry.key,
        'value': entry.value,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }
}
