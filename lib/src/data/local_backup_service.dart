import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/app_models.dart';
import '../domain/qso_contest.dart';
import '../domain/qrz_upload.dart';
import '../domain/qso_qsl.dart';
import '../services/qso_artifact_service.dart';
import 'app_database.dart';
import 'qso_repository.dart';

typedef _Row = Map<String, Object?>;

_Row _sanitizeUpload(_Row row) {
  final reason = row['error_message'];
  if (row['logbook'] == ExternalLogbook.qrz.name &&
      row['status'] == LogbookUploadStatus.failed.name &&
      reason is String &&
      isQrzDuplicateRejection(reason)) {
    row['status'] = LogbookUploadStatus.pending.name;
  }
  return row..['error_message'] = null;
}

class BackupPreview {
  const BackupPreview._(
    this._file,
    this._rows,
    this._audio,
    this._manifestHash,
    this.existingLogs,
    this.missingAudio,
    this.createdAt,
  );

  final File _file;
  final Map<String, List<_Row>> _rows;
  final Map<String, _Audio> _audio;
  final Digest _manifestHash;
  final int existingLogs;
  final int missingAudio;
  final DateTime createdAt;

  int get logs => _rows['qso_logs']!.length;
  int get audioFiles => _audio.length;
  int get transcripts => _rows['transcript_segments']!.length;
}

class LocalBackupService {
  LocalBackupService(this._database, this._applicationDirectory);

  static const maxBytes = 1024 * 1024 * 1024;
  static const _manifestMaxBytes = 16 * 1024 * 1024;
  static const _magic = 'QSOBACK1';
  static const _tables = [
    'station_sessions',
    'contest_serials',
    'qso_logs',
    'transcript_segments',
    'import_jobs',
    'logbook_uploads',
    'app_settings',
    'qsl_tracking',
  ];
  static const _settingsDefaults = {
    'localeMode': 'system',
    'transcriptionMode': 'afterQso',
    'failureHandling': 'alert',
    'audioRetentionPolicy': 'keep',
    'checkUpdatesOnStartup': 'true',
    'callsign': '',
    'qth': '',
    'stationEquipment': '[]',
    'stationProfiles': '[]',
    'stationKeepAwake': 'false',
  };

  final AppDatabase _database;
  final AppDirectoryProvider _applicationDirectory;
  bool _restoring = false;

