import '../data/logbook_upload_repository.dart';
import '../domain/app_models.dart';
import '../domain/qrz_upload.dart';
import 'qrz_logbook_upload_service.dart';

enum QrzBatchProgress { queued, sending, finished, stopped, localError }

class QrzBatchRow {
  const QrzBatchRow(this.candidate, this.progress);

  final QrzUploadCandidate candidate;
  final QrzBatchProgress progress;

  bool get canRetry =>
      progress == QrzBatchProgress.finished &&
      candidate.sync?.status == LogbookUploadStatus.failed &&
      candidate.block == null;
}

class QrzBatchUpload {
  QrzBatchUpload(this._repository, this._service);

  final LogbookUploadRepository _repository;
  final QrzLogbookUploadService _service;

  Future<void> send({
    required List<QrzUploadCandidate> preview,
    required String apiKey,
    required bool Function() shouldStop,
    required void Function(int index, QrzBatchRow row) onProgress,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const QrzUploadException(QrzUploadFailureReason.missingApiKey);
    }
    for (final (index, candidate) in preview.indexed) {
      if (shouldStop()) {
        onProgress(index, QrzBatchRow(candidate, QrzBatchProgress.stopped));
        continue;
      }
      final result = await _sendOne(
        candidate,
        apiKey: apiKey,
        onSending: () =>
            onProgress(index, QrzBatchRow(candidate, QrzBatchProgress.sending)),
      );
      onProgress(index, result);
    }
  }

  Future<QrzBatchRow> _sendOne(
    QrzUploadCandidate candidate, {
    required String apiKey,
    required void Function() onSending,
  }) async {
    final ({QrzUploadAttempt? attempt, QrzUploadCandidate candidate}) claim;
    try {
      claim = await _repository.claimQrz(candidate);
    } catch (_) {
      return QrzBatchRow(candidate, QrzBatchProgress.localError);
    }
    final attempt = claim.attempt;
    if (attempt == null) {
      return QrzBatchRow(claim.candidate, QrzBatchProgress.finished);
    }
    onSending();
    try {
      String? remoteId;
      var accepted = false;
      try {
        final response = await _service.upload(
          apiKey: apiKey,
          qso: attempt.qso,
        );
        remoteId = response.remoteId;
        accepted = true;
      } on QrzUploadException catch (error) {
        if (error.reason != QrzUploadFailureReason.rejected) rethrow;
      }
      final sync = await _repository.finishQrz(
        attempt,
        accepted: accepted,
        remoteId: remoteId,
      );
      if (sync != null) {
        return QrzBatchRow(
          QrzUploadCandidate(candidate.qso, sync),
          QrzBatchProgress.finished,
        );
      }
    } catch (_) {
      // The request may have reached QRZ. Keep the durable claim in place.
    }
    return QrzBatchRow(
      QrzUploadCandidate(
        candidate.qso,
        attempt.pending,
        unavailable: QrzUploadBlock.unknown,
      ),
      QrzBatchProgress.finished,
    );
  }
}
