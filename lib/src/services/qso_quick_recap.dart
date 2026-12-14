import '../domain/app_models.dart';
import '../domain/qso_radio.dart';
import 'qso_processing_service.dart' show callsignsMatch;

/// Reads one operator's recap. A missing or contested reading stays blank.
QsoDraft? parseQuickRecap(
  String text, {
  required DateTime defaultTime,
  String ownCallsign = '',
  QsoDraft? existingDraft,
}) {
  final evidence = _RecapEvidence()..scan(text, ownCallsign);
  if (!evidence.describesContact) return null;

  final callsign = evidence.field(QsoFieldKey.callsign);
  final conflictingStations = callsign.value.isEmpty
      ? callsign.sourceText
      : null;
  final incompatibleBand = evidence.incompatibleBand;
  QsoField<String> field(QsoFieldKey key, [QsoField<String>? existing]) {
    if (existing != null && (existing.userEdited || existing.reviewed)) {
      return existing;
    }
    return evidence.field(
      key,
      conflictingSource:
          conflictingStations ??
          switch (key) {
            QsoFieldKey.band => incompatibleBand?.$1,
            QsoFieldKey.frequency => incompatibleBand?.$2,
            _ => null,
          },
    );
  }

  QsoField<String>? optional(QsoFieldKey key, QsoField<String>? existing) {
    final parsed = field(key, existing);
    return parsed.value.isEmpty &&
            parsed.sourceText == null &&
            !parsed.userEdited
        ? null
        : parsed;
  }

  final previous = existingDraft;
  final qth = optional(QsoFieldKey.qth, previous?.qth);
  final rig = optional(QsoFieldKey.rig, previous?.rig);
  final base =
      previous ??
      QsoDraft(
        callsign: const QsoField(value: ''),
        dateTime: QsoField(value: defaultTime),
        band: const QsoField(value: ''),
        frequency: const QsoField(value: ''),
        mode: const QsoField(value: ''),
        sentRst: const QsoField(value: ''),
        receivedRst: const QsoField(value: ''),
        status: LogStatus.needsReview,
      );
  return base.copyWith(
    callsign: base.callsign.userEdited || base.callsign.reviewed
        ? base.callsign
        : callsign,
    band: field(QsoFieldKey.band, base.band),
    frequency: field(QsoFieldKey.frequency, base.frequency),
    mode: field(QsoFieldKey.mode, base.mode),
    sentRst: field(QsoFieldKey.sentRst, base.sentRst),
    receivedRst: field(QsoFieldKey.receivedRst, base.receivedRst),
    qth: qth,
    clearQth: qth == null,
    rig: rig,
    clearRig: rig == null,
    clearName: !_reviewedByOperator(base.name),
    clearNotes: !_reviewedByOperator(base.notes),
    clearAntenna: !_reviewedByOperator(base.antenna),
    clearPower: !_reviewedByOperator(base.power),
    status: LogStatus.needsReview,
    clearErrorMessage: true,
    clearRecordingStatus: base.rawTranscript?.trim().isNotEmpty ?? false,
  );
}

bool _reviewedByOperator(QsoField<String>? field) =>
    field != null && (field.userEdited || field.reviewed);

RegExp _pattern(String pattern) => RegExp(pattern, caseSensitive: false);

class _RecapEvidence {
  final _values = <QsoFieldKey, Map<String, String>>{};
  bool _explicitContact = false;

  (String, String)? get incompatibleBand {
    final bands = _values[QsoFieldKey.band];
    final frequencies = _values[QsoFieldKey.frequency];
    if (bands == null ||
        bands.length != 1 ||
        frequencies == null ||
        frequencies.length != 1) {
      return null;
    }
    final expected = suggestBandForFrequency(
      double.parse(frequencies.keys.single),
    );
    return expected != null && expected != bands.keys.single
        ? (frequencies.values.single, bands.values.single)
        : null;
  }

