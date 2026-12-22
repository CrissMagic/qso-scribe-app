import '../domain/app_models.dart';
import '../domain/qso_spoken_values.dart';

typedef QsoEvidence = ({String value, String excerpt, int turn, bool explicit});

/// Local evidence from the retained transcript. A mention alone can flag a
/// candidate for review, but cannot supply a counterparty or a new boundary.
class QsoTranscriptEvidence {
  QsoTranscriptEvidence(
    List<TranscriptSegment> turns, {
    String ownCallsign = '',
    bool radioAudio = false,
  }) {
    if (radioAudio) return;
    String? current;
    var closed = false;
    for (final (index, turn) in turns.indexed) {
      if (turn.isRadioLane) continue;
      final raw = turn.text.trim();
      if (_interruption.hasMatch(raw)) continue;
      final clauses = raw.split(_clause).map((text) => text.trim()).toList();
      var speaker = turn.speaker;
      var transition = false;
      final firstCandidate = candidates(QsoFieldKey.callsign).length;
      for (final (clauseIndex, clause) in clauses.indexed) {
        if (_interruption.hasMatch(clause)) break;
        if (_nonContact.hasMatch(clause)) continue;
        final next = _next.firstMatch(clause);
        final content = clause.substring(next?.end ?? 0);
        final contact = _contact.firstMatch(content);
        final self = _self.firstMatch(content);
        final addressed = self == null
            ? ''
            : content.substring(0, self.start).trim();
        final addressCall = readSpokenCallsign(addressed);
        final report = self == null
            ? null
            : readSpokenCallsign(content.substring(self.end));
        String? counterparty;
        if (report != null &&
            (addressed.isEmpty || addressCall?.$2 == addressed.length) &&
            _isCallTail(content.substring(self!.end + report.$2))) {
          if (callsignsMatch(report.$1, ownCallsign)) {
            speaker = TranscriptSpeaker.self;
            counterparty = addressCall?.$1;
          } else if (speaker != TranscriptSpeaker.self &&
              (speaker == TranscriptSpeaker.other ||
                  ownCallsign.trim().isNotEmpty)) {
            speaker = TranscriptSpeaker.other;
            counterparty = report.$1;
          } else if (speaker == TranscriptSpeaker.unknown) {
            _add(QsoFieldKey.callsign, report.$1, clause, index, false);
          }
        }
        if ((contact != null || next != null) &&
            speaker != TranscriptSpeaker.other) {
          final callStart = contact?.end ?? 0;
          final candidate = readSpokenCallsign(content.substring(callStart));
          if (candidate != null) {
            counterparty = candidate.$1;
            if (_alternative.firstMatch(
                  content.substring(callStart + candidate.$2).trimLeft(),
                )
                case final alternative?) {
              final remainder = content
                  .substring(callStart + candidate.$2)
                  .trimLeft();
              final other = readSpokenCallsign(
                remainder.substring(alternative.end),
              );
              if (other != null && !callsignsMatch(other.$1, ownCallsign)) {
                _add(QsoFieldKey.callsign, other.$1, clause, index, true);
              }
            }
            speaker = TranscriptSpeaker.self;
          }
        }
        if (counterparty != null &&
            !callsignsMatch(counterparty, ownCallsign)) {
          _add(QsoFieldKey.callsign, counterparty, clause, index, true);
          transition =
              transition || (clauseIndex == 0 && (next != null || closed));
        } else if (report == null && contact == null) {
          final mention = readSpokenCallsign(content);
          if (mention != null &&
              _isCallTail(content.substring(mention.$2)) &&
              !callsignsMatch(mention.$1, ownCallsign)) {
            _add(QsoFieldKey.callsign, mention.$1, clause, index, false);
          }
        }
        _radioFields(clause, index, speaker);
        if (_closing.hasMatch(clause)) closed = true;
      }
      final stations = candidates(QsoFieldKey.callsign)
          .skip(firstCandidate)
          .where((item) => item.explicit)
          .map((item) => item.value)
          .toSet();
      if (stations.length == 1) {
        final station = stations.single;
        if (current != null &&
            !callsignsMatch(current, station) &&
            transition) {
          boundaries[index] = station;
        }
        current = station;
        // A closing cue on an opening turn is often its sign-off.
        closed = clauses.any(_closing.hasMatch);
      }
    }
  }

