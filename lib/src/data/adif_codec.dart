import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../domain/app_models.dart';

String toAdifRecord(QsoDraft qso) {
  final dateTime = qso.dateTime.value;
  return [
    _field('CALL', qso.callsign.value),
    if (dateTime != null) _field('QSO_DATE', _date(dateTime)),
    if (dateTime != null)
      _field(
        'TIME_ON',
        _time(dateTime, qso.adifDetails?.minutePrecision == true),
      ),
    _field('BAND', qso.band.value),
    _field('FREQ', qso.frequency.value),
    _field('MODE', qso.mode.value),
    if (qso.adifDetails?.submode case final submode?)
      _field('SUBMODE', submode),
    _field('RST_SENT', qso.sentRst.value),
    _field('RST_RCVD', qso.receivedRst.value),
    if (qso.name?.value.isNotEmpty ?? false) _field('NAME', qso.name!.value),
    if (qso.qth?.value.isNotEmpty ?? false) _field('QTH', qso.qth!.value),
    if (qso.notes?.value.isNotEmpty ?? false)
      _field('COMMENT', qso.notes!.value),
    if (qso.rig?.value.isNotEmpty ?? false) _field('MY_RIG', qso.rig!.value),
    if (qso.adifDetails?.contactRig case final rig?) _field('RIG', rig),
    '<EOR>',
  ].join(' ');
}

String _field(String name, String value) => '<$name:${value.length}>$value';

String _date(DateTime value) {
  final utc = value.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}'
      '${utc.month.toString().padLeft(2, '0')}'
      '${utc.day.toString().padLeft(2, '0')}';
}

String _time(DateTime value, bool minutePrecision) {
  final utc = value.toUtc();
  return '${utc.hour.toString().padLeft(2, '0')}'
      '${utc.minute.toString().padLeft(2, '0')}'
      '${minutePrecision ? '' : utc.second.toString().padLeft(2, '0')}';
}

enum AdifProblem {
  malformedField,
  repeatedField,
  missingEndOfRecord,
  invalidCallsign,
  invalidDate,
  invalidTime,
  invalidBand,
  invalidFrequency,
  bandFrequencyMismatch,
  missingBandOrFrequency,
  invalidMode,
}

class AdifRecord {
  const AdifRecord._(this.number, this.callsign, {this.qso, this.problem});

  final int number;
  final String callsign;
  final QsoDraft? qso;
  final AdifProblem? problem;
}

final _tag = RegExp(r'<([^<>]+)>');
final _fieldTag = RegExp(r'^([A-Z][A-Z0-9_]*):([0-9]+)(?::[A-Z])?$');
final _callsign = RegExp(r'^(?=.*[A-Z])(?=.*[0-9])[A-Z0-9]+(?:/[A-Z0-9]+)*$');
final _mode = RegExp(r'^[A-Z0-9][A-Z0-9_+/-]*$');
final _band = RegExp(r'^(?:[0-9]+(?:\.[0-9]+)?(?:m|cm|mm)|submm)$');
final _frequency = RegExp(r'^(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)$');
final _compactDate = RegExp(r'^[0-9]{8}$');
final _compactTime = RegExp(r'^[0-9]{4}(?:[0-9]{2})?$');

/// ADI text. Lengths are read before delimiters so notes can contain tags.
List<AdifRecord> decodeAdif(List<int> bytes) {
  final input = utf8.decode(bytes);
  final records = <AdifRecord>[];
  var cursor = 0;
  var canEndHeader = true;
  while (cursor < input.length) {
    final number = records.length + 1;
    var chunk = _readAdiRecord(
      input,
      cursor,
      number,
      canEndHeader,
      _LengthUnit.character,
    );
    // A legacy length can coincide with a later tag boundary. Retry only
    // this invalid record so earlier records keep their original decoding.
    if (chunk.ambiguous && chunk.record?.problem != null) {
      for (final unit in [_LengthUnit.utf16, _LengthUnit.byte]) {
        final other = _readAdiRecord(input, cursor, number, canEndHeader, unit);
        if (other.record?.qso != null) {
          chunk = other;
          break;
        }
      }
    }
    if (chunk.record case final record?) records.add(record);
    cursor = chunk.end;
    canEndHeader = false;
  }
  return records;
}

enum _LengthUnit { character, utf16, byte }