  bool get describesContact {
    final hasCallsign = _values.containsKey(QsoFieldKey.callsign);
    final hasFrequency = _values.containsKey(QsoFieldKey.frequency);
    final hasReport =
        _values.containsKey(QsoFieldKey.sentRst) ||
        _values.containsKey(QsoFieldKey.receivedRst);
    return (hasCallsign && (_explicitContact || hasReport || hasFrequency)) ||
        (hasReport && (hasFrequency || _values.containsKey(QsoFieldKey.band)));
  }

  void scan(String text, String ownCallsign) {
    final declaredOwn = <String>{ownCallsign};
    final clauses = <String>[];
    final turns = text
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trimLeft())
        .where((line) => !_nonOperatorTranscript.hasMatch(line))
        .expand(
          (line) => line
              .replaceFirst(_operatorTranscriptTag, '')
              .split(RegExp(r'[。！？!?；;]+|\.(?=\s|$)')),
        );
    for (final turn in turns) {
      for (final part in turn.split(RegExp(r'[,，]+'))) {
        final clause = _halfwidth(part).trim();
        if (clause.isEmpty) continue;
        if (_interruption.hasMatch(clause)) break;
        if (_nonContact.hasMatch(clause)) continue;
        if (_own.firstMatch(clause) case final self?) {
          if (_readCallsign(clause.substring(self.end)) case (final call, _)) {
            declaredOwn.add(call);
          }
        } else {
          clauses.add(clause);
        }
      }
    }
    for (final clause in clauses) {
      _scanCallsigns(clause, declaredOwn);
      var radio = clause;
      for (final match in _frequency.allMatches(clause)) {
        final unit = match.group(4);
        if (match.group(1) == null && unit == null) continue;
        for (final number in [match.group(2)!, ?match.group(3)]) {
          final value = _readFrequency(number, unit);
          if (value != null) {
            _add(QsoFieldKey.frequency, value, match.group(0)!);
          }
        }
        radio = clause.substring(match.end).trim();
      }
      if (_radio.firstMatch(radio) case final radioMatch?) {
        final source = radioMatch.group(0)!;
        for (final match in _radioValue.allMatches(source)) {
          final value = match.group(0)!;
          final isBand = RegExp(r'^\d').hasMatch(value);
          _add(
            isBand ? QsoFieldKey.band : QsoFieldKey.mode,
            isBand ? value.toLowerCase() : value.toUpperCase(),
            source,
          );
        }
      }
      _scanReports(clause, QsoFieldKey.sentRst, _sentBefore, _sentAfter);
      _scanReports(
        clause,
        QsoFieldKey.receivedRst,
        _receivedBefore,
        _receivedAfter,
      );
      for (final (key, pattern) in [
        (QsoFieldKey.qth, _qth),
        (QsoFieldKey.rig, _rig),
      ]) {
        if (pattern.firstMatch(clause) case final match?) {
          _add(key, match.group(1)!.trim(), clause);
        }
      }
    }
  }

  void _scanCallsigns(String clause, Set<String> own) {
    final marker = _contact.firstMatch(clause);
    final content = clause.substring(marker?.end ?? 0);
    final first = _readCallsign(content);
    if (first == null) return;
    final tail = content.substring(first.$2).trim();
    final alternative = _alternative.firstMatch(tail);
    final alternativeCall = alternative == null
        ? null
        : _readCallsign(tail.substring(alternative.end));
    final frequency = _frequency.matchAsPrefix(tail);
    final hasFrequency = frequency?.group(4) != null;
    // A call in ordinary prose needs a contact cue or an entire call clause.
    if (tail.isNotEmpty &&
        alternativeCall == null &&
        !hasFrequency &&
        (marker == null || !_contactTail.hasMatch(tail))) {
      return;
    }
    var added = false;
    void addCall(String call) {
      if (own.any((ownCall) => callsignsMatch(call, ownCall))) return;
      _add(QsoFieldKey.callsign, call, clause);
      added = true;
    }

    addCall(first.$1);
    if (alternativeCall case (final call, _)) {
      addCall(call);
    }
    if (added &&
        marker != null &&
        (!_companion.hasMatch(marker.group(0)!) ||
            _contactVerb.hasMatch(tail))) {
      _explicitContact = true;
    }
  }

  void _scanReports(
    String clause,
    QsoFieldKey key,
    RegExp before,
    RegExp after,
  ) {
    for (final match in [
      ...before.allMatches(clause),
      ...after.allMatches(clause),
    ]) {
      for (final raw in [
        match.group(1)!,
        if (match.groupCount == 2) ?match.group(2),
      ]) {
        final number = _readNumber(raw);
        if (number != null && _rst.hasMatch(number)) {
          _add(key, number, match.group(0)!);
        }
      }
    }
  }

  void _add(QsoFieldKey key, String value, String source) {
    if (value.isEmpty) return;
    (_values[key] ??= {})[value] = source.length > 160
        ? '${source.substring(0, 160)}…'
        : source;
  }

  QsoField<String> field(QsoFieldKey key, {String? conflictingSource}) {
    final values = _values[key];
    if (values == null) return const QsoField(value: '');
    if (values.length == 1 && conflictingSource == null) {
      return QsoField(value: values.keys.single);
    }
    final sources = {?conflictingSource, ...values.values};
    return QsoField(value: '', confidence: 0.5, sourceText: sources.join('\n'));
  }
}

