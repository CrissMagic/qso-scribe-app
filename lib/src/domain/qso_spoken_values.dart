RegExp _pattern(String pattern) => RegExp(pattern, caseSensitive: false);

const _callFormat = r'(?:[A-Z]{1,2}|[0-9][A-Z]{1,2})[0-9][A-Z]{1,4}';
final _call = _pattern(
  '^((?:[A-Z0-9]{1,4}/)?$_callFormat(?:/[A-Z0-9]{1,4})?)(?![A-Z0-9/])',
);
final _callComplete = _pattern('^$_callFormat\$');
final _callTokens = _pattern(
  r'[a-z]+(?:-ray)?|\d|[零〇洞一幺二两三四五六七八九拐勾]|'
  '${_chinesePhonetics.keys.join('|')}',
);
final _callSeparator = RegExp(r'^[\s.·\-]*$');
final _compactLetters = _pattern(r'^[a-z]{1,4}$');
final _callLookalikes = _pattern(
  r'^(?:[A-R]{2}\d{2}(?:[A-X]{2})?|FT[48]|UV[ -]?(?:5R|K5)|(?:IC|FT|UV|VX|TH|TS|ID|VR|KG|DJ|AT|MD|XG|G|X)[ -]?\d{2,}[A-Z]*)(?![A-Z0-9])',
);
final _notCallTail = _pattern(
  r'^\s*(?:MHz\b|kHz\b|GHz\b|watts?\b|瓦|兆赫|赫兹|千赫|手台|机型|电台型号|grid\b|网格)',
);
final _identifierTail = _pattern(r'^[a-z0-9/]');
const _callStopWords = {
  'and',
  'are',
  'de',
  'for',
  'from',
  'grid',
  'in',
  'is',
  'mhz',
  'or',
  'over',
  'qsl',
  'qth',
  'qrz',
  'rig',
  'rst',
  'the',
  'this',
  'to',
  'you',
};

(String, int)? readSpokenCallsign(String text) {
  if (_callLookalikes.hasMatch(text)) return null;
  if (_call.firstMatch(text) case final match?
      when match.group(1)!.contains('/') &&
          !_notCallTail.hasMatch(text.substring(match.end))) {
    return (match.group(1)!.toUpperCase(), match.end);
  }
  final buffer = StringBuffer();
  var end = 0;
  (String, int)? best;
  for (final token in _callTokens.allMatches(text)) {
    final gap = text.substring(end, token.start);
    if (!_callSeparator.hasMatch(gap)) break;
    final word = token.group(0)!.toLowerCase();
    final char =
        _phonetics[word] ??
        _chinesePhonetics[word] ??
        _digits[word] ??
        (word.length == 1 ||
                (_compactLetters.hasMatch(word) &&
                    (gap.isEmpty || best == null || word == token.group(0)) &&
                    (gap.isEmpty || !_callStopWords.contains(word)))
            ? word.toUpperCase()
            : null);
    if (char == null) break;
    // A separated number after a complete call can be a signal report.
    if (gap.isNotEmpty &&
        best != null &&
        (int.tryParse(char) != null || char.length > 1)) {
      break;
    }
    buffer.write(char);
    end = token.end;
    final value = buffer.toString();
    if (value.length > 8) return best;
    if (_callComplete.hasMatch(value)) best = (value, end);
    if (gap.isEmpty && int.tryParse(char) != null) best = null;
  }
  if (best == null) return null;
  final tail = text.substring(best.$2);
  return _notCallTail.hasMatch(tail) || _identifierTail.hasMatch(tail)
      ? null
      : best;
}

final _cqScopeWord = RegExp(
  r"(?:[a-zA-Z]+(?:[-’'][a-zA-Z]+)*|[\u3400-\u9fff]+)\s+",
);
final _cqSpellingEnd = _pattern(r'^[\s.。]*(?:over\b|请回答|完毕)?[\s.。]*$');
const _cqProse = {
  'calling',
  'call',
  'please',
  'say',
  'says',
  'name',
  'with',
  'your',
};

/// After CQ, allow a short scope before a complete phonetic callsign.
/// Token boundaries and the end of the spelling both have to match.
String? readScopedCqCallsign(String content) {
  var offset = 0;
  for (var length = 0; length < 2; length++) {
    final scope = _cqScopeWord.matchAsPrefix(content, offset);
    if (scope == null) return null;
    final word = scope.group(0)!.trim().toLowerCase();
    if (_phonetics.containsKey(word) ||
        _chinesePhonetics.containsKey(word) ||
        _digits.containsKey(word) ||
        _callStopWords.contains(word) ||
        _cqProse.contains(word)) {
      return null;
    }
    offset = scope.end;
    final spelling = content.substring(offset);
    final call = StringBuffer();
    var end = 0;
    for (final token in _callTokens.allMatches(spelling)) {
      if (!_callSeparator.hasMatch(spelling.substring(end, token.start))) break;
      final word = token.group(0)!.toLowerCase();
      final character =
          _phonetics[word] ??
          _chinesePhonetics[word] ??
          _digits[word] ??
          (int.tryParse(word) != null ? word : null);
      if (character == null) break;
      call.write(character);
      end = token.end;
      if (call.length > 8) break;
    }
    final value = call.toString();
    if (_callComplete.hasMatch(value) &&
        _cqSpellingEnd.hasMatch(spelling.substring(end))) {
      return value;
    }
  }
  return null;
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
  'whisky': 'W',
  'xray': 'X',
  'x-ray': 'X',
  'yankee': 'Y',
  'zulu': 'Z',
};

const _chinesePhonetics = {
  '阿尔法': 'A',
  '布拉沃': 'B',
  '查理': 'C',
  '德尔塔': 'D',
  '艾科': 'E',
  '福克斯特罗特': 'F',
  '高尔夫': 'G',
  '霍特尔': 'H',
  '印迪亚': 'I',
  '朱丽叶': 'J',
  '基洛': 'K',
  '利马': 'L',
  '迈克': 'M',
  '诺文伯': 'N',
  '奥斯卡': 'O',
  '帕帕': 'P',
  '魁北克': 'Q',
  '罗密欧': 'R',
  '谢拉': 'S',
  '探戈': 'T',
  '尤尼福姆': 'U',
  '维克托': 'V',
  '维克多': 'V',
  '威士忌': 'W',
  '埃克斯雷': 'X',
  '扬基': 'Y',
  '祖鲁': 'Z',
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