  final _items = <QsoFieldKey, List<QsoEvidence>>{};
  final boundaries = <int, String>{};

  List<QsoEvidence> candidates(QsoFieldKey key) => _items[key] ?? const [];

  QsoField<String> field(QsoFieldKey key) {
    final calls = candidates(QsoFieldKey.callsign);
    final explicit = calls.where((item) => item.explicit);
    final stations = explicit.map((item) => item.value).toSet();
    final available = candidates(key);
    final values = available.map((item) => item.value).toSet();
    final unresolvedStation =
        stations.length != 1 ||
        calls.any((item) => !callsignsMatch(item.value, stations.single));
    final value =
        !unresolvedStation &&
            values.length == 1 &&
            available.any((item) => item.explicit)
        ? values.single
        : '';
    if (available.isEmpty) return const QsoField(value: '', confidence: 0.2);
    return QsoField(
      value: value,
      confidence: value.isEmpty ? 0.5 : 0.7,
      sourceText: {
        for (final item in available) item.excerpt,
        if (unresolvedStation)
          for (final item in calls) item.excerpt,
      }.join('\n'),
    );
  }

  void _add(
    QsoFieldKey key,
    String value,
    String excerpt,
    int turn,
    bool explicit,
  ) {
    (_items[key] ??= []).add((
      value: value,
      excerpt: excerpt,
      turn: turn,
      explicit: explicit,
    ));
  }

  void _radioFields(String clause, int index, TranscriptSpeaker speaker) {
    final sent = speaker == TranscriptSpeaker.self;
    final received = speaker == TranscriptSpeaker.other;
    for (final pattern in [_yourReport, _theirReport, _myReport]) {
      for (final match in pattern.allMatches(clause)) {
        final isSent = pattern == _myReport ? !sent : sent;
        for (final raw in [match.group(1)!, ?match.group(2)]) {
          final value = readRadioNumber(raw.replaceAll(_by, ' '));
          if (value == null || !_rst.hasMatch(value)) continue;
          if (sent || received) {
            _add(
              isSent ? QsoFieldKey.sentRst : QsoFieldKey.receivedRst,
              value,
              clause,
              index,
              true,
            );
          } else {
            _add(QsoFieldKey.sentRst, value, clause, index, false);
            _add(QsoFieldKey.receivedRst, value, clause, index, false);
          }
        }
      }
    }
    for (final (key, explicitOther, declaredSelf) in [
      (QsoFieldKey.qth, _theirQth, _myQth),
      (QsoFieldKey.rig, _theirRig, _myRig),
      (QsoFieldKey.antenna, _theirAntenna, _myAntenna),
      (QsoFieldKey.power, _theirPower, _myPower),
    ]) {
      final match = received
          ? declaredSelf.firstMatch(clause)
          : sent
          ? explicitOther.firstMatch(clause)
          : (explicitOther.firstMatch(clause) ??
                declaredSelf.firstMatch(clause));
      if (match != null) {
        for (final candidate in match.group(1)!.split(_fieldAlternative)) {
          final value = candidate.trim();
          if (value.isNotEmpty) {
            _add(key, value, clause, index, sent || received);
          }
        }
      }
    }
  }
}

bool _isCallTail(String tail) =>
    tail.trim().isEmpty || _callTail.hasMatch(tail.trim());
RegExp _pattern(String value) => RegExp(value, caseSensitive: false);