  Future<void> write(File output) async {
    final db = await _database.instance;
    final root = await (await _applicationDirectory()).resolveSymbolicLinks();
    final audioRoots = [
      p.join(root, 'audio'),
      p.join(root, 'imports', 'audio'),
      p.join(root, 'restored-audio'),
    ];
    final rows = await db.transaction(
      (txn) async => {
        for (final table in _tables)
          table: [
            for (final row in await txn.query(
              table,
              where: table == 'qso_logs'
                  ? "recording_status IS NULL OR recording_status != 'capturing'"
                  : null,
              orderBy: table == 'transcript_segments' ? 'id' : null,
            ))
              if (table != 'app_settings' ||
                  _settingsDefaults.containsKey(row['key']))
                Map<String, Object?>.of(row),
          ],
      },
    );
    final qsoIds = rows['qso_logs']!.map((row) => row['id']).toSet();
    for (final row in rows['station_sessions']!) {
      row['ended_at'] ??= DateTime.now().toUtc().toIso8601String();
      row['allow_cloud'] = 0;
    }
    rows['transcript_segments']!.removeWhere(
      (row) => !qsoIds.contains(row['qso_id']),
    );
    rows['logbook_uploads']!.removeWhere(
      (row) => !qsoIds.contains(row['qso_id']),
    );
    rows['qsl_tracking']!.removeWhere((row) => !qsoIds.contains(row['qso_id']));
    for (final row in rows['logbook_uploads']!) {
      _sanitizeUpload(row);
    }
    for (final row in rows['import_jobs']!) {
      row['error_message'] = null;
    }

    final audio = <String, ({File file, int size, Digest digest})>{};
    final names = <String, String>{};
    var audioBytes = 0;
    var missing = 0;
    Future<void> collect(_Row row, String column) async {
      final path = row[column] as String?;
      if (path == null) return;
      final file = File(path);
      if (!await file.exists()) {
        missing++;
        row[column] = null;
        return;
      }
      final resolved = await file.resolveSymbolicLinks();
      if (!audioRoots.any((directory) => p.isWithin(directory, resolved))) {
        missing++;
        row[column] = null;
        return;
      }
      final prior = names[resolved];
      if (prior != null) {
        row[column] = prior;
        return;
      }
      final size = await file.length();
      if (size == 0) {
        missing++;
        row[column] = null;
        return;
      }
      audioBytes += size;
      if (audioBytes > maxBytes) throw const FormatException('backup_size');
      final suffix = p.extension(resolved).toLowerCase();
      final extension = RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(suffix)
          ? suffix
          : '.audio';
      final name = '${audio.length}$extension';
      names[resolved] = name;
      audio[name] = (
        file: File(resolved),
        size: size,
        digest: await sha256.bind(file.openRead()).single,
      );
      row[column] = name;
    }

    for (final row in rows['qso_logs']!) {
      await collect(row, 'audio_path');
      if (row['audio_path'] == null) {
        row['recording_status'] = null;
      } else if (row['recording_status'] == RecordingStatus.queued.name ||
          row['recording_status'] == RecordingStatus.processingCloud.name ||
          row['recording_status'] == RecordingStatus.finishingRealtime.name) {
        row['recording_status'] = RecordingStatus.pending.name;
      }
    }
    for (final row in rows['import_jobs']!) {
      await collect(row, 'source_path');
    }
    final manifest = utf8.encode(
      jsonEncode({
        'version': 5,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'missingAudio': missing,
        'rows': rows,
        'audio': [
          for (final entry in audio.entries)
            {
              'name': entry.key,
              'size': entry.value.size,
              'sha256': entry.value.digest.toString(),
            },
        ],
      }),
    );
    if (manifest.length > _manifestMaxBytes ||
        44 + manifest.length + audioBytes > maxBytes) {
      throw const FormatException('backup_size');
    }
    final length = ByteData(4)..setUint32(0, manifest.length);
    final target = await output.open(mode: FileMode.write);
    try {
      await target.writeFrom(ascii.encode(_magic));
      await target.writeFrom(length.buffer.asUint8List());
      await target.writeFrom(sha256.convert(manifest).bytes);
      await target.writeFrom(manifest);
      for (final source in audio.values) {
        await for (final chunk in source.file.openRead(0, source.size)) {
          await target.writeFrom(chunk);
        }
      }
      await target.flush();
    } finally {
      await target.close();
    }
    // Verify the actual bytes copied, including a recording removed or modified during export.
    await inspect(output);
  }

