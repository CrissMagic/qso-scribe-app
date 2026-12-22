import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../domain/app_models.dart';
import '../domain/qso_activation.dart';
import '../domain/qso_geography.dart';
import '../domain/qso_radio.dart';
import '../domain/qso_satellite.dart';

export '../domain/qso_radio.dart' show adifBandForFrequency, effectiveAdifBand;

String toAdifRecord(
  QsoDraft qso, {
  bool includeMapDetails = false,
  bool inferBand = false,
}) {
  final dateTime = qso.dateTime.value;
  final details = qso.mapDetails;
  final activityExport = includeMapDetails && _hasFieldTemplate(qso);
  final satellite = qso.satellite;
  final (mode, submode) = _recordMode(qso, standard: activityExport);
  final band = inferBand || activityExport
      ? effectiveAdifBand(qso)
      : qso.band.value;
  return [
    _field('CALL', qso.callsign.value),
    if (dateTime != null) _field('QSO_DATE', _date(dateTime)),
    if (dateTime != null)
      _field(
        'TIME_ON',
        _time(dateTime, qso.adifDetails?.minutePrecision == true),
      ),
    if (satellite == null || band.isNotEmpty) _field('BAND', band),
    if (inferBand && qso.band.value.trim().isEmpty && band.isNotEmpty)
      _field('APP_QSOSCRIBE_BAND_SOURCE', 'FREQ'),
    if (satellite == null || qso.frequency.value.isNotEmpty)
      _field('FREQ', qso.frequency.value),
    if (satellite == null || mode.isNotEmpty) _field('MODE', mode),
    if (submode != null) _field('SUBMODE', submode),
    if (satellite != null) ...[
      _field('PROP_MODE', 'SAT'),
      if (satellite.name.isNotEmpty) _field('SAT_NAME', satellite.name),
      if (satellite.bandCode.isNotEmpty) _field('SAT_MODE', satellite.bandCode),
      if (satellite.downlink.effectiveBand.isNotEmpty)
        _field('BAND_RX', satellite.downlink.effectiveBand),
      if (satellite.downlink.frequency.isNotEmpty)
        _field('FREQ_RX', satellite.downlink.frequency),
      if (satellite.downlink.mode.isNotEmpty)
        _field('APP_QSOSCRIBE_MODE_RX', satellite.downlink.mode),
      if (satellite.downlink.submode.isNotEmpty)
        _field('APP_QSOSCRIBE_SUBMODE_RX', satellite.downlink.submode),
    ],
    _field('RST_SENT', qso.sentRst.value),
    _field('RST_RCVD', qso.receivedRst.value),
    if (qso.name?.value.isNotEmpty ?? false) _field('NAME', qso.name!.value),
    if (qso.qth?.value.isNotEmpty ?? false) _field('QTH', qso.qth!.value),
    if (qso.notes?.value.isNotEmpty ?? false)
      _field('COMMENT', qso.notes!.value),
    if (!qso.vrn76Audio && (qso.rig?.value.isNotEmpty ?? false))
      _field('MY_RIG', qso.rig!.value),
    if (qso.adifDetails?.contactRig ?? (qso.vrn76Audio ? qso.rig?.value : null)
        case final rig? when rig.trim().isNotEmpty)
      _field('RIG', rig),
    if (includeMapDetails) ...[
      if ((details.stationCallsign ?? qso.adifDetails?.stationCallsign)
          case final callsign?)
        _field('STATION_CALLSIGN', callsign),
      ..._locationFields('', qso.mapDetails.contact),
      ..._locationFields(
        'MY_',
        qso.mapDetails.origin ?? QsoMapLocation.parse(qso.stationLocation),
      ),
      if (qso.mapDetails.dxcc case final dxcc?) _field('DXCC', '$dxcc'),
      ..._potaFields(details.pota, own: true),
      ..._potaFields(details.contactPota, own: false),
      if (details.sota case final sota?) _field('MY_SOTA_REF', sota),
      if (details.contactSota case final sota?) _field('SOTA_REF', sota),
      if (details.activationNumber case final number?)
        _field('APP_QSOSCRIBE_ACTIVATION_NUMBER', number),
      if (details.fieldProgram case final program?)
        _field('APP_QSOSCRIBE_FIELD_PROGRAM', program.label),
      if (qso.mapDetails.activity case final activity?)
        _field('APP_QSOSCRIBE_ACTIVITY', activity),
    ],
    '<EOR>',
  ].join(' ');
}

bool _hasFieldTemplate(QsoDraft qso) =>
    qso.mapDetails.hasPota ||
    qso.mapDetails.hasSota ||
    qso.mapDetails.fieldProgram != null;

(String, String?) _recordMode(QsoDraft qso, {required bool standard}) {
  final mode = qso.mode.value;
  final submode = qso.radioSubmode;
  if (!standard && qso.satellite == null) return (mode, submode);
  final normalized = mode.trim().toUpperCase();
  return switch (normalized) {
    'USB' || 'LSB' => ('SSB', normalized),
    'FT4' || 'MFSK16' => ('MFSK', normalized),
    'PSK31' => ('PSK', 'PSK31'),
    'DV' => ('DIGITALVOICE', submode),
    _ => (normalized, submode),
  };
}