({AdifRecord? record, int end, bool ambiguous}) _readAdiRecord(
  String input,
  int start,
  int number,
  bool canEndHeader,
  _LengthUnit unit,
) {
  final fields = <String, String>{};
  AdifProblem? problem;
  var ambiguous = false;
  var cursor = start;
  while (true) {
    final open = input.indexOf('<', cursor);
    if (open == -1) break;
    final tag = _tag.matchAsPrefix(input, open);
    if (tag == null) {
      problem ??= AdifProblem.malformedField;
      cursor = open + 1;
      continue;
    }
    final specifier = tag[1]!.trim().toUpperCase();
    cursor = tag.end;
    if (specifier == 'EOH' && canEndHeader) {
      return (record: null, end: cursor, ambiguous: false);
    }
    if (specifier == 'EOR') {
      return (
        record: _decodeFields(number, fields, problem),
        end: cursor,
        ambiguous: ambiguous,
      );
    }
    final field = _fieldTag.firstMatch(specifier);
    if (field == null) {
      problem ??= AdifProblem.malformedField;
      continue;
    }
    final name = field[1]!;
    if (name == 'CALL' || name == 'QSO_DATE' || name == 'TIME_ON') {
      canEndHeader = false;
    }
    final length = int.tryParse(field[2]!);
    final (end, hasAlternatives) = length == null
        ? (null, false)
        : _findValueEnd(input, cursor, length, unit);
    ambiguous |= hasAlternatives;
    if (end == null) {
      problem ??= AdifProblem.malformedField;
      continue;
    }
    if (fields.containsKey(name)) problem ??= AdifProblem.repeatedField;
    fields[name] = input.substring(cursor, end).trim();
    cursor = end;
  }
  final record = fields.isEmpty && problem == null
      ? null
      : _decodeFields(
          number,
          fields,
          problem ?? AdifProblem.missingEndOfRecord,
        );
  return (record: record, end: input.length, ambiguous: ambiguous);
}

(int?, bool) _findValueEnd(
  String text,
  int start,
  int length,
  _LengthUnit unit,
) {
  if (length > (text.length - start) * 4) {
    return (null, false);
  }
  bool atBoundary(int index) {
    while (index < text.length && text.codeUnitAt(index) <= 32) {
      index++;
    }
    return index == text.length || text.codeUnitAt(index) == 60;
  }

  // ASCII has identical lengths in all supported conventions.
  var offset = start;
  var points = 0;
  var bytes = 0;
  int? utf16End;
  int? byteEnd;
  while (offset < text.length && points < length) {
    final unit = text.codeUnitAt(offset++);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      offset++;
      bytes += 4;
    } else {
      bytes += unit < 0x80 ? 1 : (unit < 0x800 ? 2 : 3);
    }
    points++;
    if (offset - start == length) utf16End = offset;
    if (bytes == length) byteEnd = offset;
  }
  final characterEnd = points == length ? offset : null;
  final preferred = switch (unit) {
    _LengthUnit.character => characterEnd,
    _LengthUnit.utf16 => utf16End,
    _LengthUnit.byte => byteEnd,
  };
  final ends = {
    for (final end in [preferred, characterEnd, utf16End, byteEnd])
      if (end != null && atBoundary(end)) end,
  };
  return (ends.firstOrNull, ends.length > 1);
}

AdifRecord _decodeFields(
  int number,
  Map<String, String> fields,
  AdifProblem? problem,
) {
  String read(String name) => fields[name] ?? '';
  final call = read('CALL').toUpperCase();
  AdifRecord invalid(AdifProblem reason) =>
      AdifRecord._(number, call, problem: reason);
  if (problem != null) return invalid(problem);
  if (!_callsign.hasMatch(call)) return invalid(AdifProblem.invalidCallsign);

  final date = read('QSO_DATE');
  if (!_compactDate.hasMatch(date) || date.startsWith('0000')) {
    return invalid(AdifProblem.invalidDate);
  }
  final day = DateTime.parse('${date}T000000Z');
  if (_date(day) != date) return invalid(AdifProblem.invalidDate);
  final time = read('TIME_ON');
  if (!_compactTime.hasMatch(time)) return invalid(AdifProblem.invalidTime);
  final hours = int.parse(time.substring(0, 2));
  final minutes = int.parse(time.substring(2, 4));
  final seconds = time.length == 6 ? int.parse(time.substring(4)) : 0;
  if (hours > 23 || minutes > 59 || seconds > 59) {
    return invalid(AdifProblem.invalidTime);
  }

  final band = read('BAND').toLowerCase();
  if (band.isNotEmpty && !_band.hasMatch(band)) {
    return invalid(AdifProblem.invalidBand);
  }
  final frequency = canonicalAdifFrequency(read('FREQ'));
  final mhz = double.tryParse(frequency);
  if (frequency.isNotEmpty &&
      (!_frequency.hasMatch(frequency) ||
          mhz == null ||
          !mhz.isFinite ||
          mhz <= 0)) {
    return invalid(AdifProblem.invalidFrequency);
  }
  final inferredBand = mhz == null ? null : adifBandForFrequency(mhz);
  if (band.isNotEmpty &&
      mhz != null &&
      band != inferredBand &&
      (inferredBand != null || _adifBands.any((range) => range.$3 == band))) {
    return invalid(AdifProblem.bandFrequencyMismatch);
  }
  if (band.isEmpty && frequency.isEmpty) {
    return invalid(AdifProblem.missingBandOrFrequency);
  }
  final mode = read('MODE').toUpperCase();
  final submode = read('SUBMODE').toUpperCase();
  if (!_mode.hasMatch(mode) ||
      (submode.isNotEmpty && !_mode.hasMatch(submode))) {
    return invalid(AdifProblem.invalidMode);
  }

  QsoField<String> field(String value) =>
      QsoField(value: value, reviewed: true);
  QsoField<String>? optional(List<String> names) {
    for (final name in names) {
      if (read(name).isNotEmpty) return field(read(name));
    }
    return null;
  }

  final sent = read('RST_SENT');
  final received = read('RST_RCVD');
  final qso = QsoDraft(
    callsign: field(call),
    dateTime: QsoField(
      value: day.add(
        Duration(hours: hours, minutes: minutes, seconds: seconds),
      ),
      reviewed: true,
    ),
    band: field(band.isEmpty ? inferredBand ?? '' : band),
    frequency: field(frequency),
    mode: field(mode),
    sentRst: field(sent),
    receivedRst: field(received),
    name: optional(['NAME_INTL', 'NAME']),
    qth: optional(['QTH_INTL', 'QTH']),
    notes: optional(['COMMENT_INTL', 'COMMENT', 'NOTES_INTL', 'NOTES']),
    rig: optional(['MY_RIG_INTL', 'MY_RIG']),
    status: sent.isEmpty || received.isEmpty
        ? LogStatus.needsReview
        : LogStatus.confirmed,
    adifDetails: AdifDetails(
      sourceFingerprint: '',
      minutePrecision: time.length == 4,
      submode: submode.isEmpty ? null : submode,
      contactRig: optional(['RIG_INTL', 'RIG'])?.value,
    ),
  );
  return AdifRecord._(
    number,
    call,
    qso: qso.copyWith(
      adifDetails: AdifDetails(
        sourceFingerprint: adifFingerprint(qso),
        minutePrecision: qso.adifDetails!.minutePrecision,
        submode: qso.adifDetails!.submode,
        contactRig: qso.adifDetails!.contactRig,
      ),
    ),
  );
}