  Future<BackupPreview> inspect(File file) async {
    final size = await file.length();
    if (size < 44 || size > maxBytes) {
      throw const FormatException('backup_size');
    }
    final source = await file.open();
    late final Map<String, Object?> manifest;
    late final Digest digest;
    late int offset;
    try {
      if (ascii.decode(await source.read(8)) != _magic) {
        throw const FormatException('backup_version');
      }
      final length = ByteData.sublistView(await source.read(4)).getUint32(0);
      offset = 44 + length;
      if (length > _manifestMaxBytes || offset > size) {
        throw const FormatException('backup_size');
      }
      final expected = Digest(await source.read(32));
      final bytes = await source.read(length);
      digest = sha256.convert(bytes);
      if (bytes.length != length || digest != expected) {
        throw const FormatException('backup_checksum');
      }
      manifest = Map<String, Object?>.from(
        jsonDecode(utf8.decode(bytes)) as Map,
      );
    } finally {
      await source.close();
    }
    final version = manifest['version'];
    if (version is! int || version < 1 || version > 5) {
      throw const FormatException('backup_version');
    }
    final time = DateTime.parse(manifest['createdAt'] as String);
    final missing = manifest['missingAudio'] as int;
    if (missing < 0) throw const FormatException('backup_manifest');
    final audio = <String, _Audio>{};
    for (final entry in manifest['audio'] as List) {
      final name = entry['name'] as String;
      final length = entry['size'] as int;
      final checksum = entry['sha256'] as String;
      if (!RegExp(r'^\d{1,8}\.[a-z0-9]{1,10}$').hasMatch(name) ||
          audio.containsKey(name) ||
          length <= 0 ||
          length > size - offset ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(checksum)) {
        throw const FormatException('backup_audio');
      }
      audio[name] = _Audio(offset, length, checksum);
      offset += length;
    }
    if (offset != size) throw const FormatException('backup_size');

    final db = await _database.instance;
    final rawRows = manifest['rows'] as Map;
    final tables = _tables
        .where(
          (table) =>
              (version != 1 || table != 'station_sessions') &&
              (version >= 3 || table != 'qsl_tracking') &&
              (version >= 4 || table != 'contest_serials'),
        )
        .toSet();
    if (rawRows.length != tables.length || !tables.every(rawRows.containsKey)) {
      throw const FormatException('backup_tables');
    }
    final rows = <String, List<_Row>>{};
    for (final table in _tables) {
      final schema = await db.rawQuery('PRAGMA table_info($table)');
      if (!tables.contains(table)) {
        rows[table] = [];
        continue;
      }
      rows[table] = [
        for (final value in rawRows[table] as List)
          _validateRow(
            version == 1 && table == 'qso_logs'
                ? {
                    'station_session_id': null,
                    'station_location': null,
                    'recorded_at': null,
                    ...value as Map,
                  }
                : version < 5 && table == 'transcript_segments'
                ? {
                    'event_id': null,
                    'recording_audio_offset_ms': null,
                    ...value as Map,
                  }
                : value,
            schema,
          ),
      ];
    }
    _validateContent(rows, audio);
    for (final entry in audio.values) {
      if ((await sha256.bind(entry.read(file)).single).toString() !=
          entry.checksum) {
        throw const FormatException('backup_checksum');
      }
    }
    final previous = (await db.query(
      'qso_logs',
      columns: ['id'],
    )).map((row) => row['id']).toSet();
    return BackupPreview._(
      file,
      rows,
      audio,
      digest,
      rows['qso_logs']!.where((row) => previous.contains(row['id'])).length,
      missing,
      time,
    );
  }

  _Row _validateRow(Object? value, List<_Row> schema) {
    final row = _Row.from(value as Map);
    if (row.length != schema.length) {
      throw const FormatException('backup_columns');
    }
    for (final column in schema) {
      final name = column['name'] as String;
      final value = row[name];
      final type = column['type'];
      if (!row.containsKey(name) ||
          (value == null && (column['notnull'] == 1 || column['pk'] == 1)) ||
          (value != null &&
              !(type == 'TEXT' && value is String ||
                  type == 'INTEGER' && value is int ||
                  type == 'REAL' && value is num))) {
        throw const FormatException('backup_columns');
      }
      if (value is String && (name == 'qso_datetime' || name.endsWith('_at'))) {
        DateTime.parse(value);
      }
    }
    return row;
  }

