import 'app_models.dart';

enum QrzUploadBlock {
  needsConfirmation,
  fmo,
  missingFields,
  unreviewedFields,
  invalidCallsign,
  invalidFrequency,
  alreadyUploaded,
  locallyModified,
  unknown,
  changed,
  removed,
}

// These checks also apply to confirmed logs saved by older app versions.
QrzUploadBlock? qrzFieldBlock(QsoDraft qso) {
  if (qso.isFmo) return QrzUploadBlock.fmo;
  if (qso.status != LogStatus.confirmed && qso.status != LogStatus.exported) {
    return QrzUploadBlock.needsConfirmation;
  }
  if (!qso.hasRequiredFields) return QrzUploadBlock.missingFields;
  if (qso.satellite case final satellite?) {
    if (satellite.name.isEmpty ||
        qso.mode.value.isEmpty ||
        (qso.band.value.isEmpty && qso.frequency.value.isEmpty)) {
      return QrzUploadBlock.missingFields;
    }
  }
  if (qso.hasUnreviewedFields) return QrzUploadBlock.unreviewedFields;
  if (qso.manualEntry && !isValidManualCallsign(qso.callsign.value)) {
    return QrzUploadBlock.invalidCallsign;
  }
  if (hasInvalidQsoFrequency(
    qso.frequency.value,
    imported: qso.adifDetails != null,
  )) {
    return QrzUploadBlock.invalidFrequency;
  }
  return null;
}

final _manualCallsign = RegExp(
  r'^(?=.*[A-Z])(?=.*[0-9])[A-Z0-9]+(?:/[A-Z0-9]+)*$',
);

bool isValidManualCallsign(String value) =>
    _manualCallsign.hasMatch(value.trim().toUpperCase());

bool hasInvalidQsoFrequency(String value, {required bool imported}) {
  final text = value.trim();
  if (text.isEmpty) return false;
  final parsed = double.tryParse(text);
  return parsed == null ||
      !parsed.isFinite ||
      parsed <= 0 ||
      (!imported && (parsed < 0.1 || parsed > 30000));
}

QrzUploadBlock? qrzSyncBlock(LogbookUploadStatus? status) => switch (status) {
  LogbookUploadStatus.succeeded => QrzUploadBlock.alreadyUploaded,
  LogbookUploadStatus.stale => QrzUploadBlock.locallyModified,
  LogbookUploadStatus.pending => QrzUploadBlock.unknown,
  LogbookUploadStatus.failed || null => null,
};

bool isQrzDuplicateRejection(String reason) {
  var text = reason.toLowerCase();
  try {
    text = Uri.decodeQueryComponent(text);
  } on FormatException {
    // A malformed escape is possible in the older plain-text responses.
  } on ArgumentError {
    // Keep the original text when the query encoding is invalid.
  }
  return text.contains('duplicate') ||
      text.contains('already exists') ||
      text.contains('already in');
}

class QrzUploadCandidate {
  const QrzUploadCandidate(this.qso, this.sync, {this.unavailable});

  final QsoDraft qso;
  final LogbookUploadEntry? sync;
  final QrzUploadBlock? unavailable;

  QrzUploadBlock? get block =>
      unavailable ??
      qrzSyncBlock(sync?.status) ??
      qrzFieldBlock(qso) ??
      (qso.id == null ? QrzUploadBlock.removed : null);
}