Iterable<String> _potaFields(String? value, {required bool own}) sync* {
  if (value == null) return;
  final prefix = own ? 'MY_' : '';
  yield _field('${prefix}POTA_REF', value);
  final program = FieldProgram.pota;
  if (value.isEmpty || !program.acceptsReference(value)) return;
  // The POTA uploader uses one park per legacy field.
  final primary = program.normalizeReference(value).split(',').first.split('@');
  yield _field('${prefix}SIG', program.label);
  yield _field('${prefix}SIG_INFO', primary.first);
  if (own && primary.length == 2) {
    final [country, region] = primary.last.split('-');
    if (country == 'US' || country == 'CA') yield _field('MY_STATE', region);
  }
}

Iterable<String> _locationFields(
  String prefix,
  QsoMapLocation? location,
) sync* {
  if (location == null) return;
  yield _field('${prefix}GRIDSQUARE', location.locator ?? location.grid);
  if (location.coordinates case final point?) {
    yield _field('${prefix}LAT', _adifAngle(point.latitude, 'N', 'S'));
    yield _field('${prefix}LON', _adifAngle(point.longitude, 'E', 'W'));
  }
}

String _adifAngle(double value, String positive, String negative) {
  final thousandths = (value.abs() * 60000).round();
  final degrees = '${thousandths ~/ 60000}'.padLeft(3, '0');
  final minutes = ((thousandths % 60000) / 1000)
      .toStringAsFixed(3)
      .padLeft(6, '0');
  return '${value.isNegative ? negative : positive}$degrees $minutes';
}

final _adifLocation = RegExp(r'^([NSEW])([0-9]{3}) +([0-9]{2}\.[0-9]{3})$');

double? _decodeAngle(String raw, String positive, String negative) {
  final parts = _adifLocation.firstMatch(raw.toUpperCase());
  if (parts == null || (parts[1] != positive && parts[1] != negative)) {
    return null;
  }
  final minutes = double.parse(parts[3]!);
  if (minutes >= 60) return null;
  final degrees = int.parse(parts[2]!) + minutes / 60;
  return parts[1] == negative ? -degrees : degrees;
}