  void _validateContent(
    Map<String, List<_Row>> rows,
    Map<String, _Audio> audio,
  ) {
    for (final table in _tables) {
      // Contest serials are validated by their composite key below.
      if (table == 'contest_serials') continue;
      final key = switch (table) {
        'app_settings' => 'key',
        'qsl_tracking' => 'qso_id',
        _ => 'id',
      };
      final ids = rows[table]!.map((row) => row[key]).toSet();
      if (ids.length != rows[table]!.length || ids.contains('')) {
        throw const FormatException('backup_id');
      }
    }
    final logIds = rows['qso_logs']!.map((row) => row['id']).toSet();
    for (final row in rows['qsl_tracking']!) {
      if (!logIds.contains(row['qso_id']) ||
          !QslOutgoing.values.asNameMap().containsKey(row['outgoing']) ||
          !QslIncoming.values.asNameMap().containsKey(row['incoming'])) {
        throw const FormatException('backup_qsl');
      }
    }
    final sessionIds = rows['station_sessions']!
        .map((row) => row['id'])
        .toSet();
    final contestIds = <Object?>{};
    for (final row in rows['station_sessions']!) {
      if (row['ended_at'] == null || row['allow_cloud'] != 0) {
        throw const FormatException('backup_station_session');
      }
      final parameters = StationParameters.fromJson(
        jsonDecode(row['parameters'] as String),
      );
      if (parameters.contest != null) contestIds.add(row['id']);
    }
    final serialOwners = <(Object?, Object?), Object?>{};
    for (final row in rows['contest_serials']!) {
      final session = row['station_session_id'];
      final serial = row['serial'];
      final owner = row['owner_id'];
      if (!contestIds.contains(session) ||
          serial is! int ||
          serial < 1 ||
          serial > maxContestSerial ||
          owner is! String ||
          owner.isEmpty ||
          serialOwners.containsKey((session, serial))) {
        throw const FormatException('backup_contest_serial');
      }
      serialOwners[(session, serial)] = owner;
    }
    final recordingReferences = <String>[];
    final sharedRecordings = <String>{};
    for (final row in rows['qso_logs']!) {
      final qso = decodeQsoRow(row);
      final session = qso.stationSessionId;
      final serial = qso.contestExchange?.sent;
      if ((qso.contestExchange != null) != contestIds.contains(session) ||
          (serial != null && serialOwners[(session, serial)] != qso.id)) {
        throw const FormatException('backup_contest_serial');
      }
      if ((qso.stationSessionId != null &&
              (!sessionIds.contains(qso.stationSessionId) ||
                  qso.recordedAt == null)) ||
          !LogStatus.values.asNameMap().containsKey(row['status']) ||
          (row['recording_status'] != null &&
              (qso.recordingStatus == null ||
                  qso.recordingStatus == RecordingStatus.capturing ||
                  qso.recordingStatus == RecordingStatus.finishingRealtime ||
                  qso.recordingStatus == RecordingStatus.queued ||
                  qso.recordingStatus == RecordingStatus.processingCloud ||
                  qso.audioPath == null)) ||
          (qso.audioPath != null && !audio.containsKey(qso.audioPath))) {
        throw const FormatException('backup_qso');
      }
      if (qso.audioPath case final path?) {
        if (qso.recordingRange == null || sharedRecordings.add(path)) {
          recordingReferences.add(path);
        }
      }
    }
    for (final row in rows['transcript_segments']!) {
      final start = row['start_offset_ms'] as int?;
      final end = row['end_offset_ms'] as int?;
      final audioOffset = row['recording_audio_offset_ms'] as int?;
      if (!logIds.contains(row['qso_id']) ||
          !TranscriptSpeaker.values.asNameMap().containsKey(row['speaker']) ||
          ![0, 1].contains(row['is_final']) ||
          (audioOffset != null && audioOffset < 0) ||
          (start == null) != (end == null) ||
          (start != null && (start < 0 || end! < start))) {
        throw const FormatException('backup_transcript');
      }
    }
    for (final row in rows['import_jobs']!) {
      if (!ImportSourceType.values.asNameMap().containsKey(
            row['source_type'],
          ) ||
          !ImportJobStatus.values.asNameMap().containsKey(row['status']) ||
          (row['generated_qso_id'] != null &&
              !logIds.contains(row['generated_qso_id'])) ||
          (row['source_path'] != null &&
              !audio.containsKey(row['source_path']))) {
        throw const FormatException('backup_import');
      }
    }
    final audioReferences = [
      ...recordingReferences,
      for (final row in rows['import_jobs']!)
        if (row['source_path'] != null) row['source_path'],
    ];
    if (audioReferences.toSet().length != audio.length ||
        audioReferences.fold(0, (bytes, name) => bytes + audio[name]!.length) >
            maxBytes) {
      throw const FormatException('backup_audio_size');
    }
    final uploads = <(Object?, Object?)>{};
    for (final row in rows['logbook_uploads']!) {
      if (!logIds.contains(row['qso_id']) ||
          !ExternalLogbook.values.asNameMap().containsKey(row['logbook']) ||
          !LogbookUploadStatus.values.asNameMap().containsKey(row['status']) ||
          !uploads.add((row['qso_id'], row['logbook']))) {
        throw const FormatException('backup_upload');
      }
    }
    for (final row in rows['app_settings']!) {
      final value = row['value'] as String;
      final valid = switch (row['key']) {
        'localeMode' => AppLocaleMode.values.asNameMap().containsKey(value),
        'transcriptionMode' => TranscriptionMode.values.asNameMap().containsKey(
          value,
        ),
        'failureHandling' => FailureHandling.values.asNameMap().containsKey(
          value,
        ),
        'audioRetentionPolicy' =>
          AudioRetentionPolicy.values.asNameMap().containsKey(value),
        'checkUpdatesOnStartup' ||
        'stationKeepAwake' => value == 'true' || value == 'false',
        'stationProfiles' =>
          (jsonDecode(value) as List)
              .map(StationParameters.fromJson)
              .every((profile) => profile.name.isNotEmpty),
        'callsign' || 'qth' => true,
        'stationEquipment' => (jsonDecode(value) as List).every(
          (item) =>
              item is Map &&
              item['name'] is String &&
              item['antenna'] is String &&
              item['powerOptions'] is List &&
              (item['powerOptions'] as List).every((power) => power is String),
        ),
        _ => false,
      };
      if (!valid) throw const FormatException('backup_settings');
    }
  }

