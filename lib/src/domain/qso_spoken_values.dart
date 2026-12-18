RegExp _pattern(String pattern) => RegExp(pattern, caseSensitive: false);

const _callFormat = r'(?:[A-Z]{1,2}|[0-9][A-Z]{1,2})[0-9][A-Z]{1,4}';
final _call = _pattern(
  '^((?:[A-Z0-9]{1,4}/)?$_callFormat(?:/[A-Z0-9]{1,4})?)(?![A-Z0-9/])',
);
final _callComplete = _pattern('^$_callFormat\$');
final _callTokens = _pattern(r'[a-z]+(?:-ray)?|\d|[零〇洞一幺二两三四五六七八九拐勾]');

(String, int)? readSpokenCallsign(String text) {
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

final _spokenNumber = _pattern(r'[a-z]+|[0-9零〇洞一幺二两三四五六七八九拐勾十百千]');
const _places = {'十': 10, '百': 100, '千': 1000};

String? readRadioNumber(String text) {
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

String normalizeCallsign(String value) =>
    value.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9/]'), '');

final _stationCallsignPart = RegExp(r'\d[A-Z]+$');

// ponytail: slash variants use the station-looking segment; add a prefix
// catalog only if uncommon special calls ending in digits are misclassified.
Set<String> callsignIdentities(String value) {
  final normalized = normalizeCallsign(value);
  if (normalized.isEmpty) {
    return const {};
  }
  final stationParts = normalized
      .split('/')
      .where(_stationCallsignPart.hasMatch)
      .toSet();
  return {normalized, ...stationParts};
}

bool callsignsMatch(String left, String right) {
  final leftIdentities = callsignIdentities(left);
  final rightIdentities = callsignIdentities(right);
  return leftIdentities.isNotEmpty &&
      leftIdentities.any(rightIdentities.contains);
}
