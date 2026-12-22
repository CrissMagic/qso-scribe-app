import 'app_models.dart';
import 'qso_contest.dart';
import 'qso_radio.dart';

enum CabrilloIssue {
  pendingReview,
  callsign,
  dateTime,
  frequency,
  mode,
  sentReport,
  receivedReport,
  sentSerial,
  receivedSerial,
}

String? wpxBand(QsoDraft qso) {
  final stated = qso.band.value.trim().toLowerCase();
  final frequency = qso.frequency.value.trim();
  if (frequency.isEmpty) return wpxBands.containsKey(stated) ? stated : null;
  final mhz = double.tryParse(frequency);
  if (mhz == null || !mhz.isFinite) return null;
  final band = adifBandForFrequency(mhz);
  return wpxBands.containsKey(band) && (stated.isEmpty || stated == band)
      ? band
      : null;
}

String? _dupeKey(QsoDraft row) {
  final call = row.callsign.value.trim().toUpperCase();
  final band = wpxBand(row);
  return band == null || !WpxContest.validCall(call) ? null : '$call $band';
}

List<QsoDraft> wpxDuplicates(QsoDraft current, Iterable<QsoDraft> records) {
  final session = current.stationSessionId;
  final key = _dupeKey(current);
  if (session == null || key == null || current.contestExchange == null) {
    return [];
  }
  return records
      .where(
        (record) =>
            record.id != current.id &&
            record.stationSessionId == session &&
            record.contestExchange != null &&
            _dupeKey(record) == key,
      )
      .toList();
}

Set<String> wpxDuplicateIds(Iterable<QsoDraft> records) {
  final byContact = <(String, String), List<String>>{};
  for (final record in records) {
    final key = _dupeKey(record);
    final id = record.id;
    final session = record.stationSessionId;
    if (id != null &&
        session != null &&
        key != null &&
        record.contestExchange != null) {
      (byContact[(session, key)] ??= []).add(id);
    }
  }
  return {
    for (final ids in byContact.values)
      if (ids.length > 1) ...ids,
  };
}

List<CabrilloIssue> wpxIssues(
  QsoDraft qso,
  WpxContest contest, {
  bool checkReview = false,
}) {
  final utc = qso.dateTime.value?.toUtc();
  final call = qso.callsign.value.trim().toUpperCase();
  return [
    if (checkReview &&
        qso.status != LogStatus.confirmed &&
        qso.status != LogStatus.exported)
      CabrilloIssue.pendingReview,
    if (!WpxContest.validCall(call) || call == contest.callsign)
      CabrilloIssue.callsign,
    if (utc == null ||
        utc.isBefore(contest.startsAt) ||
        !utc.isBefore(contest.endsAt))
      CabrilloIssue.dateTime,
    if (wpxBand(qso) == null) CabrilloIssue.frequency,
    if (!const {
      'SSB',
      'LSB',
      'USB',
    }.contains(qso.mode.value.trim().toUpperCase()))
      CabrilloIssue.mode,
    if (!validContestReport(qso.sentRst.value.trim())) CabrilloIssue.sentReport,
    if (!validContestReport(qso.receivedRst.value.trim()))
      CabrilloIssue.receivedReport,
    if (!isContestSerial(qso.contestExchange?.sent)) CabrilloIssue.sentSerial,
    if (!isContestSerial(qso.contestExchange?.received))
      CabrilloIssue.receivedSerial,
  ];
}

String writeWpxCabrillo(StationSession session, Iterable<QsoDraft> records) {
  final contest = session.parameters.contest;
  if (contest == null || !contest.isValid || records.isEmpty) {
    throw StateError('contest_export_incomplete');
  }
  final rows = records.toList();
  final serials = <int>{};
  for (final qso in rows) {
    if (qso.stationSessionId != session.id ||
        qso.recordingStatus == RecordingStatus.capturing ||
        wpxIssues(qso, contest, checkReview: true).isNotEmpty ||
        !serials.add(qso.contestExchange!.sent!)) {
      throw StateError('contest_export_incomplete');
    }
  }
  rows.sort((left, right) {
    final time = left.dateTime.value!.compareTo(right.dateTime.value!);
    return time != 0
        ? time
        : left.contestExchange!.sent!.compareTo(right.contestExchange!.sent!);
  });
  return [
    'START-OF-LOG: 3.0',
    'CONTEST: CQ-WPX-SSB',
    'CALLSIGN: ${contest.callsign}',
    'LOCATION: ${contest.location}',
    'CATEGORY-OPERATOR: SINGLE-OP',
    'CATEGORY-ASSISTED: ${contest.assisted ? 'ASSISTED' : 'NON-ASSISTED'}',
    'CATEGORY-BAND: ${contest.categoryBand.toUpperCase()}',
    'CATEGORY-POWER: ${contest.power.name.toUpperCase()}',
    'CATEGORY-MODE: SSB',
    'CATEGORY-TRANSMITTER: ONE',
    'CREATED-BY: QSO Scribe',
    for (final qso in rows) _wpxLine(qso, contest),
    'END-OF-LOG:',
    '',
  ].join('\r\n');
}

String _wpxLine(QsoDraft qso, WpxContest contest) {
  final utc = qso.dateTime.value!.toUtc();
  final date = utc.toIso8601String().substring(0, 10);
  final minutes =
      '${utc.hour.toString().padLeft(2, '0')}${utc.minute.toString().padLeft(2, '0')}';
  final mhz = double.tryParse(qso.frequency.value.trim());
  final khz = mhz == null ? wpxBands[wpxBand(qso)]! : (mhz * 1000).round();
  final exchange = qso.contestExchange!;
  final sent = contestSerialText(exchange.sent!);
  final received = contestSerialText(exchange.received!);
  return 'QSO: ${khz.toString().padLeft(5)} PH $date $minutes '
      '${contest.callsign.padRight(13)} ${qso.sentRst.value.trim().padRight(3)} '
      '${sent.padRight(6)} ${qso.callsign.value.trim().toUpperCase().padRight(13)} '
      '${qso.receivedRst.value.trim().padRight(3)} $received';
}