String canonicalAdifFrequency(String value) {
  final trimmed = value.trim();
  if (!_frequency.hasMatch(trimmed)) return trimmed;
  final parts = trimmed.split('.');
  final integer = parts.first.replaceFirst(RegExp(r'^0+'), '');
  final fraction = parts.last.replaceFirst(RegExp(r'0+$'), '');
  return '${integer.isEmpty ? '0' : integer}'
      '${parts.length == 2 && fraction.isNotEmpty ? '.$fraction' : ''}';
}

// ADIF 3.1.7 band enumeration, in MHz.
const _adifBands = <(double, double, String)>[
  (0.1357, 0.1378, '2190m'),
  (0.472, 0.479, '630m'),
  (0.501, 0.504, '560m'),
  (1.8, 2.0, '160m'),
  (3.5, 4.0, '80m'),
  (5.06, 5.45, '60m'),
  (7, 7.3, '40m'),
  (10.1, 10.15, '30m'),
  (14, 14.35, '20m'),
  (18.068, 18.168, '17m'),
  (21, 21.45, '15m'),
  (24.89, 24.99, '12m'),
  (28, 29.7, '10m'),
  (40, 45, '8m'),
  (50, 54, '6m'),
  (54.000001, 69.9, '5m'),
  (70, 71, '4m'),
  (144, 148, '2m'),
  (222, 225, '1.25m'),
  (420, 450, '70cm'),
  (902, 928, '33cm'),
  (1240, 1300, '23cm'),
  (2300, 2450, '13cm'),
  (3300, 3500, '9cm'),
  (5650, 5925, '6cm'),
  (10000, 10500, '3cm'),
  (24000, 24250, '1.25cm'),
  (47000, 47200, '6mm'),
  (75500, 81000, '4mm'),
  (119980, 123000, '2.5mm'),
  (134000, 149000, '2mm'),
  (241000, 250000, '1mm'),
  (300000, 7500000, 'submm'),
];

String? adifBandForFrequency(double mhz) {
  for (final (low, high, band) in _adifBands) {
    if (mhz >= low && mhz <= high) return band;
  }
  return null;
}

String adifFingerprint(QsoDraft qso) {
  final time = qso.dateTime.value;
  final minutePrecision = qso.adifDetails?.minutePrecision == true;
  final values = [
    qso.callsign.value.trim().toUpperCase(),
    if (time != null) ...[_date(time), _time(time, minutePrecision)],
    effectiveAdifBand(qso),
    canonicalAdifFrequency(qso.frequency.value),
    qso.mode.value.trim().toUpperCase(),
    qso.adifDetails?.submode ?? '',
    qso.sentRst.value.trim(),
    qso.receivedRst.value.trim(),
    qso.name?.value.trim() ?? '',
    qso.qth?.value.trim() ?? '',
    qso.notes?.value.trim() ?? '',
    qso.rig?.value.trim() ?? '',
    qso.adifDetails?.contactRig ?? '',
  ];
  return sha256.convert(utf8.encode(jsonEncode(values))).toString();
}

String effectiveAdifBand(QsoDraft qso) {
  final band = qso.band.value.trim().toLowerCase();
  if (band.isNotEmpty) return band;
  final mhz = double.tryParse(qso.frequency.value);
  return mhz == null ? '' : adifBandForFrequency(mhz) ?? '';
}