// Live transcripts prefix each stable line with its speaker for structuring.
// Only the operator's perspective can supply the recap's sent/received roles.
final _nonOperatorTranscript = RegExp(r'^\[(?:对方|我方资料)\]');
final _operatorTranscriptTag = RegExp(r'^\[(?:我方|待确认)\]\s*');

final _own = _pattern(
  r"^(?:我的呼号(?:是)?|我方呼号(?:是)?|我是|本台(?:呼号)?|this is\b|my call(?:sign)?(?: is)?\b)\s*[:：]?\s*",
);
final _contact = _pattern(
  r'^(?:(?:刚才|刚刚|刚)\s*)?(?:(?:我\s*)?(?:和|跟|与)|(?:对方|他)(?:的)?呼号(?:是)?|对方(?:是)?|通联(?:了|到)?|(?:I\s+)?(?:worked|contacted)\b|other (?:station|call(?:sign)?)(?: is)?\b)\s*[:：]?\s*',
);
final _companion = RegExp(r'[和跟与][\s:：]*$');
final _contactVerb = RegExp(r'^(?:通联|完成通联|做了(?:一个)?通联)');
final _contactTail = _pattern(
  r'^(?:通联|完成通联|做了(?:一个)?通联|在\s*\d|频率|用(?:了)?\s*(?:USB|LSB|SSB|CW|FM|AM)\b|on\s+\d|at\s+\d|(?:sent|received)\b|(?:我给|我收|他给我))',
);
final _nonContact = _pattern(
  r"(?:没有通联|没通联|没联系上|未通联|尝试呼叫|准备通联|计划和|想和|(?:did not|didn't|will|might|tried to|plan to|could not)\s+(?:contact|work)\b)",
);
final _interruption = _pattern(
  r'^(?:\[\s*(?:插话|第三台|interruption|third station)\s*\]|(?:另(?:一台|一站)|第三(?:台|站)|插话|有人插话|interruption\b|third station\b|another station\b))',
);
final _alternative = _pattern(r'^(?:还是|或者?|/\s+|or\b|and\b|和|及|、)\s*');

const _callFormat = r'(?:[A-Z]{1,2}|[0-9][A-Z]{1,2})[0-9][A-Z]{1,4}';
final _call = _pattern(
  '^((?:[A-Z0-9]{1,4}/)?$_callFormat(?:/[A-Z0-9]{1,4})?)(?![A-Z0-9/])',
);
final _callComplete = _pattern('^$_callFormat\$');
final _callTokens = _pattern(r'[a-z]+(?:-ray)?|\d|[零〇一幺二两三四五六七八九]');