  Future<({int added, int skipped})> restore(
    BackupPreview preview, {
    required bool restoreSettings,
  }) async {
    if (_restoring) throw StateError('backup_restore_running');
    _restoring = true;
    Directory? batch;
    try {
      final fresh = await inspect(preview._file);
      if (fresh._manifestHash != preview._manifestHash) {
        throw const FormatException('backup_changed');
      }
      final root = await Directory(
        p.join((await _applicationDirectory()).path, 'restored-audio'),
      ).create(recursive: true);
      final db = await _database.instance;
      await _removeAbandonedBatches(db, root);
      final directory = batch = await root.createTemp('batch-');
      final copied = <String>{};
      final result = await db.transaction((txn) async {
        final sharedRecordings = <Object, String>{};
        Future<String?> install(Object? name, {bool shared = false}) async {
          if (name == null) return null;
          final existing = shared ? sharedRecordings[name] : null;
          if (existing != null) return existing;
          final audio = fresh._audio[name]!;
          final file = File(
            p.join(
              directory.path,
              '${copied.length}${p.extension(name as String)}',
            ),
          );
          final output = await file.open(mode: FileMode.write);
          try {
            await for (final chunk in audio.read(fresh._file)) {
              await output.writeFrom(chunk);
            }
            await output.flush();
          } finally {
            await output.close();
          }
          if (await file.length() != audio.length ||
              (await sha256.bind(file.openRead()).single).toString() !=
                  audio.checksum) {
            throw const FormatException('backup_changed');
          }
          copied.add(file.path);
          if (shared) sharedRecordings[name] = file.path;
          return file.path;
        }

        Future<Set<Object?>> existing(String table) async => (await txn.query(
          table,
          columns: ['id'],
        )).map((row) => row['id']).toSet();
        final existingLogs = await existing('qso_logs');
        final sessions = await existing('station_sessions');
        for (final row in fresh._rows['station_sessions']!) {
          if (!sessions.contains(row['id'])) {
            await txn.insert('station_sessions', row);
          }
        }
        for (final row in fresh._rows['contest_serials']!) {
          final current = await txn.query(
            'contest_serials',
            columns: ['owner_id'],
            where: 'station_session_id = ? AND serial = ?',
            whereArgs: [row['station_session_id'], row['serial']],
          );
          if (current.isEmpty) {
            await txn.insert('contest_serials', row);
          } else if (current.single['owner_id'] != row['owner_id']) {
            throw const FormatException('backup_contest_serial');
          }
        }
        final added = <Object?>{};
        for (final row in fresh._rows['qso_logs']!) {
          if (existingLogs.contains(row['id'])) continue;
          await txn.insert('qso_logs', {
            ...row,
            'audio_path': await install(
              row['audio_path'],
              shared: decodeQsoRow(row).recordingRange != null,
            ),
          });
          added.add(row['id']);
        }
        for (final row in fresh._rows['transcript_segments']!) {
          if (added.contains(row['qso_id'])) {
            await txn.insert('transcript_segments', {...row}..remove('id'));
          }
        }
        final imports = await existing('import_jobs');
        for (final row in fresh._rows['import_jobs']!) {
          if (imports.contains(row['id']) ||
              existingLogs.contains(row['generated_qso_id'])) {
            continue;
          }
          final status = ImportJobStatus.values.byName(row['status'] as String);
          await txn.insert('import_jobs', {
            ...row,
            'source_path': await install(row['source_path']),
            'status': switch (status) {
              ImportJobStatus.pending ||
              ImportJobStatus.processing ||
              ImportJobStatus.reviewing => ImportJobStatus.cancelled.name,
              _ => status.name,
            },
          });
        }
        final uploads = await existing('logbook_uploads');
        for (final row in fresh._rows['logbook_uploads']!) {
          if (added.contains(row['qso_id']) && !uploads.contains(row['id'])) {
            await txn.insert('logbook_uploads', _sanitizeUpload({...row}));
          }
        }
        for (final row in fresh._rows['qsl_tracking']!) {
          if (added.contains(row['qso_id'])) {
            await txn.insert('qsl_tracking', row);
          }
        }
        if (restoreSettings) {
          for (final row in fresh._rows['app_settings']!) {
            await txn.insert(
              'app_settings',
              row,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            await txn.update(
              'app_settings',
              {'value': row['value']},
              where: 'key = ? AND value = ?',
              whereArgs: [row['key'], _settingsDefaults[row['key']]],
            );
          }
        }
        return (added: added.length, skipped: fresh.logs - added.length);
      });
      batch = null;
      if (copied.isEmpty) await _deleteBatch(directory);
      return result;
    } finally {
      _restoring = false;
      if (batch != null) await _deleteBatch(batch);
    }
  }

  Future<void> _removeAbandonedBatches(Database db, Directory root) async {
    final referenced = <String>{
      for (final row in await db.query('qso_logs', columns: ['audio_path']))
        if (row['audio_path'] case final String path) p.dirname(path),
      for (final row in await db.query('import_jobs', columns: ['source_path']))
        if (row['source_path'] case final String path) p.dirname(path),
    };
    await for (final entry in root.list(followLinks: false)) {
      if (entry is Directory &&
          p.basename(entry.path).startsWith('batch-') &&
          !referenced.contains(entry.path)) {
        await _deleteBatch(entry);
      }
    }
  }

  Future<void> _deleteBatch(Directory directory) async {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // A later restore can retry cleanup without risking any committed audio.
    }
  }
}

class _Audio {
  const _Audio(this.offset, this.length, this.checksum);
  final int offset;
  final int length;
  final String checksum;

  Stream<List<int>> read(File file) => file.openRead(offset, offset + length);
}
