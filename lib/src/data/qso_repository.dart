import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/app_models.dart';
import '../domain/cabrillo.dart';
import '../domain/qso_contest.dart';
import '../domain/qso_satellite.dart';
import '../domain/qso_geography.dart';
import '../services/qso_segment_review.dart';
import '../services/wav_audio.dart';
import 'adif_codec.dart';
import 'adif_import.dart';
import 'app_database.dart';
import 'model_codec.dart';

class QsoQuery {
  const QsoQuery({
    this.status,
    this.from,
    this.to,
    this.band,
    this.mode,
    this.search,
    this.stationSessionId,
    this.includeExported = false,
  });

  final LogStatus? status;
  final DateTime? from;
  final DateTime? to;
  final String? band;
  final String? mode;
  final String? search;
  final String? stationSessionId;
  final bool includeExported;
}

class QsoRepository {
  QsoRepository(this._database);

  final AppDatabase _database;
  static const _confirmedHistory = "status IN ('confirmed', 'exported')";

  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async {
    final db = await _database.instance;
    final where = <String>[
      "(recording_status IS NULL OR recording_status != 'capturing')",
    ];
    final args = <Object?>[];

    if (query.status == LogStatus.confirmed && query.includeExported) {
      where.add("status IN ('confirmed', 'exported')");
    } else if (query.status != null) {
      where.add('status = ?');
      args.add(encodeLogStatus(query.status!));
    }
    if (query.stationSessionId case final id?) {
      where.add('station_session_id = ?');
      args.add(id);
    }
    if (query.from != null) {
      where.add('qso_datetime >= ?');
      args.add(query.from!.toUtc().toIso8601String());
    }
    if (query.to != null) {
      where.add('qso_datetime <= ?');
      args.add(query.to!.toUtc().toIso8601String());
    }
    if (query.band != null && query.band!.trim().isNotEmpty) {
      where.add('band = ? COLLATE NOCASE');
      args.add(query.band!.trim());
    }
    if (query.mode != null && query.mode!.trim().isNotEmpty) {
      where.add('mode = ? COLLATE NOCASE');
      args.add(query.mode!.trim());
    }
    if (query.search != null && query.search!.trim().isNotEmpty) {
      where.add('(callsign LIKE ? OR notes LIKE ? OR qth LIKE ?)');
      final pattern = '%${query.search!.trim()}%';
      args.addAll([pattern, pattern, pattern]);
    }

    final rows = await db.query(
      'qso_logs',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'qso_datetime DESC',
    );

    final segmentsByQso = await _loadTranscriptSegments(db, rows);
    return [
      for (final row in rows)
        decodeQsoRow(
          row,
          transcriptSegments: segmentsByQso[row['id'] as String] ?? const [],
        ),
    ];
  }

  Future<QsoDraft?> findQso(String id) async {
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final segmentsByQso = await _loadTranscriptSegments(db, rows);
    return decodeQsoRow(
      rows.single,
      transcriptSegments:
          segmentsByQso[rows.single['id'] as String] ?? const [],
    );
  }

  Future<String> saveQso(QsoDraft qso) => _saveQso(qso);

  Future<int> nextContestSerial(String sessionId) async =>
      _nextContestSerial(await _database.instance, sessionId);

  Future<int> _nextContestSerial(DatabaseExecutor db, String sessionId) async {
    final rows = await db.rawQuery(
      'SELECT MAX(serial) FROM contest_serials WHERE station_session_id = ?',
      [sessionId],
    );
    final next = (Sqflite.firstIntValue(rows) ?? 0) + 1;
    if (!isContestSerial(next)) throw StateError('contest_serial_limit');
    return next;
  }

  Future<AdifImportPreview> previewAdif(List<AdifRecord> records) async {
    return _previewAdif(await _database.instance, records);
  }

  Future<int> importAdif(
    AdifImportPreview preview,
    Set<int> rowsToImport,
  ) async {
    final db = await _database.instance;
    return db.transaction((txn) async {
      final fresh = await _previewAdif(txn, [
        for (final row in preview.rows) row.record,
      ]);
      final selected = <QsoDraft>[];
      for (var i = 0; i < preview.rows.length; i++) {
        final row = preview.rows[i];
        if (!rowsToImport.contains(row.record.number)) continue;
        if (!row.canImport) throw ArgumentError.value(row.record.number);
        final current = fresh.rows[i];
        if (!current.canImport ||
            _databaseMatchVersions(row) != _databaseMatchVersions(current)) {
          throw AdifPreviewChanged(fresh);
        }
        selected.add(current.record.qso!);
      }
      if (selected.length != rowsToImport.length) {
        throw ArgumentError.value(rowsToImport);
      }
      final now = DateTime.now().toUtc().toIso8601String();
      final batchId = newLocalId('qso');
      final batch = txn.batch();
      for (final (index, qso) in selected.indexed) {
        batch.insert(
          'qso_logs',
          _encodeQso(qso, id: '$batchId-$index', timestamp: now),
        );
      }
      await batch.commit(noResult: true);
      return selected.length;
    });
  }

  String _databaseMatchVersions(AdifImportRow row) => jsonEncode([
    for (final match in row.matches)
      if (match.fileRow == null)
        [match.qso.id, match.qso.updatedAt?.toIso8601String(), match.identical],
  ]);