(String, int)? _readCallsign(String text) {
  if (_call.firstMatch(text) case final match?) {
    return (match.group(1)!.toUpperCase(), match.end);
  }
  final buffer = StringBuffer();
  var end = 0;
  for (final token in _callTokens.allMatches(text)) {
    if (text.substring(end, token.start).trim().isNotEmpty) break;
    final word = token.group(0)!.toLowerCase();
    final char =
        _phonetics[word] ??
        _digits[word] ??
        (word.length == 1 ? word.toUpperCase() : null);
    if (char == null) break;
    buffer.write(char);
    end = token.end;
  }
  final value = buffer.toString();
  return _callComplete.hasMatch(value) ? (value, end) : null;
}

const _digit =
    r'(?:[0-9零〇洞一幺二两三四五六七八九拐勾十百千]|\b(?:zero|one|two|three|four|five|six|seven|eight|nine|niner)\b|NN\b)';
const _digitsRun = '$_digit(?:[ \\t]*$_digit){0,11}';
const _decimal = r'(?:\.|点|\bpoint\b|\bdot\b)';
const _number = '$_digitsRun(?:\\s*$_decimal\\s*$_digitsRun)?';
const _or = r'\s*(?:或者?|还是|\bor\b|/)\s*';
final _frequency = _pattern(
  '(?<![a-z0-9.])(?:(频率|频点|frequency\\b)\\s*[:：]?\\s*)?'
  '($_number)(?:$_or($_number))?\\s*'
  r'(MHz\b|kHz\b|GHz\b|兆赫(?:兹)?|千赫(?:兹)?|吉赫(?:兹)?)?(?![a-z0-9.])',
);
const _report = '($_digitsRun)(?![a-z0-9]|\\.[0-9]|\\s*(?:元|块|岁|瓦|件|个|分钟|秒|米))';
const _reportWithAlternative = '$_report(?:$_or$_report)?';
final _sentBefore = _pattern(
  r'(?:我\s*(?:给他|给你|给对方|给|发给对方|发给他|发送|发)|发给对方|发送(?:\s*RST)?|^发(?:\s*RST)?|给对方|\b(?:i\s+)?(?:sent|gave)(?:\s+(?:him|them|rst))?\b|\btx(?:\s+rst)?\b)\s*[:：]?\s*'
  '$_reportWithAlternative',
);
final _receivedBefore = _pattern(
  r'(?:对方\s*给我|他\s*给我|给我|我\s*收(?:到)?|接收(?:\s*RST)?|收(?:到)?|\b(?:i\s+)?(?:received|got)(?:\s+rst)?\b|\brx(?:\s+rst)?\b|\b(?:he|she|they)\s+gave\s+me\b)\s*[:：]?\s*'
  '$_reportWithAlternative',
);
final _sentAfter = _pattern(
  '^$_report\\s*'
  r'(?:我发|我给(?:对方|他)?|发送|给对方|(?:sent|tx)\b)$',
);
final _receivedAfter = _pattern(
  '^$_report\\s*'
  r'(?:我收(?:到)?|接收|收到|对方给我|(?:received|rx)\b)$',
);
final _rst = RegExp(r'^[1-5][1-9][1-9]?$');

const _radioToken =
    r'(?:160m|80m|60m|40m|30m|20m|17m|15m|12m|10m|6m|4m|2m|70cm|SSB|USB|LSB|CW|FM|AM|FT8|FT4|RTTY|DIGI)\b';
final _radioValue = _pattern(_radioToken);
final _radio = _pattern(
  r'^(?:(?:模式|波段|mode\b|band\b)\s*[:：]?\s*)?'
  '$_radioToken(?:(?:$_or|\\s+)$_radioToken)*'
  r'(?=[. ]*$|\s*(?:我给|我发|我收|他给我|对方给我|收|\b(?:sent|received|tx|rx)\b))',
);
final _qth = _pattern(
  r'^(?:对方(?:的)?\s*QTH|other station(?:[\x27’]s)?\s+QTH)\s*(?:[:：]|是|在| is )\s*(.+)$',
);
final _rig = _pattern(
  r'^(?:(?:我方|我的|本台)(?:的)?(?:设备|电台)|my rig)\s*(?:[:：]|是|用| is )\s*(.+)$',
);

