import '../domain/app_models.dart';
import '../domain/qso_spoken_values.dart';

typedef QsoEvidence = ({String value, String excerpt, int turn, bool explicit});

enum QsoCallRole { self, counterparty, target, overheard, thirdParty, unknown }

typedef QsoCallEvidence = ({
  String value,
  QsoCallRole role,
  String excerpt,
  int turn,
  int? continuationTurn,
});

List<TranscriptSegment> transcriptTextTurns(String text, {bool radio = false}) {
  return [
    for (final line in text.split('\n'))
      if (line.trim().isNotEmpty)
        TranscriptSegment(
          speaker: radio
              ? TranscriptSpeaker.radioUncertain
              : switch (_speakerLabel.firstMatch(line)?.group(1)) {
                  '我方' => TranscriptSpeaker.self,
                  '对方' => TranscriptSpeaker.other,
                  '频道接收' || '归属待确认' => TranscriptSpeaker.radioUncertain,
                  _ => TranscriptSpeaker.unknown,
                },
          text: line.replaceFirst(_speakerLabel, ''),
          isFinal: true,
        ),
  ];
}

final _speakerLabel = RegExp(r'^\[(我方|对方|待确认|频道接收|归属待确认)\]\s*');

bool claimsCallsign(String text, String callsign) {
  if (callsign.isEmpty) return false;
  return _clauses(text).any((clause) {
    if (_interruption.hasMatch(clause) || _nonContact.hasMatch(clause)) {
      return false;
    }
    final cue = _self.firstMatch(clause);
    if (cue == null) return false;
    final prefix = clause.substring(0, cue.start).trim();
    if (prefix.isNotEmpty && _wholeCall(prefix) == null) return false;
    final call = readSpokenCallsign(clause.substring(cue.end));
    return call != null &&
        callsignsMatch(call.$1, callsign) &&
        !_self.hasMatch(clause.substring(cue.end + call.$2));
  });
}