  Future<AdifImportPreview> _previewAdif(
    DatabaseExecutor db,
    List<AdifRecord> records,
  ) async {
    final valid = records.where((record) => record.qso != null);
    if (valid.isEmpty) return compareAdifRecords(records, const []);
    final rows = await db.query(
      'qso_logs',
      where:
          "qso_datetime IS NOT NULL AND fmo_relay_uid IS NULL AND "
          "(recording_status IS NULL OR recording_status != 'capturing')",
      orderBy: 'id',
    );
    // An edited import can still match the source fingerprint on a later import.
    final calls = valid.map((record) => record.callsign).toSet();
    return compareAdifRecords(records, [
      for (final row in rows)
        if (calls.contains((row['callsign'] as String).trim().toUpperCase()) ||
            (row['field_metadata'] as String?)?.contains('"adifDetails"') ==
                true)
          decodeQsoRow(row),
    ]);
  }

  Future<List<QsoDraft>> callsignHistory(
    String callsign, {
    String? excludeId,
  }) async {
    if (callsign.trim().isEmpty) return const [];
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      where: [
        'UPPER(TRIM(callsign)) = ?',
        if (excludeId != null) 'id != ?',
        _confirmedHistory,
        'qso_datetime IS NOT NULL',
      ].join(' AND '),
      whereArgs: [callsign.trim().toUpperCase(), ?excludeId],
      orderBy: 'qso_datetime DESC, id',
    );
    return rows.map(decodeQsoRow).toList();
  }

  Future<DateTime?> latestCallsignContact(
    String callsign, {
    required DateTime before,
    String? excludeId,
    String? excludeAudioPath,
  }) async {
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      columns: ['qso_datetime'],
      where: [
        'UPPER(TRIM(callsign)) = ?',
        _confirmedHistory,
        'julianday(qso_datetime) < julianday(?)',
        if (excludeId != null) 'id != ?',
        if (excludeAudioPath != null) '(audio_path IS NULL OR audio_path != ?)',
      ].join(' AND '),
      whereArgs: [
        callsign.trim().toUpperCase(),
        before.toUtc().toIso8601String(),
        ?excludeId,
        ?excludeAudioPath,
      ],
      orderBy: 'julianday(qso_datetime) DESC, id',
      limit: 1,
    );
    return DateTime.tryParse(
      rows.firstOrNull?['qso_datetime'] as String? ?? '',
    );
  }

  Future<List<QsoDraft>> recordingParts(QsoDraft draft) async {
    final id = draft.id;
    if (id == null) return [draft];
    final db = await _database.instance;
    return _recordingParts(db, id);
  }

  Future<List<QsoDraft>> _recordingParts(DatabaseExecutor db, String id) async {
    final rows = await db.query(
      'qso_logs',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return const [];
    final selectedRow = rows.single;
    final selected = decodeQsoRow(selectedRow);
    final group = selected.recordingRange == null || selected.audioPath == null
        ? rows
        : await _recordingGroupRows(db, selectedRow, selected);
    final turns = await _loadTranscriptSegments(db, group);
    return [
      for (final row in group)
        decodeQsoRow(row, transcriptSegments: turns[row['id']] ?? const []),
    ];
  }

  Future<List<Map<String, Object?>>> _recordingGroupRows(
    DatabaseExecutor db,
    Map<String, Object?> selectedRow,
    QsoDraft selected,
  ) async {
    final duration = selected.recordingRange!.durationMs;
    final rows = await db.query(
      'qso_logs',
      where: 'audio_path = ? AND recorded_at IS ? AND station_session_id IS ?',
      whereArgs: [
        selected.audioPath,
        selectedRow['recorded_at'],
        selected.stationSessionId,
      ],
    );
    final parts =
        [for (final row in rows) (row: row, draft: decodeQsoRow(row))]
            .where(
              (part) =>
                  part.draft.recordingGroupId == selected.recordingGroupId &&
                  part.draft.recordingRange?.durationMs == duration,
            )
            .toList()
          ..sort(
            (a, b) => a.draft.recordingRange!.startMs.compareTo(
              b.draft.recordingRange!.startMs,
            ),
          );
    // Legacy parts have no group ID. Only a complete, unambiguous partition
    // can be reopened together. The selected part remains readable on its own.
    var end = 0;
    for (final part in parts) {
      final range = part.draft.recordingRange!;
      if (range.startMs != end) return [selectedRow];
      end = range.endMs;
    }
    return end == duration
        ? [for (final part in parts) part.row]
        : [selectedRow];
  }

  Future<void> applyRecordingCuts(
    RecordingSegmentReview snapshot,
    Set<int> cuts,
  ) async {
    final path = snapshot.sources.first.audioPath;
    final id = snapshot.sources.first.id;
    final duration = path == null ? null : await measuredWavDurationMs(path);
    if (id == null ||
        path == null ||
        duration == null ||
        duration != snapshot.durationMs) {
      throw StateError('recording_changed');
    }
    final db = await _database.instance;
    await db.transaction((txn) async {
      final current = await _recordingParts(txn, id);
      if (current.length != snapshot.sources.length ||
          current.indexed.any((entry) {
            final before = snapshot.sources[entry.$1];
            return before.id != entry.$2.id ||
                path != entry.$2.audioPath ||
                before.updatedAt != entry.$2.updatedAt;
          })) {
        throw StateError('recording_changed');
      }
      final plan = RecordingSegmentReview(
        current,
        duration,
        snapshot.ownCallsign,
      );
      if (cuts.length == plan.originalCuts.length &&
          cuts.every(plan.originalCuts.containsKey)) {
        return;
      }
      final segments = plan.buildSegments(cuts);
      final now = DateTime.now().toUtc().toIso8601String();
      for (final segment in segments) {
        if (!current.contains(segment)) {
          await _writeQso(txn, segment, segment.id ?? newLocalId('qso'), now);
        }
      }
      final retained = segments.map((segment) => segment.id).toSet();
      for (final source in current) {
        if (!retained.contains(source.id)) {
          await txn.delete('qso_logs', where: 'id = ?', whereArgs: [source.id]);
        }
      }
    });
  }

  Future<List<QsoDraft>> stationRecordings(String sessionId) async {
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      where:
          "station_session_id = ? AND (recording_status IS NULL OR recording_status != 'capturing')",
      whereArgs: [sessionId],
      orderBy: 'recorded_at, id',
    );
    final segments = await _loadTranscriptSegments(db, rows);
    return [
      for (final row in rows)
        decodeQsoRow(row, transcriptSegments: segments[row['id']] ?? const []),
    ]..sort((a, b) {
      final time = (a.recordedAt?.toUtc().toIso8601String() ?? '').compareTo(
        b.recordedAt?.toUtc().toIso8601String() ?? '',
      );
      if (time != 0) return time;
      final offset = (a.recordingRange?.startMs ?? 0).compareTo(
        b.recordingRange?.startMs ?? 0,
      );
      return offset == 0 ? a.id!.compareTo(b.id!) : offset;
    });
  }

  Future<int> countStationSegments(String sessionId) async {
    final db = await _database.instance;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) FROM qso_logs WHERE station_session_id = ?',
      [sessionId],
    );
    return Sqflite.firstIntValue(rows)!;
  }

  Future<String?> firstQueuedStationRecording() async {
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      columns: ['id', 'recording_status'],
      where:
          "station_session_id IN (SELECT id FROM station_sessions WHERE allow_cloud = 1) "
          "AND recording_status IN ('queued', 'finishingRealtime')",
      orderBy: 'recorded_at, id',
      limit: 1,
    );
    final first = rows.firstOrNull;
    return first?['recording_status'] == RecordingStatus.queued.name
        ? first!['id'] as String
        : null;
  }

  Future<bool> canAutoProcessStationRecording(String? sessionId) async {
    if (sessionId == null) return false;
    final db = await _database.instance;
    final rows = await db.query(
      'station_sessions',
      columns: ['id'],
      where: 'id = ? AND allow_cloud = 1',
      whereArgs: [sessionId],
    );
    return rows.isNotEmpty;
  }

  Future<bool> discardStationSegment(QsoDraft draft) async {
    if (draft.recordingRange != null) return false;
    final db = await _database.instance;
    return await db.delete(
          'qso_logs',
          where:
              "id = ? AND updated_at = ? AND station_session_id IS NOT NULL AND status IN ('draft','needsReview','failed')",
          whereArgs: [draft.id, draft.updatedAt?.toIso8601String()],
        ) ==
        1;
  }

  Future<void> joinStationSegments(
    QsoDraft first,
    QsoDraft second,
    String path,
  ) async {
    final db = await _database.instance;
    await db.transaction((txn) async {
      final session = first.stationSessionId;
      if (session == null || session != second.stationSessionId) {
        throw StateError('recording_changed');
      }
      if (!first.canJoinFollowing(second)) {
        throw StateError('recording_changed');
      }
      final rows = await txn.query(
        'qso_logs',
        where:
            "station_session_id = ? AND recorded_at >= ? AND (recording_status != 'capturing' OR recording_status IS NULL)",
        whereArgs: [session, first.recordedAt!.toIso8601String()],
        orderBy: 'recorded_at, id',
        limit: 2,
      );
      if (rows.length != 2 ||
          rows[0]['id'] != first.id ||
          rows[1]['id'] != second.id ||
          rows[0]['updated_at'] != first.updatedAt!.toIso8601String() ||
          rows[1]['updated_at'] != second.updatedAt!.toIso8601String()) {
        throw StateError('recording_changed');
      }
      const blank = QsoField(value: '', confidence: 0.2);
      QsoField<String>? keepReview(QsoField<String>? field) =>
          field?.userEdited == true || field?.reviewed == true ? field : null;
      final name = keepReview(first.name);
      final qth = keepReview(first.qth);
      final notes = keepReview(first.notes);
      final rig = keepReview(first.rig);
      final antenna = keepReview(first.antenna);
      final power = keepReview(first.power);
      await _writeQso(
        txn,
        first.copyWith(
          callsign: keepReview(first.callsign) ?? blank,
          band: keepReview(first.band) ?? blank,
          frequency: keepReview(first.frequency) ?? blank,
          mode: keepReview(first.mode) ?? blank,
          sentRst: keepReview(first.sentRst) ?? blank,
          receivedRst: keepReview(first.receivedRst) ?? blank,
          name: name,
          clearName: name == null,
          qth: qth,
          clearQth: qth == null,
          notes: notes,
          clearNotes: notes == null,
          rig: rig,
          clearRig: rig == null,
          antenna: antenna,
          clearAntenna: antenna == null,
          power: power,
          clearPower: power == null,
          audioPath: path,
          // A joined recording containing any radio audio stays local.
          vrn76Audio: first.vrn76Audio || second.vrn76Audio,
          clearRawTranscript: true,
          recordingStatus: RecordingStatus.pending,
          recordingInterrupted:
              first.recordingInterrupted || second.recordingInterrupted,
        ),
        first.id!,
        DateTime.now().toUtc().toIso8601String(),
      );
      await txn.delete('qso_logs', where: 'id = ?', whereArgs: [second.id]);
    });
  }

  Future<List<QsoDraft>> interruptedCandidates() async {
    final db = await _database.instance;
    final rows = await db.query(
      'qso_logs',
      where:
          "recording_status IN ('capturing', 'finishingRealtime', 'processingCloud')",
    );
    final segments = await _loadTranscriptSegments(db, rows);
    return [
      for (final row in rows)
        decodeQsoRow(row, transcriptSegments: segments[row['id']] ?? const []),
    ];
  }

  Future<void> checkpointStationTranscript(
    String id,
    List<TranscriptSegment> segments,
  ) async {
    final db = await _database.instance;
    await db.transaction((txn) async {
      final saved = await txn.update(
        'qso_logs',
        {'raw_transcript': formatTranscriptSegmentsForStructuring(segments)},
        where:
            "id = ? AND station_session_id IS NOT NULL AND recording_status = 'capturing'",
        whereArgs: [id],
      );
      if (saved == 1) {
        await _replaceTranscriptSegments(
          txn,
          qsoId: id,
          segments: segments,
          timestamp: DateTime.now().toUtc().toIso8601String(),
        );
      }
    });
  }

  Future<bool> updateCapturingStationActivity(
    String id,
    QsoMapDetails details,
  ) async {
    final db = await _database.instance;
    const selector =
        "id = ? AND station_session_id IS NOT NULL AND recording_status = 'capturing'";
    return db.transaction((txn) async {
      final rows = await txn.query(
        'qso_logs',
        columns: ['field_metadata'],
        where: selector,
        whereArgs: [id],
      );
      if (rows.isEmpty) return false;
      final metadata = _decodeFieldMetadata(
        rows.single['field_metadata'] as String?,
      );
      return await txn.update(
            'qso_logs',
            {
              'field_metadata': jsonEncode({
                ...?metadata,
                'mapDetails': details.toJson(),
              }),
            },
            where: selector,
            whereArgs: [id],
          ) ==
          1;
    });
  }

  Future<bool> discardInterrupted(QsoDraft draft) async {
    if (draft.recordingRange != null) return false;
    final db = await _database.instance;
    return await db.delete(
          'qso_logs',
          where:
              "id = ? AND updated_at = ? AND recording_interrupted = 1 AND status IN ('draft', 'needsReview', 'failed')",
          whereArgs: [draft.id, draft.updatedAt?.toIso8601String()],
        ) ==
        1;
  }

  Future<bool> replaceRecording(QsoDraft before, QsoDraft after) async {
    final db = await _database.instance;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'qso_logs',
        columns: ['id'],
        where: 'id = ? AND updated_at = ? AND recording_status IS ?',
        whereArgs: [
          before.id,
          before.updatedAt!.toIso8601String(),
          before.recordingStatus?.name,
        ],
      );
      if (rows.isEmpty) return false;
      await _writeQso(
        txn,
        after,
        before.id!,
        DateTime.now().toUtc().toIso8601String(),
      );
      return true;
    });
  }

  Future<String> saveImportedQso(QsoDraft qso, String importJobId) =>
      _saveQso(qso, importJobId: importJobId);

  Future<String> _saveQso(QsoDraft qso, {String? importJobId}) async {
    if ((qso.status == LogStatus.confirmed ||
            qso.status == LogStatus.exported) &&
        !qso.hasRequiredFields) {
      throw StateError('required_qso_fields_missing');
    }
    if ((qso.status == LogStatus.confirmed ||
            qso.status == LogStatus.exported) &&
        qso.hasUnreviewedFields) {
      throw StateError('unreviewed_qso_fields');
    }

    final db = await _database.instance;
    final now = DateTime.now().toUtc().toIso8601String();
    final id = qso.id ?? newLocalId('qso');
    await db.transaction((txn) async {
      final confirmed =
          qso.status == LogStatus.confirmed || qso.status == LogStatus.exported;
      if (confirmed && qso.contestExchange != null) {
        final sessions = await txn.query(
          'station_sessions',
          columns: ['parameters'],
          where: 'id = ?',
          whereArgs: [qso.stationSessionId],
        );
        final contest = sessions.isEmpty
            ? null
            : StationParameters.fromJson(
                jsonDecode(sessions.single['parameters'] as String),
              ).contest;
        if (contest == null || wpxIssues(qso, contest).isNotEmpty) {
          throw StateError('contest_export_incomplete');
        }
      }
      if (qso.updatedAt != null &&
          (qso.stationSessionId != null || qso.audioPath != null)) {
        final current = await txn.query(
          'qso_logs',
          columns: ['updated_at'],
          where: 'id = ?',
          whereArgs: [id],
        );
        if (current.firstOrNull?['updated_at'] !=
            qso.updatedAt!.toIso8601String()) {
          throw StateError('recording_changed');
        }
      }
      await _writeQso(
        txn,
        confirmed
            ? qso.copyWith(clearRecordingStatus: true)
            : qso.recordingStatus == RecordingStatus.queued ||
                  qso.recordingStatus == RecordingStatus.processingCloud
            ? qso.copyWith(recordingStatus: RecordingStatus.pending)
            : qso,
        id,
        now,
      );
      if (importJobId != null) {
        final attached = await txn.update(
          'import_jobs',
          {
            'status': encodeImportJobStatus(ImportJobStatus.completed),
            'generated_qso_id': id,
            'error_message': null,
            'updated_at': now,
          },
          where: 'id = ? AND status = ? AND generated_qso_id IS NULL',
          whereArgs: [
            importJobId,
            encodeImportJobStatus(ImportJobStatus.reviewing),
          ],
        );
        if (attached != 1) throw StateError('import_job_not_in_review');
      }
    });
    return id;
  }

  Future<void> _writeQso(
    Transaction txn,
    QsoDraft qso,
    String id,
    String now,
  ) async {
    if (qso.contestExchange case final exchange?) {
      final session = qso.stationSessionId;
      if (session == null) throw StateError('contest_session_missing');
      final serial =
          exchange.sent ??
          (qso.recordingStatus == RecordingStatus.capturing
              ? await _nextContestSerial(txn, session)
              : null);
      if (serial != null) {
        if (!isContestSerial(serial)) {
          throw StateError('contest_serial_invalid');
        }
        final key = [session, serial];
        final owners = await txn.query(
          'contest_serials',
          columns: ['owner_id'],
          where: 'station_session_id = ? AND serial = ?',
          whereArgs: key,
        );
        if (owners.isEmpty) {
          await txn.insert('contest_serials', {
            'station_session_id': session,
            'serial': serial,
            'owner_id': id,
          });
        } else if (owners.single['owner_id'] != id) {
          throw StateError('contest_serial_in_use');
        }
        if (serial != exchange.sent) {
          qso = qso.copyWith(contestExchange: ContestExchange(sent: serial));
        }
      }
    }
    final rows = qso.id == null
        ? const <Map<String, Object?>>[]
        : await txn.query(
            'qso_logs',
            where: 'id = ?',
            whereArgs: [id],
            limit: 1,
          );
    if (rows.isEmpty) {
      await txn.insert('qso_logs', _encodeQso(qso, id: id, timestamp: now));
      await _replaceTranscriptSegments(
        txn,
        qsoId: id,
        segments: qso.transcriptSegments,
        timestamp: now,
      );
      return;
    }

    final existing = decodeQsoRow(rows.single);
    final encoded = _encodeQso(
      qso,
      id: id,
      timestamp: now,
      createdAt: rows.single['created_at'] as String,
      existingSatellite: existing.satellite == null
          ? (_decodeFieldMetadata(
              rows.single['field_metadata'] as String?,
            )?['satellite'])
          : null,
    );
    await txn.update('qso_logs', encoded, where: 'id = ?', whereArgs: [id]);
    await _replaceTranscriptSegments(
      txn,
      qsoId: id,
      segments: qso.transcriptSegments,
      timestamp: now,
    );
    if (toAdifRecord(existing) != toAdifRecord(decodeQsoRow(encoded))) {
      await txn.update(
        'logbook_uploads',
        {
          'status': encodeLogbookUploadStatus(LogbookUploadStatus.stale),
          'updated_at': now,
        },
        where: 'qso_id = ? AND status = ?',
        whereArgs: [
          id,
          encodeLogbookUploadStatus(LogbookUploadStatus.succeeded),
        ],
      );
    }
  }

  Future<void> clearAudioPath(String id, {String? expectedPath}) async {
    final db = await _database.instance;
    await db.update(
      'qso_logs',
      {
        'audio_path': null,
        'original_audio_deleted': encodeBool(true),
        'recording_status': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: expectedPath == null ? 'id = ?' : 'id = ? AND audio_path = ?',
      whereArgs: [id, ?expectedPath],
    );
  }

  Future<void> setAudioPath(
    String id,
    String path, {
    RecordingStatus? recordingStatus,
  }) async {
    final db = await _database.instance;
    await db.update(
      'qso_logs',
      {
        'audio_path': path,
        'original_audio_deleted': encodeBool(false),
        if (recordingStatus != null) 'recording_status': recordingStatus.name,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearRawTranscript(String id) async {
    await setRawTranscript(id, null);
  }

  Future<void> setRawTranscript(
    String id,
    String? rawTranscript, {
    List<TranscriptSegment>? transcriptSegments,
  }) async {
    final db = await _database.instance;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final updated = await txn.update(
        'qso_logs',
        {'raw_transcript': rawTranscript, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (updated == 0) {
        return;
      }
      if (rawTranscript == null) {
        await txn.update(
          'qso_logs',
          {'recording_status': RecordingStatus.pending.name},
          where:
              "id = ? AND recording_status IN ('finishingRealtime', 'queued', 'processingCloud')",
          whereArgs: [id],
        );
        await txn.delete(
          'transcript_segments',
          where: 'qso_id = ?',
          whereArgs: [id],
        );
      } else if (transcriptSegments != null) {
        await _replaceTranscriptSegments(
          txn,
          qsoId: id,
          segments: transcriptSegments,
          timestamp: now,
        );
      }
    });
  }

  Future<void> clearAllAudioPaths() async {
    final db = await _database.instance;
    await db.update('qso_logs', {
      'audio_path': null,
      'original_audio_deleted': encodeBool(true),
      'recording_status': null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, where: 'audio_path IS NOT NULL');
  }

  Future<void> clearAllRawTranscripts() async {
    final db = await _database.instance;
    const where = "raw_transcript IS NOT NULL AND raw_transcript != ''";
    await db.transaction((txn) async {
      await txn.delete('transcript_segments');
      await txn.update(
        'qso_logs',
        {'recording_status': RecordingStatus.pending.name},
        where:
            "recording_status IN ('finishingRealtime', 'processingCloud') OR (recording_status = 'queued' AND ($where))",
      );
      await txn.update('qso_logs', {
        'raw_transcript': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, where: where);
    });
  }

  Future<int> countRetainedAudio() async {
    final db = await _database.instance;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM qso_logs WHERE audio_path IS NOT NULL',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> countRawTranscripts() async {
    final db = await _database.instance;
    final result = await db.rawQuery('''
SELECT COUNT(*) AS count
FROM qso_logs q
WHERE (q.raw_transcript IS NOT NULL AND q.raw_transcript != '')
   OR EXISTS (
     SELECT 1 FROM transcript_segments segment WHERE segment.qso_id = q.id
   )
''');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<Map<String, List<TranscriptSegment>>> _loadTranscriptSegments(
    DatabaseExecutor db,
    List<Map<String, Object?>> qsoRows,
  ) async {
    if (qsoRows.isEmpty) {
      return const {};
    }
    final audioPathByQso = <String, String?>{
      for (final row in qsoRows)
        row['id'] as String: row['audio_path'] as String?,
    };
    final qsoIds = audioPathByQso.keys.toList(growable: false);
    final result = <String, List<TranscriptSegment>>{};
    const batchSize = 500;
    for (var start = 0; start < qsoIds.length; start += batchSize) {
      final end = start + batchSize < qsoIds.length
          ? start + batchSize
          : qsoIds.length;
      final batch = qsoIds.sublist(start, end);
      final placeholders = List.filled(batch.length, '?').join(', ');
      final rows = await db.query(
        'transcript_segments',
        where: 'qso_id IN ($placeholders)',
        whereArgs: batch,
        orderBy: 'qso_id ASC, id ASC',
      );
      for (final row in rows) {
        final qsoId = row['qso_id'] as String;
        (result[qsoId] ??= []).add(
          _decodeTranscriptSegment(row, audioPath: audioPathByQso[qsoId]),
        );
      }
    }
    return result;
  }

  Future<void> _replaceTranscriptSegments(
    DatabaseExecutor db, {
    required String qsoId,
    required List<TranscriptSegment> segments,
    required String timestamp,
  }) async {
    for (final segment in segments) {
      final startOffset = segment.startOffset;
      final endOffset = segment.endOffset;
      if ((startOffset == null) != (endOffset == null)) {
        throw StateError('incomplete_transcript_segment_timeline');
      }
      if (segment.recordingAudioOffset?.isNegative == true ||
          startOffset?.isNegative == true ||
          endOffset?.isNegative == true ||
          (startOffset != null &&
              endOffset != null &&
              endOffset < startOffset)) {
        throw StateError('invalid_transcript_segment_timeline');
      }
    }
    await db.delete(
      'transcript_segments',
      where: 'qso_id = ?',
      whereArgs: [qsoId],
    );
    for (final segment in segments) {
      final startOffset = segment.startOffset;
      final endOffset = segment.endOffset;
      await db.insert('transcript_segments', {
        'qso_id': qsoId,
        'speaker': segment.speaker.name,
        'text': segment.text,
        'is_final': encodeBool(segment.isFinal),
        'start_offset_ms': startOffset?.inMilliseconds,
        'end_offset_ms': endOffset?.inMilliseconds,
        'event_id': segment.isRadioLane ? segment.id : null,
        'recording_audio_offset_ms':
            segment.recordingAudioOffset?.inMilliseconds,
        'created_at': timestamp,
      });
    }
  }

  Map<String, Object?> _encodeQso(
    QsoDraft qso, {
    required String id,
    required String timestamp,
    String? createdAt,
    Object? existingSatellite,
  }) {
    return {
      'id': id,
      'status': encodeLogStatus(qso.status),
      'callsign': qso.callsign.value.trim().toUpperCase(),
      'callsign_confidence': qso.callsign.confidence,
      'callsign_user_edited': encodeBool(qso.callsign.userEdited),
      'callsign_source_text': qso.callsign.sourceText,
      'qso_datetime': qso.dateTime.value?.toUtc().toIso8601String(),
      'fmo_relay_uid': qso.fmoRelayUid,
      'fmo_relay_name': qso.fmoRelayName,
      'band': qso.band.value.trim(),
      'frequency': qso.frequency.value.trim(),
      'mode': qso.mode.value.trim().toUpperCase(),
      'sent_rst': qso.sentRst.value.trim(),
      'received_rst': qso.receivedRst.value.trim(),
      'name': qso.name?.value.trim(),
      'qth': qso.qth?.value.trim(),
      'qth_confidence': qso.qth?.confidence,
      'notes': qso.notes?.value.trim(),
      'rig': qso.rig?.value.trim(),
      'antenna': qso.antenna?.value.trim(),
      'power': qso.power?.value.trim(),
      'audio_path': qso.audioPath,
      'original_audio_deleted': encodeBool(qso.originalAudioDeleted),
      'recording_status': qso.recordingStatus?.name,
      'recording_interrupted': encodeBool(qso.recordingInterrupted),
      'manual_entry': encodeBool(qso.manualEntry),
      'station_session_id': qso.stationSessionId,
      'station_location': qso.stationLocation,
      'recorded_at': qso.recordedAt?.toUtc().toIso8601String(),
      'raw_transcript': qso.rawTranscript,
      'field_metadata': jsonEncode({
        'callsign': _encodeFieldMetadata(qso.callsign),
        'dateTime': _encodeFieldMetadata(qso.dateTime),
        'band': _encodeFieldMetadata(qso.band),
        'frequency': _encodeFieldMetadata(qso.frequency),
        'mode': _encodeFieldMetadata(qso.mode),
        'satellite': ?(qso.satellite?.toJson() ?? existingSatellite),
        if (qso.contestExchange case final exchange?)
          'contestExchange': exchange.toJson(),
        'sentRst': _encodeFieldMetadata(qso.sentRst),
        'receivedRst': _encodeFieldMetadata(qso.receivedRst),
        if (qso.name != null) 'name': _encodeFieldMetadata(qso.name!),
        if (qso.qth != null) 'qth': _encodeFieldMetadata(qso.qth!),
        if (qso.notes != null) 'notes': _encodeFieldMetadata(qso.notes!),
        if (qso.rig != null) 'rig': _encodeFieldMetadata(qso.rig!),
        if (qso.antenna != null) 'antenna': _encodeFieldMetadata(qso.antenna!),
        if (qso.power != null) 'power': _encodeFieldMetadata(qso.power!),
        if (qso.adifDetails case final details?)
          'adifDetails': {
            'sourceFingerprint': details.sourceFingerprint,
            'minutePrecision': details.minutePrecision,
            if (details.submode != null) 'submode': details.submode,
            if (details.contactRig != null) 'contactRig': details.contactRig,
            'stationCallsign': ?details.stationCallsign,
          },
        if (qso.locallyTranscribed) 'locallyTranscribed': true,
        if (!qso.mapDetails.isEmpty) 'mapDetails': qso.mapDetails.toJson(),
        if (qso.vrn76Audio) 'audioSource': 'vrn76',
        if (qso.recordingRange case final range?)
          'recordingRange': [range.startMs, range.endMs, range.durationMs],
        if (qso.recordingRange != null)
          'recordingGroupId': ?qso.recordingGroupId,
        if (qso.errorMessage?.startsWith('local_asr_') == true)
          'localTranscriptionError': qso.errorMessage,
      }),
      'created_at': createdAt ?? timestamp,
      'updated_at': timestamp,
    };
  }
}

QsoDraft decodeQsoRow(
  Map<String, Object?> row, {
  List<TranscriptSegment> transcriptSegments = const [],
}) {
  final status = decodeLogStatus(row['status'] as String?);
  final metadata = _decodeFieldMetadata(row['field_metadata'] as String?);
  final adifDetails = _metadataFor(metadata, 'adifDetails');
  final legacyReviewed =
      metadata == null &&
      (status == LogStatus.confirmed || status == LogStatus.exported);
  final dateTimeText = row['qso_datetime'] as String?;
  final dateTime = dateTimeText == null
      ? null
      : DateTime.parse(dateTimeText).toLocal();
  return QsoDraft(
    id: row['id'] as String,
    status: status,
    fmoRelayUid: row['fmo_relay_uid'] as String?,
    fmoRelayName: row['fmo_relay_name'] as String?,
    callsign: _decodeQsoField(
      value: row['callsign'] as String,
      metadata: _metadataFor(metadata, 'callsign'),
      fallbackConfidence: (row['callsign_confidence'] as num).toDouble(),
      fallbackUserEdited: decodeBool(row['callsign_user_edited']),
      fallbackReviewed: legacyReviewed,
      fallbackSourceText: row['callsign_source_text'] as String?,
    ),
    dateTime: _decodeQsoField(
      value: dateTime,
      metadata: _metadataFor(metadata, 'dateTime'),
      fallbackReviewed: legacyReviewed,
    ),
    band: _decodeQsoField(
      value: row['band'] as String,
      metadata: _metadataFor(metadata, 'band'),
      fallbackReviewed: legacyReviewed,
    ),
    frequency: _decodeQsoField(
      value: row['frequency'] as String,
      metadata: _metadataFor(metadata, 'frequency'),
      fallbackReviewed: legacyReviewed,
    ),
    mode: _decodeQsoField(
      value: row['mode'] as String,
      metadata: _metadataFor(metadata, 'mode'),
      fallbackReviewed: legacyReviewed,
    ),
    sentRst: _decodeQsoField(
      value: row['sent_rst'] as String,
      metadata: _metadataFor(metadata, 'sentRst'),
      fallbackReviewed: legacyReviewed,
    ),
    receivedRst: _decodeQsoField(
      value: row['received_rst'] as String,
      metadata: _metadataFor(metadata, 'receivedRst'),
      fallbackReviewed: legacyReviewed,
    ),
    name: _optionalQsoField(
      row['name'] as String?,
      metadata: _metadataFor(metadata, 'name'),
      fallbackReviewed: legacyReviewed,
    ),
    qth: _optionalQsoField(
      row['qth'] as String?,
      metadata: _metadataFor(metadata, 'qth'),
      fallbackConfidence: (row['qth_confidence'] as num?)?.toDouble(),
      fallbackReviewed: legacyReviewed,
    ),
    notes: _optionalQsoField(
      row['notes'] as String?,
      metadata: _metadataFor(metadata, 'notes'),
      fallbackReviewed: legacyReviewed,
    ),
    rig: _optionalQsoField(
      row['rig'] as String?,
      metadata: _metadataFor(metadata, 'rig'),
      fallbackReviewed: legacyReviewed,
    ),
    antenna: _optionalQsoField(
      row['antenna'] as String?,
      metadata: _metadataFor(metadata, 'antenna'),
      fallbackReviewed: legacyReviewed,
    ),
    power: _optionalQsoField(
      row['power'] as String?,
      metadata: _metadataFor(metadata, 'power'),
      fallbackReviewed: legacyReviewed,
    ),
    audioPath: row['audio_path'] as String?,
    vrn76Audio: metadata?['audioSource'] == 'vrn76',
    originalAudioDeleted: decodeBool(row['original_audio_deleted']),
    recordingStatus: RecordingStatus.values
        .asNameMap()[row['recording_status']],
    recordingInterrupted: decodeBool(row['recording_interrupted']),
    manualEntry: decodeBool(row['manual_entry']),
    stationSessionId: row['station_session_id'] as String?,
    stationLocation: row['station_location'] as String?,
    recordedAt: DateTime.tryParse(row['recorded_at'] as String? ?? ''),
    recordingRange: _decodeRecordingRange(metadata?['recordingRange']),
    recordingGroupId: switch (metadata?['recordingGroupId']) {
      final String group => group,
      _ => null,
    },
    rawTranscript: row['raw_transcript'] as String?,
    locallyTranscribed: metadata?['locallyTranscribed'] == true,
    errorMessage: metadata?['localTranscriptionError'] as String?,
    transcriptSegments: transcriptSegments,
    updatedAt: DateTime.parse(row['updated_at'] as String).toUtc(),
    adifDetails: adifDetails == null
        ? null
        : AdifDetails(
            sourceFingerprint: adifDetails['sourceFingerprint'] as String,
            minutePrecision: adifDetails['minutePrecision'] == true,
            submode: adifDetails['submode'] as String?,
            contactRig: adifDetails['contactRig'] as String?,
            stationCallsign: adifDetails['stationCallsign'] as String?,
          ),
    mapDetails: QsoMapDetails.fromJson(metadata?['mapDetails']),
    satellite: SatelliteContact.fromJson(metadata?['satellite']),
    contestExchange: ContestExchange.fromJson(metadata?['contestExchange']),
  );
}

TranscriptSegment _decodeTranscriptSegment(
  Map<String, Object?> row, {
  required String? audioPath,
}) {
  final speakerName = row['speaker'] as String?;
  TranscriptSpeaker? speaker;
  for (final candidate in TranscriptSpeaker.values) {
    if (candidate.name == speakerName) {
      speaker = candidate;
      break;
    }
  }
  if (speaker == null) {
    throw const FormatException('invalid_transcript_segment_speaker');
  }

  final startMs = (row['start_offset_ms'] as num?)?.toInt();
  final endMs = (row['end_offset_ms'] as num?)?.toInt();
  if ((startMs == null) != (endMs == null)) {
    throw const FormatException('incomplete_transcript_segment_timeline');
  }
  if ((startMs != null && startMs < 0) ||
      (endMs != null && endMs < 0) ||
      (startMs != null && endMs != null && endMs < startMs)) {
    throw const FormatException('invalid_transcript_segment_timeline');
  }
  final startOffset = startMs == null ? null : Duration(milliseconds: startMs);
  final endOffset = endMs == null ? null : Duration(milliseconds: endMs);
  return TranscriptSegment(
    id: row['event_id'] as String? ?? row['id'].toString(),
    speaker: speaker,
    text: row['text'] as String,
    isFinal: decodeBool(row['is_final']),
    audioPath: audioPath,
    duration: startOffset == null || endOffset == null
        ? null
        : endOffset - startOffset,
    startOffset: startOffset,
    endOffset: endOffset,
    recordingAudioOffset: switch (row['recording_audio_offset_ms'] as int?) {
      final ms? when ms >= 0 => Duration(milliseconds: ms),
      null => null,
      _ => throw const FormatException('invalid_transcript_segment_timeline'),
    },
  );
}

Map<String, Object?> _encodeFieldMetadata<T>(QsoField<T> field) => {
  'confidence': field.confidence,
  'userEdited': field.userEdited,
  'reviewed': field.reviewed,
  'sourceText': field.sourceText,
};

Map<String, Object?>? _decodeFieldMetadata(String? value) {
  if (value == null) {
    return null;
  }
  final decoded = jsonDecode(value);
  if (decoded is! Map) {
    throw const FormatException('invalid_qso_field_metadata');
  }
  return Map<String, Object?>.from(decoded);
}

Map<String, Object?>? _metadataFor(Map<String, Object?>? metadata, String key) {
  final value = metadata?[key];
  if (value == null) {
    return null;
  }
  if (value is! Map) {
    throw const FormatException('invalid_qso_field_metadata');
  }
  return Map<String, Object?>.from(value);
}

QsoField<T> _decodeQsoField<T>({
  required T value,
  Map<String, Object?>? metadata,
  double fallbackConfidence = 1,
  bool fallbackUserEdited = false,
  bool fallbackReviewed = false,
  String? fallbackSourceText,
}) {
  return QsoField<T>(
    value: value,
    confidence:
        (metadata?['confidence'] as num?)?.toDouble() ?? fallbackConfidence,
    userEdited: metadata == null
        ? fallbackUserEdited
        : decodeBool(metadata['userEdited']),
    reviewed: metadata == null
        ? fallbackReviewed
        : decodeBool(metadata['reviewed']),
    sourceText: metadata == null
        ? fallbackSourceText
        : metadata['sourceText'] as String?,
  );
}

QsoField<String>? _optionalQsoField(
  String? value, {
  Map<String, Object?>? metadata,
  double? fallbackConfidence,
  bool fallbackReviewed = false,
}) {
  if (value == null ||
      (value.isEmpty &&
          metadata?['userEdited'] != true &&
          metadata?['sourceText'] == null)) {
    return null;
  }
  return _decodeQsoField(
    value: value,
    metadata: metadata,
    fallbackConfidence: fallbackConfidence ?? 1,
    fallbackReviewed: fallbackReviewed,
  );
}

RecordingRange? _decodeRecordingRange(Object? value) {
  if (value == null) return null;
  if (value case [
    final int start,
    final int end,
    final int duration,
  ] when start >= 0 && end > start && duration >= end) {
    return (startMs: start, endMs: end, durationMs: duration);
  }
  throw const FormatException('invalid_recording_range');
}