final _clause = RegExp(r'[，,。！？!?；;]+|\.(?=\s|$)');
final _interruption = _pattern(
  r'^(?:\[(?:插话|第三台|third station)\]|第三(?:台|站)|插话|有人插话|另(?:一台|一站)|(?:third|another) station\b|break break\b|(?:CQ|QRZ)\b)',
);
final _nonContact = _pattern(
  r'^(?:未通联|没(?:有)?通联|准备(?:呼叫|通联)|(?:did not|might|will|tried to)\s+(?:work|contact)\b)',
);
final _next = _pattern(
  r'^(?:下一(?:台|站)|接下来(?:通联)?|换下一台|next (?:station|contact)\b)\s*[:：]?\s*',
);
final _contact = _pattern(
  r'^(?:对方(?:的)?呼号(?:是)?|通联(?:了|到)?|(?:I\s+)?(?:worked|contacted)\b|other (?:station|callsign)(?: is)?\b)\s*[:：]?\s*',
);
final _self = _pattern(
  r'(?:我的呼号(?:是)?|我方呼号(?:是)?|我是|本台呼号(?:是)?|\bthis is\b|\bmy call(?:sign)?(?: is)?\b)\s*[:：]?\s*',
);
final _callTail = _pattern(r'^(?:over\b|QSL\b|73\b|请回答|请讲|完毕)');
final _alternative = _pattern(r'^(?:还是|或者?|和|及|、|or\b|and\b)\s*');
final _closing = _pattern(r'^(?:73\b|再见|结束通联|signing off\b|QRT\b)');
final _rst = RegExp(r'^[1-5][1-9][1-9]?$');
final _by = _pattern(r'\bby\b');
final _fieldAlternative = _pattern(r'\s*(?:或者?|还是|\bor\b)\s*');
const _digit =
    r'(?:[0-9零〇洞一幺二两三四五六七八九拐勾十]|\b(?:one|two|three|four|five|six|seven|eight|nine|niner|NN)\b)';
const _report =
    '($_digit(?:[ \\t-]*(?:by\\s+)?$_digit){0,3})(?![a-z0-9]|\\.[0-9]|\\s*(?:瓦|元|岁|米|MHz|watts?))';
const _reports = '$_report(?:\\s*(?:or\\b|或者?|还是|/)\\s*$_report)?';
final _yourReport = _pattern(
  r'^(?:你(?:的)?\s*(?:信号(?:报告)?|RST)(?:\s*是)?|给你|\byour\s+(?:RST|report)(?:\s+is)?|\byou are)\s*[:：]?\s*'
  '$_reports',
);
final _theirReport = _pattern(
  r'^(?:我(?:发(?:送)?(?:\s*RST)?|给(?:你|对方|他))|发送\s*RST|发(?:\s*RST)?|\b(?:I\s+)?(?:sent|gave)(?:\s+(?:RST|you|them))?|TX(?:\s+RST)?)\s*[:：]?\s*'
  '$_reports',
);
final _myReport = _pattern(
  r'^(?:我收(?:到)?|你给我|(?:他|对方)给我|接收\s*RST|收(?:\s*RST)?|\b(?:I\s+)?(?:received|got)(?:\s+RST)?|RX(?:\s+RST)?)\s*[:：]?\s*'
  '$_reports',
);

final _theirQth = _pattern(
  r'^(?:对方(?:的)?|你的|your\s+|other station[’\x27]s\s+)\s*QTH\s*(?:是|在|is\b|[:：])\s*(.+)$',
);
final _myQth = _pattern(
  r'^(?:(?:我的|我方|本台|my\s+)?\s*QTH\s*(?:是|在|is\b|[:：])\s*|(?:我在|I am in\s+))(.+)$',
);
final _theirRig = _pattern(
  r'^(?:对方(?:的)?(?:设备|电台)|你的(?:电台|设备)|your\s+rig)\s*(?:是|用|is\b|[:：])\s*(.+)$',
);
final _myRig = _pattern(
  r'^(?:我的(?:设备|电台)|本台(?:设备|电台)|my\s+rig|我用(?:电台)?|I use)\s*(?:是|用|is\b|[:：])?\s*(.+)$',
);
final _theirAntenna = _pattern(
  r'^(?:对方(?:的)?天线|你的天线|your\s+antenna)\s*(?:是|用|is\b|[:：])\s*(.+)$',
);
final _myAntenna = _pattern(
  r'^(?:我的天线|本台天线|my\s+antenna)\s*(?:是|用|is\b|[:：])\s*(.+)$',
);
final _theirPower = _pattern(
  r'^(?:对方(?:的)?功率|你的功率|your\s+power)\s*(?:是|用|is\b|[:：])\s*(.+)$',
);
final _myPower = _pattern(
  r'^(?:我的功率|本台功率|my\s+power)\s*(?:是|用|is\b|[:：])\s*(.+)$',
);