/// A callsign can identify a speaker, name a target, or support a contact.
/// Keep these observations separate from the fields that can be proposed.
class QsoTranscriptEvidence {
  QsoTranscriptEvidence(
    List<TranscriptSegment> turns, {
    String ownCallsign = '',
    Set<String> ownIdentities = const {},
    bool radioAudio = false,
  }) {
    final own = {...callsignIdentities(ownCallsign), ...ownIdentities};
    bool isOwn(String value) => callsignIdentities(value).any(own.contains);
    String? current;
    var closed = false;
    var continuedTurn = -1;
    for (final (index, turn) in turns.indexed) {
      if (!turn.isFinal || !turn.hasText || turn.isRadioTransmitMarker) {
        continue;
      }
      final radioTurn = radioAudio || turn.isRadioLane;
      final first = candidates(QsoFieldKey.callsign).length;
      final raw = turn.text.trim();
      final clauses = _clauses(raw);
      var speaker = turn.speaker;
      var attributed =
          !radioTurn &&
          (speaker == TranscriptSpeaker.self ||
              speaker == TranscriptSpeaker.other);
      var transition = false;
      var closedInTurn = false;
      String? pendingAddress;
      String? localTarget;
      String? peerInTurn;
      var joinedClause = -1;
      var clauseEnd = 0;
      for (final (clauseIndex, original) in clauses.indexed) {
        final clauseStart = raw.indexOf(original, clauseEnd);
        clauseEnd = clauseStart + original.length;
        if (clauseIndex == joinedClause ||
            (index == continuedTurn && clauseIndex == 0)) {
          continue;
        }
        var clause = original;
        int? continuationTurn;
        final third = _interruption.firstMatch(clause);
        final nonContact = _nonContact.firstMatch(clause);
        final correction = _correction.firstMatch(clause);
        final next = _next.firstMatch(clause);
        final content = clause
            .substring(
              third?.end ??
                  nonContact?.end ??
                  correction?.end ??
                  next?.end ??
                  0,
            )
            .trimLeft();
        final contact = _contact.firstMatch(content);
        final targetCue = _target.firstMatch(content);
        final self = _self.firstMatch(content);
        final beforeSelf = self == null
            ? ''
            : content.substring(0, self.start).trim();
        var afterCue = content.substring(
          contact?.end ?? targetCue?.end ?? self?.end ?? 0,
        );
        final address =
            _wholeCall(beforeSelf) ??
            (beforeSelf.isEmpty ? pendingAddress : null);
        pendingAddress = null;
        var call = readSpokenCallsign(afterCue);
        if (call == null &&
            clauseIndex + 1 < clauses.length &&
            third == null &&
            nonContact == null &&
            _callFragment.hasMatch(afterCue)) {
          final nextClause = clauses[clauseIndex + 1];
          final continued = '$afterCue $nextClause'.trim();
          final candidate = readSpokenCallsign(continued);
          if (candidate != null && candidate.$2 > afterCue.length) {
            call = candidate;
            afterCue = continued;
            final to = raw.indexOf(nextClause, clauseEnd);
            clause = raw.substring(clauseStart, to + nextClause.length);
            joinedClause = clauseIndex + 1;
          }
        }
        if (call == null &&
            (self != null || contact != null || next != null) &&
            third == null &&
            nonContact == null &&
            clauseIndex == clauses.length - 1 &&
            index + 1 < turns.length &&
            _canContinue(turn, turns[index + 1]) &&
            _callFragment.hasMatch(afterCue)) {
          final nextClause = _clauses(turns[index + 1].text).firstOrNull;
          final continued = '$afterCue ${nextClause ?? ''}'.trim();
          final joined = readSpokenCallsign(continued);
          if (nextClause != null &&
              readSpokenCallsign(nextClause) == null &&
              joined != null &&
              joined.$2 > afterCue.length &&
              _callTailOrReport(continued.substring(joined.$2))) {
            call = joined;
            afterCue = continued;
            clause = '$clause\n$nextClause';
            continuationTurn = continuedTurn = index + 1;
          }
        }

        if (third != null || nonContact != null) {
          final observed =
              call?.$1 ??
              (_cq.hasMatch(original) ? readScopedCqCallsign(afterCue) : null);
          if (observed != null) {
            _observe(
              observed,
              third != null && !_generalCall.hasMatch(original)
                  ? QsoCallRole.thirdParty
                  : QsoCallRole.overheard,
              clause,
              index,
            );
          }
          attributed = false;
          if (third != null && !_generalCall.hasMatch(original)) break;
          continue;
        }

        String? peer;
        var conflictingIntroduction = false;
        final verifiedContinuation =
            continuationTurn == null ||
            (!radioTurn &&
                (turn.speaker == TranscriptSpeaker.self ||
                    turn.speaker == TranscriptSpeaker.other));
        if (self != null && (beforeSelf.isEmpty || address != null)) {
          final ownAddress = address != null && isOwn(address);
          final validReply =
              verifiedContinuation &&
              (radioTurn
                  ? turn.speaker == TranscriptSpeaker.channelReceive &&
                        ownAddress
                  : ownAddress ||
                        (address == null &&
                            (speaker == TranscriptSpeaker.other ||
                                current != null &&
                                    call != null &&
                                    callsignsMatch(current, call.$1))));
          final tail = call == null ? '' : afterCue.substring(call.$2);
          final extra = _self.hasMatch(tail);
          final alternate = _alternative.firstMatch(tail.trimLeft());
          final otherCall = alternate == null
              ? null
              : readSpokenCallsign(tail.trimLeft().substring(alternate.end));
          conflictingIntroduction = extra || otherCall != null;
          if (call != null) {
            final reported = call.$1;
            final isLocal =
                verifiedContinuation &&
                !radioTurn &&
                (isOwn(reported) ||
                    speaker == TranscriptSpeaker.self && own.isEmpty);
            final role = isLocal
                ? QsoCallRole.self
                : validReply
                ? QsoCallRole.counterparty
                : radioTurn || address != null
                ? QsoCallRole.overheard
                : QsoCallRole.unknown;
            _observe(
              reported,
              role,
              clause,
              index,
              continuationTurn: continuationTurn,
            );
            if (address != null) {
              _observe(address, QsoCallRole.target, clause, index);
            }
            if (isLocal) {
              speaker = TranscriptSpeaker.self;
              attributed = true;
              if (address != null && !ownAddress) localTarget = address;
            } else if (validReply && !isOwn(reported)) {
              speaker = TranscriptSpeaker.other;
              attributed = !conflictingIntroduction;
              peer = reported;
            } else {
              attributed = false;
              if (!radioTurn && address == null && !isOwn(reported)) {
                _add(QsoFieldKey.callsign, reported, clause, index, false);
              }
            }
            if (otherCall != null) {
              _observe(otherCall.$1, role, clause, index);
              if (validReply) {
                _add(QsoFieldKey.callsign, otherCall.$1, clause, index, true);
              }
            }
            // Another introduction in the same unpunctuated result leaves
            // the first speaker unresolved.
            if (extra) peer = null;
            final report = tail.trimLeft();
            if (!conflictingIntroduction && report.isNotEmpty) {
              if (localTarget != null && _addressesReport(report)) {
                peer = localTarget;
              }
              _radioFields(
                report,
                continuationTurn ?? index,
                attributed ? speaker : TranscriptSpeaker.unknown,
                excerpt: clause,
              );
            }
          } else {
            attributed = false;
          }
        } else if ((contact != null || next != null) &&
            !radioTurn &&
            speaker != TranscriptSpeaker.other &&
            call != null) {
          if (!verifiedContinuation) {
            _observe(
              call.$1,
              QsoCallRole.unknown,
              clause,
              index,
              continuationTurn: continuationTurn,
            );
            if (!isOwn(call.$1)) {
              _add(QsoFieldKey.callsign, call.$1, clause, index, false);
            }
            continue;
          }
          peer = call.$1;
          _observe(
            peer,
            QsoCallRole.counterparty,
            clause,
            index,
            continuationTurn: continuationTurn,
          );
          final tail = afterCue.substring(call.$2).trimLeft();
          final alternate = _alternative.firstMatch(tail);
          final otherCall = alternate == null
              ? null
              : readSpokenCallsign(tail.substring(alternate.end));
          if (otherCall != null && !isOwn(otherCall.$1)) {
            _observe(otherCall.$1, QsoCallRole.counterparty, clause, index);
            _add(QsoFieldKey.callsign, otherCall.$1, clause, index, true);
          }
          speaker = TranscriptSpeaker.self;
          attributed = true;
        } else if (targetCue != null && call != null) {
          _observe(call.$1, QsoCallRole.target, clause, index);
          attributed = false;
        } else if (correction != null &&
            call != null &&
            !radioTurn &&
            (turn.speaker == TranscriptSpeaker.self ||
                turn.speaker == TranscriptSpeaker.other) &&
            (peerInTurn != null ||
                current != null &&
                    !closed &&
                    turn.speaker == TranscriptSpeaker.self &&
                    index > 0 &&
                    _canContinue(turns[index - 1], turn)) &&
            attributed) {
          peer = call.$1;
          _observe(peer, QsoCallRole.counterparty, clause, index);
        } else if (self == null && call != null ||
            self != null && readSpokenCallsign(beforeSelf) != null) {
          final observed = self == null
              ? call!
              : readSpokenCallsign(beforeSelf)!;
          final bare = self == null && call!.$2 == content.length;
          _observe(observed.$1, QsoCallRole.unknown, clause, index);
          final identified = peerInTurn ?? current;
          if (radioTurn &&
              correction != null &&
              identified != null &&
              !closed &&
              !callsignsMatch(observed.$1, identified)) {
            _ambiguousCall = true;
          }
          if (bare) pendingAddress = observed.$1;
          if (!isOwn(observed.$1) &&
              (!bare || clauseIndex + 1 == clauses.length) &&
              !radioTurn) {
            _add(QsoFieldKey.callsign, observed.$1, clause, index, false);
          }
        } else if (_alternative.hasMatch(clause) &&
            attributed &&
            radioTurn &&
            readSpokenCallsign(
                  clause.substring(_alternative.firstMatch(clause)!.end),
                ) !=
                null) {
          _ambiguousCall = true;
          attributed = false;
        }

        if (radioTurn &&
            self != null &&
            call != null &&
            peer == null &&
            !isOwn(call.$1) &&
            (address == null || conflictingIntroduction)) {
          _unaddressedRadio.add(call.$1);
          _ambiguousCall |= conflictingIntroduction;
        }
        if (peer == null &&
            localTarget != null &&
            attributed &&
            _addressesReport(content)) {
          peer = localTarget;
        }
        if (peer != null && !isOwn(peer)) {
          final previous = peerInTurn ?? current;
          if (correction != null &&
              previous != null &&
              !conflictingIntroduction &&
              candidates(QsoFieldKey.callsign)
                  .where((item) => item.explicit)
                  .where((item) => !_supersededCalls.contains(item.value))
                  .every((item) => callsignsMatch(item.value, previous))) {
            if (!callsignsMatch(previous, peer)) _supersededCalls.add(previous);
            current = peer;
          }
          peerInTurn = peer;
          _add(QsoFieldKey.callsign, peer, clause, index, true);
          final opensTurn =
              clauseIndex == 0 ||
              clauseIndex == 1 &&
                  address != null &&
                  isOwn(address) &&
                  beforeSelf.isEmpty &&
                  _wholeCall(clauses.first) == address;
          transition |= opensTurn && (next != null || closed);
        }
        _radioFields(
          content,
          index,
          attributed ? speaker : TranscriptSpeaker.unknown,
          excerpt: clause,
        );
        if (_closing.hasMatch(clause)) {
          closed = closedInTurn = true;
          attributed = false;
        }
      }
      final stations = _distinctCalls(
        candidates(QsoFieldKey.callsign)
            .skip(first)
            .where(
              (item) => item.explicit && !_supersededCalls.contains(item.value),
            )
            .map((item) => item.value),
      );
      if (stations.length == 1) {
        final station = stations.single;
        if (current != null &&
            !callsignsMatch(current, station) &&
            transition) {
          boundaries[index] = station;
        }
        current = station;
        closed = closedInTurn;
      }
    }
  }