String _halfwidth(String value) => String.fromCharCodes(
  value.codeUnits.map(
    (code) => code >= 0xff01 && code <= 0xff5e ? code - 0xfee0 : code,
  ),
);

String? _readFrequency(String text, String? unit) {
  final parts = text.split(_pattern(_decimal));
  final whole = _readNumber(parts.first);
  final fraction = parts.length == 2 ? _readNumber(parts.last) : '';
  if (whole == null || fraction == null) return null;
  final number = fraction.isEmpty ? whole : '$whole.$fraction';
  final parsed = double.tryParse(number);
  if (parsed == null) return null;
  final mhz = switch (unit?.toLowerCase()) {
    'khz' || '千赫' || '千赫兹' => parsed / 1000,
    'ghz' || '吉赫' || '吉赫兹' => parsed * 1000,
    _ => parsed,
  };
  if (mhz < 0.1 || mhz > 30000) return null;
  // Use the same MHz precision for equivalent readings so repeats agree.
  final precision = mhz.toStringAsFixed(9).replaceFirst(RegExp(r'0+$'), '');
  final decimals = precision.length - precision.indexOf('.') - 1;
  return mhz.toStringAsFixed(decimals < 3 ? 3 : decimals);
}

final _spokenNumber = _pattern(r'[a-z]+|[0-9零〇洞一幺二两三四五六七八九拐勾十百千]');
const _places = {'十': 10, '百': 100, '千': 1000};

String? _readNumber(String text) {
  final tokens = _spokenNumber
      .allMatches(text.trim())
      .map((m) => m.group(0)!.toLowerCase());
  final digits = [for (final token in tokens) _digits[token] ?? token];
  final buffer = StringBuffer();
  var total = 0;
  var lastPlace = 10000;
  for (final digit in digits) {
    if (_places[digit] case final place?) {
      final coefficient = int.tryParse(buffer.toString());
      if (place >= lastPlace ||
          (coefficient == null && (total != 0 || place != 10)) ||
          (coefficient != null && coefficient > 9)) {
        return null;
      }
      total += (coefficient ?? 1) * place;
      lastPlace = place;
      buffer.clear();
    } else {
      buffer.write(digit);
    }
  }
  if (total > 0) {
    return (total + (int.tryParse(buffer.toString()) ?? 0)).toString();
  }
  return int.tryParse(buffer.toString()) == null ? null : buffer.toString();
}

const _digits = {
  '零': '0',
  '〇': '0',
  '洞': '0',
  'zero': '0',
  '一': '1',
  '幺': '1',
  'one': '1',
  '二': '2',
  '两': '2',
  'two': '2',
  '三': '3',
  'three': '3',
  '四': '4',
  'four': '4',
  '五': '5',
  'five': '5',
  '六': '6',
  'six': '6',
  '七': '7',
  '拐': '7',
  'seven': '7',
  '八': '8',
  'eight': '8',
  '九': '9',
  '勾': '9',
  'nine': '9',
  'niner': '9',
  'nn': '99',
};

const _phonetics = {
  'alfa': 'A',
  'alpha': 'A',
  'bravo': 'B',
  'charlie': 'C',
  'delta': 'D',
  'echo': 'E',
  'foxtrot': 'F',
  'golf': 'G',
  'hotel': 'H',
  'india': 'I',
  'juliett': 'J',
  'juliet': 'J',
  'kilo': 'K',
  'lima': 'L',
  'mike': 'M',
  'november': 'N',
  'oscar': 'O',
  'papa': 'P',
  'quebec': 'Q',
  'romeo': 'R',
  'sierra': 'S',
  'tango': 'T',
  'uniform': 'U',
  'victor': 'V',
  'whiskey': 'W',
  'xray': 'X',
  'x-ray': 'X',
  'yankee': 'Y',
  'zulu': 'Z',
};
