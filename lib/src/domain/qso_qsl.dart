import 'app_models.dart';
import 'qrz_upload.dart' show isValidManualCallsign;

enum QslOutgoing { unmarked, pending, sent }

enum QslIncoming { unmarked, pending, received }

typedef QslTracking = ({QslOutgoing outgoing, QslIncoming incoming});

const emptyQslTracking = (
  outgoing: QslOutgoing.unmarked,
  incoming: QslIncoming.unmarked,
);

bool isQslLogConfirmed(QsoDraft log) =>
    log.status == LogStatus.confirmed || log.status == LogStatus.exported;

enum QslField { localCall, contact, utc, frequency, mode, sent, received }

/// The only log fields permitted to enter the card renderer.
typedef QslCardData = ({
  String localCall,
  String contact,
  DateTime utc,
  bool minutePrecision,
  bool satellite,
  String frequency,
  String mode,
  String sent,
  String received,
});

bool isQslLocalCallValid(String value, String contact) =>
    isValidManualCallsign(value) &&
    value.trim().length <= 40 &&
    value.trim().toUpperCase() != contact.trim().toUpperCase();

List<QslField> unresolvedQslFields(QsoDraft log) {
  final call = log.callsign;
  final frequency = log.frequency.value.trim();
  final mhz = double.tryParse(frequency);
  return [
    if (call.needsReview ||
        !isValidManualCallsign(call.value) ||
        call.value.trim().length > 40)
      QslField.contact,
    if (log.dateTime.needsReview || log.dateTime.value == null) QslField.utc,
    if (log.frequency.needsReview ||
        frequency.length > 18 ||
        mhz == null ||
        !mhz.isFinite ||
        mhz <= 0)
      QslField.frequency,
    if (!_fitsCard(log.mode, 14) || _submode(log).length > 14) QslField.mode,
    if (!_fitsCard(log.sentRst, 20)) QslField.sent,
    if (!_fitsCard(log.receivedRst, 20)) QslField.received,
  ];
}

bool _fitsCard(QsoField<String> field, int maxLength) {
  final value = field.value.trim();
  return !field.needsReview &&
      value.isNotEmpty &&
      value.length <= maxLength &&
      !RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(value);
}

QslCardData? qslCardData(QsoDraft log, String localCall) {
  if (!isQslLogConfirmed(log) ||
      unresolvedQslFields(log).isNotEmpty ||
      !isQslLocalCallValid(localCall, log.callsign.value)) {
    return null;
  }
  final mode = log.mode.value.trim();
  final submode = _submode(log);
  return (
    localCall: localCall.trim().toUpperCase(),
    contact: log.callsign.value.trim().toUpperCase(),
    utc: log.dateTime.value!.toUtc(),
    minutePrecision: log.adifDetails?.minutePrecision == true,
    satellite: log.satellite != null,
    frequency: log.frequency.value.trim(),
    mode: submode.isEmpty || submode == mode ? mode : '$mode / $submode',
    sent: log.sentRst.value.trim(),
    received: log.receivedRst.value.trim(),
  );
}

String _submode(QsoDraft log) => (log.radioSubmode ?? '').trim();