  final _items = <QsoFieldKey, List<QsoEvidence>>{};
  final _calls = <QsoCallEvidence>[];
  final _supersededCalls = <String>{};
  final _unaddressedRadio = <String>{};
  bool _ambiguousCall = false;
  final boundaries = <int, String>{};

  List<QsoCallEvidence> get calls => List.unmodifiable(_calls);
  List<QsoEvidence> candidates(QsoFieldKey key) => _items[key] ?? const [];

  Iterable<QsoEvidence> get explicitCallsigns =>
      candidates(QsoFieldKey.callsign).where(
        (item) =>
            item.explicit &&
            !_supersededCalls.any((old) => callsignsMatch(old, item.value)),
      );

  void _observe(
    String value,
    QsoCallRole role,
    String excerpt,
    int turn, {
    int? continuationTurn,
  }) {
    _calls.add((
      value: value,
      role: role,
      excerpt: excerpt,
      turn: turn,
      continuationTurn: continuationTurn,
    ));
  }

  QsoField<String> field(QsoFieldKey key) {
    final calls = candidates(QsoFieldKey.callsign);
    final stations = _distinctCalls(
      explicitCallsigns.map((item) => item.value),
    );
    final available = candidates(key);
    final values = available.map((item) => item.value).toSet();
    final unresolvedStation =
        _ambiguousCall ||
        stations.length != 1 ||
        _unaddressedRadio.any(
          (call) => !callsignsMatch(call, stations.single),
        ) ||
        calls.any(
          (item) =>
              !item.explicit &&
              !_supersededCalls.contains(item.value) &&
              !callsignsMatch(item.value, stations.single),
        );
    final value = unresolvedStation
        ? ''
        : key == QsoFieldKey.callsign
        ? stations.single
        : values.length == 1 && available.any((item) => item.explicit)
        ? values.single
        : '';
    if (available.isEmpty) return const QsoField(value: '', confidence: 0.2);
    return QsoField(
      value: value,
      confidence: value.isEmpty ? 0.5 : 0.7,
      sourceText: {
        for (final item in available) item.excerpt,
        if (unresolvedStation) ...[
          for (final item in calls)
            if (item.explicit) item.excerpt,
          for (final item in _calls)
            if (_unaddressedRadio.contains(item.value)) item.excerpt,
        ],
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
    final items = _items[key] ??= [];
    final item = (
      value: value,
      excerpt: excerpt,
      turn: turn,
      explicit: explicit,
    );
    if (!items.contains(item)) items.add(item);
  }

  void _radioFields(
    String clause,
    int index,
    TranscriptSpeaker speaker, {
    required String excerpt,
  }) {
    final self = speaker == TranscriptSpeaker.self;
    final other = speaker == TranscriptSpeaker.other;
    final undirected =
        _undirectedReport.firstMatch(clause) ??
        _labeledSlashReport.firstMatch(clause);
    if (undirected != null) {
      final value = readRadioNumber(undirected.group(1)!.replaceAll(_by, ' '));
      if (value != null && _rst.hasMatch(value)) {
        _add(QsoFieldKey.sentRst, value, excerpt, index, false);
        _add(QsoFieldKey.receivedRst, value, excerpt, index, false);
      }
    }
    for (final pattern in [_yourReport, _theirReport, _myReport]) {
      if (other && _thirdPersonReport.hasMatch(clause)) continue;
      final match = pattern.firstMatch(clause);
      if (match == null) continue;
      final isSent = pattern == _myReport ? other : self;
      for (final raw in [match.group(1)!, ?match.group(2)]) {
        final value = readRadioNumber(raw.replaceAll(_by, ' '));
        if (value == null || !_rst.hasMatch(value)) continue;
        if (self || other) {
          _add(
            isSent ? QsoFieldKey.sentRst : QsoFieldKey.receivedRst,
            value,
            excerpt,
            index,
            true,
          );
        } else {
          _add(QsoFieldKey.sentRst, value, excerpt, index, false);
          _add(QsoFieldKey.receivedRst, value, excerpt, index, false);
        }
      }
    }
    for (final (key, explicitOther, declaredSelf) in [
      (QsoFieldKey.qth, _theirQth, _myQth),
      (QsoFieldKey.rig, _theirRig, _myRig),
      (QsoFieldKey.antenna, _theirAntenna, _myAntenna),
      (QsoFieldKey.power, _theirPower, _myPower),
    ]) {
      final match = other
          ? declaredSelf.firstMatch(clause)
          : self
          ? explicitOther.firstMatch(clause)
          : (explicitOther.firstMatch(clause) ??
                declaredSelf.firstMatch(clause));
      if (match != null) {
        for (final candidate in match.group(1)!.split(_fieldAlternative)) {
          final value = candidate.trim();
          if (value.isNotEmpty) _add(key, value, excerpt, index, self || other);
        }
      }
    }
  }
}

List<String> _clauses(String raw) => raw
    .split(_clause)
    .map((text) => text.trim())
    .where((text) => text.isNotEmpty)
    .toList();

Set<String> _distinctCalls(Iterable<String> values) {
  final calls = <String>{};
  for (final value in values) {
    if (!calls.any((prior) => callsignsMatch(prior, value))) calls.add(value);
  }
  return calls;
}

String? _wholeCall(String text) {
  final call = readSpokenCallsign(text);
  return call != null && call.$2 == text.length ? call.$1 : null;
}

bool _canContinue(TranscriptSegment first, TranscriptSegment next) {
  final end = first.endOffset;
  final start = next.startOffset;
  return next.isFinal &&
      next.hasText &&
      !next.isRadioTransmitMarker &&
      first.speaker == next.speaker &&
      end != null &&
      start != null &&
      start >= end &&
      start - end <= const Duration(milliseconds: 650);
}

bool _callTailOrReport(String tail) =>
    tail.trim().isEmpty ||
    _callTail.hasMatch(tail.trim()) ||
    _yourReport.hasMatch(tail.trim()) ||
    _looseReport.hasMatch(tail.trim()) ||
    _frequencyAfterCall.hasMatch(tail.trim());

final _frequencyAfterCall = _pattern(r'^(?:(?:on|at)\s+(?=\d)|频率)');

bool _addressesReport(String text) =>
    _yourReport.hasMatch(text) ||
    _theirReport.hasMatch(text) ||
    _myReport.hasMatch(text);
final _thirdPersonReport = _pattern(
  r'^(?:他给我|对方给我|(?:they|he|the other station)\s+(?:gave|give|sent)\s+me\b)',
);
final _callFragment = RegExp(r'^[a-zA-Z0-9零〇洞一幺二两三四五六七八九拐勾\s·\-]{0,42}$');
final _looseReport = RegExp(
  r'^(?:[1-5][1-9][1-9]?|five\s+(?:nine|seven))\b',
  caseSensitive: false,
);

RegExp _pattern(String value) => RegExp(value, caseSensitive: false);

final _clause = RegExp(r'[，,。！？!?；;\r\n]+|(?<!\b[A-Za-z])\.(?=\s|$)');
final _interruption = _pattern(
  r'^(?:[\[【]?(?:同频插话|插话|第三[台站方]|有人插话|另[一个][台站]|(?:third|another) station\b)[\]】]?|break(?: break)?\b|(?:(?:CQ|QRZ)\b\s*)+)\s*[:：]?\s*',
);
final _generalCall = _pattern(r'^(?:CQ|QRZ)\b');
final _cq = _pattern(r'^CQ\b');
final _nonContact = _pattern(
  r'^(?:未通联|没(?:有)?通联|准备(?:呼叫|通联)|我听到|刚听到|旁听|听到|他(?:的呼号是|说)|(?:I heard|heard|he said|you said)\b|(?:did not|might|will|tried to)\s+(?:work|contact)\b)\s*[:：]?\s*',
);
final _correction = _pattern(
  r'^(?:说错了|我(?:刚才)?说错了|呼号更正|更正(?:为)?|纠正(?:为)?|correction\b|I meant\b)\s*[:：]?\s*',
);
final _target = _pattern(
  r'^(?:我(?:在)?呼叫|呼叫|(?:I am )?calling\b|calling for\b)\s*[:：]?\s*',
);
final _next = _pattern(
  r'^(?:下一(?:台|站)|接下来(?:通联)?|换下一台|next (?:station|contact)\b)\s*[:：]?\s*',
);
final _contact = _pattern(
  r'^(?:对方(?:的)?呼号(?:是|为)?|(?:我)?(?:刚才)?(?:和|跟)?通联(?:了|到)?|(?:I\s+)?(?:worked|contacted)\b|other (?:station|callsign)(?: is)?\b)\s*[:：]?\s*',
);
final _self = _pattern(
  r'(?:我的呼号(?:是|为)?|我方呼号(?:是|为)?|我的电台呼号(?:是|为)?|我是|这里是|本台是|本台呼号(?:是|为)?|\bthis is\b|\bI am\b|\bmy call\s*sign(?: is)?\b|\bmy call(?: is)?\b)\s*[:：]?\s*',
);
final _callTail = _pattern(r'^(?:over\b|QSL\b|73\b|请回答|请讲|完毕)');
final _alternative = _pattern(r'^(?:还是|或者?|和|及|、|or\b|and\b)\s*');
final _closing = _pattern(
  r'^(?:73\b|7\s*/\s*3(?:\s+over)?\.?$|再见|结束通联|signing off\b|QRT\b)',
);
final _rst = RegExp(r'^[1-5][1-9][1-9]?$');
final _by = _pattern(r'\b(?:by|and)\b');
final _fieldAlternative = _pattern(r'\s*(?:或者?|还是|\bor\b)\s*');
const _digit =
    r'(?:[0-9零〇洞一幺二两三四五六七八九拐勾十]|\b(?:one|two|three|four|five|six|seven|eight|nine|niner|NN)\b)';
const _plainReport = '$_digit(?:[ \\t-]*(?:(?:by|and)\\s+)?$_digit){0,3}';
const _slashReport = r'[1-5]\s*/\s*[1-9](?!\s*/)';
const _reportEnd = r'(?![a-z0-9]|\.[0-9]|\s*(?:瓦|元|岁|米|MHz|watts?))';
const _report = '($_slashReport|$_plainReport)$_reportEnd';
const _reports = '$_report(?:\\s*(?:or\\b|或者?|还是|/)\\s*$_report)?';
final _undirectedReport = _pattern(
  '^(?:(?:RST|reports?|信号报告)\\s*[:：]?\\s*)?($_plainReport)$_reportEnd\\s*\$',
);
final _labeledSlashReport = _pattern(
  '^(?:RST|reports?|信号报告)\\s*[:：]?\\s*($_slashReport)$_reportEnd\\s*\$',
);
final _yourReport = _pattern(
  r'^(?:[你您](?:的)?\s*(?:信号(?:报告)?|RST)(?:\s*是)?|(?:我)?给[你您](?:的(?:信号)?报告)?(?:是)?|\byour\s+(?:signal\s+)?(?:RST|report)(?:\s+is)?|\byou(?: are|[’\x27]re)(?:\s+(?:a|coming in at))?)\s*[:：]?\s*'
  '$_reports',
);
final _theirReport = _pattern(
  r'^(?:我(?:发(?:送)?(?:的)?(?:\s*RST)?|给(?:你|您|对方|他)?)(?:(?:的)?(?:信号)?报告)?(?:是)?|发送\s*RST|发(?:\s*RST)?|\b(?:I\s+)?(?:sent|gave|give)(?:\s+(?:RST|you|them))?(?:\s+a)?|TX(?:\s+RST)?)\s*[:：]?\s*'
  '$_reports',
);
final _myReport = _pattern(
  r'^(?:我收(?:到)?|[你您](?:刚才)?给我|(?:他|对方)给我|接收\s*RST|收(?:\s*RST)?|\b(?:I\s+)?(?:received|got)(?:\s+(?:RST|a))?|\b(?:you|they|he|the other station)\s+(?:gave|give|sent)\s+me(?:\s+a)?|RX(?:\s+RST)?)\s*(?:(?:的)?(?:信号)?报告(?:是)?|是)?\s*[:：]?\s*'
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