QsoMapLocation? _readLocation(Map<String, String> fields, String prefix) {
  final locator = normalizeGrid(fields['${prefix}GRIDSQUARE']);
  final point = GeoPoint.validated(
    _decodeAngle(fields['${prefix}LAT'] ?? '', 'N', 'S'),
    _decodeAngle(fields['${prefix}LON'] ?? '', 'E', 'W'),
  );
  return point == null && locator == null
      ? null
      : QsoMapLocation(
          coordinates: point,
          locator: locator,
          source: QsoLocationSource.adif,
        );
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
  String? optionalText(String name) {
    final value = read(name).trim();
    return value.isEmpty ? null : value;
  }

  String? reference(FieldProgram program, String tag, {String? legacy}) {
    final value = optionalText(tag) ?? legacy;
    return value == null ? null : program.normalizeReference(value);
  }

  String? legacyPota(String prefix) {
    final group = optionalText('${prefix}SIG')?.toUpperCase();
    final info = optionalText('${prefix}SIG_INFO');
    if (info == null || !FieldProgram.pota.acceptsReference(info)) return null;
    if (group == 'POTA') return info;
    // The uploader also documents logs that omit the program tag.
    if (group == null && !info.toUpperCase().split('-').first.endsWith('FF')) {
      return info;
    }
    return null;
  }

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
  final propagation = read('PROP_MODE').toUpperCase();
  final satelliteName = read('SAT_NAME');
  final satelliteBandCode = read('SAT_MODE');
  final isSatellite =
      propagation == 'SAT' ||
      (propagation.isEmpty &&
          (satelliteName.isNotEmpty || satelliteBandCode.isNotEmpty));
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
      (inferredBand != null || isEnumeratedAdifBand(band))) {
    return invalid(AdifProblem.bandFrequencyMismatch);
  }
  if (!isSatellite && band.isEmpty && frequency.isEmpty) {
    return invalid(AdifProblem.missingBandOrFrequency);
  }
  final mode = read('MODE').toUpperCase();
  final submode = read('SUBMODE').toUpperCase();
  if ((!isSatellite || mode.isNotEmpty) && !_mode.hasMatch(mode) ||
      (submode.isNotEmpty && !_mode.hasMatch(submode))) {
    return invalid(AdifProblem.invalidMode);
  }

  SatelliteContact? satellite;
  if (isSatellite) {
    final receiveBand = read('BAND_RX').toLowerCase();
    final receiveFrequency = canonicalAdifFrequency(read('FREQ_RX'));
    final receiveMode = read('APP_QSOSCRIBE_MODE_RX').toUpperCase();
    final receiveSubmode = read('APP_QSOSCRIBE_SUBMODE_RX').toUpperCase();
    if (receiveBand.isNotEmpty && !_band.hasMatch(receiveBand)) {
      return invalid(AdifProblem.invalidBand);
    }
    if (!SatelliteLink.acceptsFrequency(receiveFrequency)) {
      return invalid(AdifProblem.invalidFrequency);
    }
    final receiveInferred = adifBandForFrequency(
      double.tryParse(receiveFrequency) ?? 0,
    );
    if (receiveBand.isNotEmpty &&
        receiveFrequency.isNotEmpty &&
        receiveBand != receiveInferred &&
        (receiveInferred != null || isEnumeratedAdifBand(receiveBand))) {
      return invalid(AdifProblem.bandFrequencyMismatch);
    }
    if ((receiveMode.isNotEmpty &&
            !SatelliteLink.modePattern.hasMatch(receiveMode)) ||
        (receiveSubmode.isNotEmpty &&
            !SatelliteLink.modePattern.hasMatch(receiveSubmode))) {
      return invalid(AdifProblem.invalidMode);
    }
    satellite = SatelliteContact(
      name: satelliteName,
      bandCode: satelliteBandCode,
      uplink: SatelliteLink(
        band: band.isEmpty ? inferredBand ?? '' : band,
        frequency: frequency,
        mode: mode,
        submode: submode,
      ),
      downlink: SatelliteLink(
        band: receiveBand.isEmpty ? receiveInferred ?? '' : receiveBand,
        frequency: receiveFrequency,
        mode: receiveMode,
        submode: receiveSubmode,
      ),
    );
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
    satellite: satellite,
    mapDetails: QsoMapDetails(
      contact: _readLocation(fields, ''),
      origin: _readLocation(fields, 'MY_'),
      dxcc: switch (int.tryParse(read('DXCC'))) {
        final value? when value >= 0 && value <= 999 => value,
        _ => null,
      },
      pota: reference(
        FieldProgram.pota,
        'MY_POTA_REF',
        legacy: legacyPota('MY_'),
      ),
      contactPota: reference(
        FieldProgram.pota,
        'POTA_REF',
        legacy: legacyPota(''),
      ),
      sota: reference(FieldProgram.sota, 'MY_SOTA_REF'),
      contactSota: reference(FieldProgram.sota, 'SOTA_REF'),
      activity: optionalText('APP_QSOSCRIBE_ACTIVITY'),
      activationNumber: optionalText('APP_QSOSCRIBE_ACTIVATION_NUMBER'),
      fieldProgram:
          FieldProgram.values.asNameMap()[optionalText(
            'APP_QSOSCRIBE_FIELD_PROGRAM',
          )?.toLowerCase()],
    ),
    status: sent.isEmpty || received.isEmpty
        ? LogStatus.needsReview
        : LogStatus.confirmed,
    adifDetails: AdifDetails(
      sourceFingerprint: '',
      minutePrecision: time.length == 4,
      submode: submode.isEmpty ? null : submode,
      contactRig: optional(['RIG_INTL', 'RIG'])?.value,
      stationCallsign: _readStationCallsign(read('STATION_CALLSIGN')),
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
        stationCallsign: qso.adifDetails!.stationCallsign,
      ),
    ),
  );
}

String? _readStationCallsign(String value) {
  final call = value.toUpperCase();
  return _callsign.hasMatch(call) ? call : null;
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

String adifFingerprint(QsoDraft qso) {
  final time = qso.dateTime.value;
  final minutePrecision = qso.adifDetails?.minutePrecision == true;
  final (mode, submode) = _recordMode(qso, standard: _hasFieldTemplate(qso));
  final details = qso.mapDetails;
  String parks(String? value) {
    if (value == null) return '';
    final ids =
        FieldProgram.pota.normalizeReference(value).split(',').toSet().toList()
          ..sort();
    return ids.join(',');
  }

  final values = [
    qso.callsign.value.trim().toUpperCase(),
    if (time != null) ...[_date(time), _time(time, minutePrecision)],
    effectiveAdifBand(qso),
    canonicalAdifFrequency(qso.frequency.value),
    mode.trim().toUpperCase(),
    submode ?? '',
    qso.sentRst.value.trim(),
    qso.receivedRst.value.trim(),
    qso.name?.value.trim() ?? '',
    qso.qth?.value.trim() ?? '',
    qso.notes?.value.trim() ?? '',
    qso.rig?.value.trim() ?? '',
    qso.adifDetails?.contactRig ?? '',
    if (qso.satellite case final satellite?) ...[
      'SAT',
      satellite.name.toUpperCase(),
      satellite.bandCode.toUpperCase(),
      satellite.downlink.effectiveBand,
      canonicalAdifFrequency(satellite.downlink.frequency),
      satellite.downlink.mode.toUpperCase(),
      satellite.downlink.submode.toUpperCase(),
    ],
    if (details.hasPota || details.hasSota) ...[
      parks(details.pota),
      parks(details.contactPota),
      FieldProgram.sota.normalizeReference(details.sota ?? ''),
      FieldProgram.sota.normalizeReference(details.contactSota ?? ''),
    ],
  ];
  return sha256.convert(utf8.encode(jsonEncode(values))).toString();
}
