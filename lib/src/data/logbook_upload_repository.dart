import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../domain/app_models.dart';
import '../domain/qrz_upload.dart';
import 'adif_codec.dart';
import 'app_database.dart';
import 'model_codec.dart';
import 'qso_repository.dart';

class QrzUploadAttempt {
  const QrzUploadAttempt._(this.qso, this.pending);

  final QsoDraft qso;
  final LogbookUploadEntry pending;
}

class LogbookUploadRepository {
  LogbookUploadRepository(this._database);

  final AppDatabase _database;
  static final _random = Random.secure();
  static const _qrz = ExternalLogbook.qrz;

  Future<LogbookUploadEntry?> findUpload({
    required String qsoId,
    required ExternalLogbook logbook,
  }) async {
    final db = await _database.instance;
    return _findUpload(db, qsoId: qsoId, logbook: logbook);
  }

  Future<Map<String, LogbookUploadEntry>> listUploads(
    ExternalLogbook logbook,
  ) async {
    final db = await _database.instance;
    final rows = await db.query(
      'logbook_uploads',
      where: 'logbook = ?',
      whereArgs: [encodeExternalLogbook(logbook)],
    );
    return {for (final row in rows) row['qso_id'] as String: _decode(row)};
  }

  Future<LogbookUploadEntry?> _findUpload(
    DatabaseExecutor db, {
    required String qsoId,
    required ExternalLogbook logbook,
  }) async {
    final rows = await db.query(
      'logbook_uploads',
      where: 'qso_id = ? AND logbook = ?',
      whereArgs: [qsoId, encodeExternalLogbook(logbook)],
      limit: 1,
    );
    return rows.isEmpty ? null : _decode(rows.single);
  }

  Future<QsoDraft?> _findQso(DatabaseExecutor db, String id) async {
    final rows = await db.query('qso_logs', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : decodeQsoRow(rows.single);
  }

  /// Compare the preview and claim this record before starting any request.
  Future<({QrzUploadAttempt? attempt, QrzUploadCandidate candidate})> claimQrz(
    QrzUploadCandidate preview,
  ) async {
    final id = preview.qso.id;
    if (id == null || preview.block != null) {
      return (attempt: null, candidate: preview);
    }
    final db = await _database.instance;
    return db.transaction((txn) async {
      final qso = await _findQso(txn, id);
      final sync = await _findUpload(txn, qsoId: id, logbook: _qrz);
      final current = QrzUploadCandidate(
        qso ?? preview.qso,
        sync,
        unavailable: qso == null ? QrzUploadBlock.removed : null,
      );
      if (qso == null || current.block != null) {
        return (attempt: null, candidate: current);
      }
      if (qso.updatedAt != preview.qso.updatedAt ||
          qso.status != preview.qso.status ||
          toAdifRecord(qso) != toAdifRecord(preview.qso) ||
          sync?.id != preview.sync?.id ||
          sync?.status != preview.sync?.status) {
        return (
          attempt: null,
          candidate: QrzUploadCandidate(
            qso,
            sync,
            unavailable: QrzUploadBlock.changed,
          ),
        );
      }
      final now = DateTime.now().toUtc().toIso8601String();
      final nonce = List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final row = {
        'id': '$id-qrz-$nonce',
        'qso_id': id,
        'logbook': encodeExternalLogbook(_qrz),
        'status': encodeLogbookUploadStatus(LogbookUploadStatus.pending),
        'created_at': now,
        'updated_at': now,
      };
      await txn.insert(
        'logbook_uploads',
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return (
        attempt: QrzUploadAttempt._(qso, _decode(row)),
        candidate: current,
      );
    });
  }

  /// The pending row survives shutdown and ambiguous responses. Only a
  /// definitive response to this exact attempt can change that row.
  Future<LogbookUploadEntry?> finishQrz(
    QrzUploadAttempt attempt, {
    required bool accepted,
    String? remoteId,
  }) async {
    final db = await _database.instance;
    return db.transaction((txn) async {
      final id = attempt.qso.id!;
      final existing = await _findUpload(txn, qsoId: id, logbook: _qrz);
      if (existing?.id != attempt.pending.id ||
          existing?.status != LogbookUploadStatus.pending) {
        return existing;
      }
      final qso = await _findQso(txn, id);
      if (qso == null) return null;
      final status = !accepted
          ? LogbookUploadStatus.failed
          : toAdifRecord(qso) == toAdifRecord(attempt.qso)
          ? LogbookUploadStatus.succeeded
          : LogbookUploadStatus.stale;
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'logbook_uploads',
        {
          'status': encodeLogbookUploadStatus(status),
          'remote_id': accepted ? remoteId : null,
          'uploaded_at': accepted ? now : null,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [attempt.pending.id],
      );
      return _findUpload(txn, qsoId: id, logbook: _qrz);
    });
  }

  LogbookUploadEntry _decode(Map<String, Object?> row) {
    final uploadedAt = row['uploaded_at'] as String?;
    final status = decodeLogbookUploadStatus(row['status'] as String?);
    // Earlier versions saved the provider's rejection text. Use it only to
    // avoid retrying an existing remote duplicate and never display it.
    final legacyDuplicate =
        status == LogbookUploadStatus.failed &&
        isQrzDuplicateRejection(row['error_message'] as String? ?? '');
    return LogbookUploadEntry(
      id: row['id'] as String,
      qsoId: row['qso_id'] as String,
      logbook: decodeExternalLogbook(row['logbook'] as String?),
      status: legacyDuplicate ? LogbookUploadStatus.pending : status,
      remoteId: row['remote_id'] as String?,
      uploadedAt: uploadedAt == null ? null : DateTime.parse(uploadedAt),
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }
}
