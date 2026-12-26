import '../../domain/app_models.dart';
import '../../domain/qso_spoken_values.dart';
import '../qso_transcript_evidence.dart';

RegExp _pattern(String pattern) => RegExp(pattern, caseSensitive: false);

const _digits = '0-9零〇洞一幺二两三四五六七八九拐勾';
final _model = _pattern(
  r'^(?:(八重洲|艾可慕|艾可姆|建伍|泉盛|宝锋|宝峰|威诺|摩托罗拉|Yaesu|Icom|Kenwood|Quansheng|Baofeng|Motorola)\s*)?'
  r'([a-z]{1,10}(?:-[a-z]{1,6})?)([ -]?)(['
  '$_digits'
  r'](?:[ -]?['
  '$_digits'
  r']){0,6})([a-z]{0,4}(?:[-/][a-z0-9]+)?)(?=$|[\s手电台机型款])',
);
final _turnBreak = RegExp(r'[，,。！；;!\n]+|\.(?=\s|$)|(?<=[?？])');
final _interruption = _pattern(
  r'^(?:[\[【]?(?:同频插话|有人插话|插话|第三[台站方]|另一[台站]|third station|another station)|break break\b|CQ\b|QRZ\b)',
);
final _quoted = _pattern(
  r'^(?:你(?:刚才)?说|复述|刚听到|听到|他说|他用|他的|朋友的|你用|你的(?:手台|电台|天线)|You (?:said|use|are using)|Your (?:radio|rig|antenna)|He (?:said|uses)|His\b)',
);
final _ownRadio = _pattern(
  r'^(?:本机|本台(?:的)?(?:手台|电台|设备|天线)|这台(?:接收机|手台)|local (?:radio|receiver)|this receiver)',
);
final _correction = _pattern(
  r'^(?:我(?:刚才)?说错了|说错了|更正|纠正|correction\b|I meant\b)\s*[:：]?\s*',
);
final _antennaParameter = _pattern(
  r'^(?:(?:天线(?:长度|增益|高度)?|长度|增益|架高)(?:是|为)?\s*约?\s*|(?:antenna (?:length|gain|height)(?: is)?|length(?: is)?|gain(?: is)?|height(?: is)?)\s+)\d+(?:\.\d+)?\s*(?:米|厘米|英尺|m|cm|ft|dBi|dBd)(?:\s*(?:长|高|long|high))?$',
);
final _callIntroduction = _pattern(
  r'^(?:(.+?)\s+)?(?:我的呼号(?:是|为)?|这里是|我是|本台是|this is\b|my call(?:sign)? is\b)\s*(.+)',
);
final _introductionCue = _pattern(
  r'我的呼号|这里是|我是|本台是|\bthis is\b|\bmy call(?:sign)? is\b',
);
final _alternativeCall = _pattern(r'^(?:还是|或者|或|和|、|/|\bor\b|\band\b)\s*');
final _invalidAntenna = _pattern(
  r'^(?:什么|哪[个种]|不知道|没有听清|不确定|what|which|unknown|not sure)|(?:吗|么)$',
);
final _transmitPower = _pattern(
  r"^(?:(?:我(?:现在|这边)?(?:正)?(?:用|开|打|发射)|(?:我的)?(?:实际)?发射功率|我(?:现在|这边)?的功率)\s*(?:是|为|用|设在)?\s*|(?:my (?:transmit |output )?power is|(?:I am|I'm) (?:running|transmitting at|using)|I (?:run|transmit at|use))\s+)(.+)$",
);
final _powerChange = _pattern(
  r"^(?:现在(?:改成|改为|调到|降到|升到)|改(?:成|为)|(?:now )?(?:I've |I )?(?:changed|switched|dropped|raised) (?:it )?to)\s*(.+)$",
);
final _powerValue = _pattern(
  r'^(.+?)\s*(毫瓦|千瓦|瓦(?:特)?|milliwatts?|kilowatts?|watts?|mW|kW|W)\s*(?:了|发射|output|on transmit)?$',
);
final _numericPower = _pattern(r'^\d+(?:\.\d+)?$');
final _spokenPowerDigits = _pattern(
  r'^(?:['
  '$_digits'
  r'十百千 ]+|[a-z]+(?:\s+[a-z]+)*)$',
);
final _spokenDecimal = _pattern(r'\s*(?:点|\bpoint\b)\s*');
final _excludedPower = _pattern(
  r'(?:额定|最大|最高|耐受|承受|峰值|天线|要不要|可以|能到|能用|如果|\b(?:rated|rating|max(?:imum)?|peak|antenna|could|can|would|up to)\b)',
);

final _fields = <QsoFieldKey, RegExp>{
  QsoFieldKey.qth: _pattern(
    r"^(?:我(?:现在)?在|我的(?:QTH|位置)(?:是|在)?|my QTH is\s+|I am in\s+|I['’]m in\s+)(.{2,36})$",
  ),
  QsoFieldKey.rig: _pattern(
    r"^(?:我(?:现在)?用(?:的是|的)?|用(?:的是)?|(?:我的)?(?:手台|电台|设备|机型)(?:是|用|为)|my (?:radio|rig) is\s+|I(?:['’]m using| use| am using)\s+)\s*(.+)$",
  ),
  QsoFieldKey.antenna: _pattern(
    r'^(?:(?:我的)?天线(?:是|用(?:的是)?|为)|(?:my |the )?antenna is\s+)\s*(.{2,60})$|^((?:原装|自制|车载|室外).{0,20}天线)$',
  ),
  QsoFieldKey.receivedRst: _pattern(
    r'^(?:(?:我)?给(?:你|您)(?:的(?:信号)?报告)?(?:是)?|you are(?: a)?\s+|your report is\s+)\s*([1-5一二三四五]\s*[1-9一二三四五六七八九](?:[1-9])?|five[ -]+nine)',
  ),
  QsoFieldKey.sentRst: _pattern(
    r'^(?:你(?:刚才)?给我(?:的(?:信号)?报告)?(?:是)?|you gave me(?: a)?\s+)\s*([1-5一二三四五]\s*[1-9一二三四五六七八九](?:[1-9])?|five[ -]+nine)',
  ),
};

/// Rebuilds evidence for one recording. Only the cockpit overlays the latest
/// partial. Mixed microphone audio requires a speaker label or a callsign.
QsoDraft applyVrn76Counterparty(
  QsoDraft draft,
  Iterable<TranscriptSegment> segments, {
  required Set<String> ignoredCallsigns,
}) {
  if (draft.status == LogStatus.confirmed ||
      draft.status == LogStatus.exported) {
    return draft;
  }
  final turns = segments.toList();
  final evidence = QsoTranscriptEvidence(
    turns,
    ownIdentities: ignoredCallsigns,
    radioAudio: true,
  );
  final callsign = evidence.field(QsoFieldKey.callsign);
  final peer =
      !_locked(draft.callsign) ||
      callsignsMatch(draft.callsign.value, callsign.value);
  QsoField<String> applyReport(QsoFieldKey key, QsoField<String> existing) {
    if (_locked(existing)) return existing;
    final field = evidence.field(key);
    return peer ? field : field.copyWith(value: '', confidence: 0.5);
  }

  final ancillary = readCounterparty(
    draft,
    turns,
    ignoredCallsigns: ignoredCallsigns,
    requireAddress: true,
  ).draft;
  return ancillary.copyWith(
    callsign: _locked(draft.callsign) ? draft.callsign : callsign,
    sentRst: applyReport(QsoFieldKey.sentRst, draft.sentRst),
    receivedRst: applyReport(QsoFieldKey.receivedRst, draft.receivedRst),
  );
}

({QsoDraft draft, QsoField<String>? transmitPower}) readCounterparty(
  QsoDraft draft,
  Iterable<TranscriptSegment> segments, {
  required Set<String> ignoredCallsigns,
  bool receiveOnly = true,
  bool includePartial = false,
  bool requireAddress = false,
}) {
  if (requireAddress) {
    final addressed = <String, List<TranscriptSegment>>{};
    final unaddressed = <String>{};
    var ambiguous = false;
    var afterAddress = false;
    for (final turn in segments) {
      if (!turn.isFinal || turn.speaker != TranscriptSpeaker.channelReceive) {
        continue;
      }
      for (final raw in turn.text.split(_turnBreak)) {
        final clause = raw.trim();
        if (clause.isEmpty) continue;
        if (_alternativeCall.firstMatch(clause) case final alternative?
            when afterAddress) {
          ambiguous |=
              readSpokenCallsign(clause.substring(alternative.end)) != null;
        }
        afterAddress = false;
        final cue = _callIntroduction.firstMatch(clause);
        if (cue == null) continue;
        final address = cue.group(1);
        if (address != null) {
          final target = readSpokenCallsign(address);
          if (target == null ||
              target.$2 != address.length ||
              !callsignIdentities(target.$1).any(ignoredCallsigns.contains)) {
            continue;
          }
          afterAddress = true;
        }
        final call = _reportedCall(clause);
        if (call == null) {
          ambiguous |= afterAddress;
          continue;
        }
        if (callsignIdentities(call).any(ignoredCallsigns.contains)) continue;
        if (address == null) {
          unaddressed.add(call);
          continue;
        }
        final key =
            addressed.keys
                .where((value) => callsignsMatch(value, call))
                .firstOrNull ??
            call;
        (addressed[key] ??= []).add(
          turn.copyWith(text: clause, speaker: TranscriptSpeaker.other),
        );
      }
    }
    final unique = !ambiguous && addressed.length == 1
        ? addressed.keys.single
        : '';
    segments =
        unique.isNotEmpty &&
            unaddressed.every((call) => callsignsMatch(call, unique)) &&
            (!_locked(draft.callsign) ||
                callsignsMatch(draft.callsign.value, unique))
        ? addressed.values.single
        : const [];
    includePartial = false;
  }
  final values = <QsoFieldKey, QsoField<String>>{};
  var blocked = false;
  for (final segment in segments) {
    if ((!includePartial && !segment.isFinal) ||
        segment.speaker == TranscriptSpeaker.self) {
      continue;
    }
    var attributed = segment.speaker == TranscriptSpeaker.other;
    var correction = false;
    for (final raw in segment.text.split(_turnBreak)) {
      var clause = raw.trim();
      if (clause.endsWith('?') || clause.endsWith('？')) continue;
      if (_interruption.hasMatch(clause) || _ownRadio.hasMatch(clause)) {
        blocked = true;
        break;
      }
      if (_quoted.hasMatch(clause)) break;
      if (_correction.firstMatch(clause) case final cue?) {
        correction = true;
        clause = clause.substring(cue.end).trim();
      }
      if (clause.isEmpty) continue;
      if (_callIntroduction.firstMatch(clause) case final cue?) {
        final address = cue.group(1);
        if (address != null &&
            readSpokenCallsign(address)?.$2 != address.length) {
          break;
        }
        final call = readSpokenCallsign(cue.group(2)!);
        if (call == null) continue;
        if (callsignIdentities(call.$1).any(ignoredCallsigns.contains)) {
          blocked = true;
          break;
        }
        final previous = values[QsoFieldKey.callsign];
        final locked = _locked(draft.callsign);
        final expected = locked ? draft.callsign.value : previous?.value;
        blocked =
            expected != null &&
            expected.isNotEmpty &&
            !callsignsMatch(expected, call.$1) &&
            (!correction || locked);
        if (blocked) {
          if (previous != null) {
            values[QsoFieldKey.callsign] = previous.copyWith(
              confidence: 0.45,
              sourceText: _joinEvidence(previous.sourceText, segment.text),
            );
          }
          break;
        }
        attributed = receiveOnly || attributed || ignoredCallsigns.isNotEmpty;
        if (attributed) {
          _record(
            values,
            QsoFieldKey.callsign,
            call.$1,
            segment.text,
            correction,
          );
        }
        correction = false;
        clause = cue.group(2)!.substring(call.$2).trim();
      }
      if (blocked || (!receiveOnly && !attributed)) continue;
      final previousPower = values[QsoFieldKey.power];
      final changedPower = previousPower == null
          ? null
          : _powerChange.firstMatch(clause);
      final reportedPower = _transmitPower.firstMatch(clause);
      final powerText =
          changedPower?.group(1) ??
          reportedPower?.group(1) ??
          (correction && previousPower != null ? clause : null);
      if (powerText != null && !_excludedPower.hasMatch(clause)) {
        final power = _readPower(powerText);
        if (power != null) {
          _record(
            values,
            QsoFieldKey.power,
            power,
            segment.text,
            correction || changedPower != null,
          );
          correction = false;
          continue;
        }
      }
      final antenna = values[QsoFieldKey.antenna];
      if (antenna != null && _antennaParameter.hasMatch(clause)) {
        if (!antenna.value.split(' · ').contains(clause)) {
          values[QsoFieldKey.antenna] = antenna.copyWith(
            value: '${antenna.value} · $clause',
            sourceText: _joinEvidence(antenna.sourceText, segment.text),
          );
        }
        continue;
      }
      for (final entry in _fields.entries) {
        if (requireAddress &&
            (entry.key == QsoFieldKey.sentRst ||
                entry.key == QsoFieldKey.receivedRst)) {
          continue;
        }
        final match = entry.value.firstMatch(clause);
        final captured =
            match?.group(1) ??
            (entry.key == QsoFieldKey.antenna ? match?.group(2) : null);
        final value = switch (entry.key) {
          QsoFieldKey.rig => _radioModel(
            captured ?? (correction ? clause : ''),
          ),
          QsoFieldKey.antenna when _invalidAntenna.hasMatch(captured ?? '') =>
            null,
          QsoFieldKey.receivedRst || QsoFieldKey.sentRst =>
            captured == null
                ? null
                : readRadioNumber(captured.replaceAll('-', ' ')),
          _ => captured?.trim(),
        };
        if (value == null) continue;
        _record(values, entry.key, value, segment.text, correction);
        correction = false;
        break;
      }
    }
  }

  QsoField<String>? field(
    QsoFieldKey key,
    QsoField<String>? existing, {
    bool keepOnMicrophone = false,
  }) => _locked(existing)
      ? existing
      : values[key] ??
            ((receiveOnly && includePartial || !receiveOnly && keepOnMicrophone)
                ? existing
                : null);

  const blank = QsoField(value: '', confidence: 0.2);
  final qth = field(QsoFieldKey.qth, draft.qth, keepOnMicrophone: true);
  final rig = field(QsoFieldKey.rig, draft.rig);
  final antenna = field(QsoFieldKey.antenna, draft.antenna);
  return (
    draft: draft.copyWith(
      callsign:
          field(QsoFieldKey.callsign, draft.callsign, keepOnMicrophone: true) ??
          blank,
      qth: qth,
      clearQth: qth == null,
      rig: rig,
      clearRig: rig == null,
      antenna: antenna,
      clearAntenna: antenna == null,
      sentRst:
          field(QsoFieldKey.sentRst, draft.sentRst, keepOnMicrophone: true) ??
          blank,
      receivedRst:
          field(
            QsoFieldKey.receivedRst,
            draft.receivedRst,
            keepOnMicrophone: true,
          ) ??
          blank,
    ),
    transmitPower: values[QsoFieldKey.power],
  );
}

String? radioReportedCallsign(TranscriptSegment turn) {
  if (turn.speaker != TranscriptSpeaker.channelReceive) return null;
  final calls = <String>{};
  for (final raw in turn.text.split(_turnBreak)) {
    final clause = raw.trim();
    if (_alternativeCall.firstMatch(clause) case final alternative?
        when calls.isNotEmpty &&
            readSpokenCallsign(clause.substring(alternative.end)) != null) {
      return null;
    }
    if (!_callIntroduction.hasMatch(clause)) continue;
    final call = _reportedCall(clause);
    if (call == null) return null;
    if (!calls.any((prior) => callsignsMatch(prior, call))) calls.add(call);
  }
  return calls.length == 1 ? calls.single : null;
}

String? _reportedCall(String text) {
  if (_quoted.hasMatch(text) || _interruption.hasMatch(text)) return null;
  if (_introductionCue.allMatches(text).length != 1) return null;
  final cue = _callIntroduction.firstMatch(text);
  if (cue == null) return null;
  final address = cue.group(1);
  if (address != null && readSpokenCallsign(address)?.$2 != address.length) {
    return null;
  }
  final report = cue.group(2)!;
  final call = readSpokenCallsign(report);
  if (call == null) return null;
  final tail = report.substring(call.$2).trimLeft();
  if (readSpokenCallsign(tail) != null || _alternativeCall.hasMatch(tail)) {
    return null;
  }
  return call.$1;
}

bool _locked(QsoField<String>? field) =>
    field?.userEdited == true || field?.reviewed == true;

String? _radioModel(String raw) {
  final match = _model.firstMatch(raw);
  if (match == null) return null;
  final digits = readRadioNumber(match.group(4)!);
  if (digits == null) return null;
  final separator = match.group(3)!.isEmpty ? '' : '-';
  final model =
      '${match.group(2)!.toUpperCase()}$separator$digits${match.group(5)!.toUpperCase()}';
  return [?match.group(1), model].join(' ');
}

String? _readPower(String raw) {
  final match = _powerValue.firstMatch(raw.trim());
  if (match == null) return null;
  final number = match.group(1)!.trim();
  String? amount;
  if (_numericPower.hasMatch(number)) {
    amount = number;
  } else {
    final parts = number.split(_spokenDecimal);
    if (parts.length > 2 || !parts.every(_spokenPowerDigits.hasMatch)) {
      return null;
    }
    final digits = parts.map(readRadioNumber).toList();
    if (!digits.contains(null)) amount = digits.join('.');
  }
  if (amount == null || double.parse(amount) <= 0) return null;
  final unit = switch (match.group(2)!.toLowerCase()) {
    '毫瓦' || 'mw' || 'milliwatt' || 'milliwatts' => 'mW',
    '千瓦' || 'kw' || 'kilowatt' || 'kilowatts' => 'kW',
    _ => 'W',
  };
  return '$amount $unit';
}

double _powerInWatts(String power) {
  final parts = power.split(' ');
  final amount = double.parse(parts.first);
  return switch (parts.last) {
    'mW' => amount / 1000,
    'kW' => amount * 1000,
    _ => amount,
  };
}

void _record(
  Map<QsoFieldKey, QsoField<String>> values,
  QsoFieldKey key,
  String value,
  String source,
  bool correction,
) {
  final before = values[key];
  if (before == null || correction) {
    values[key] = QsoField(
      value: value,
      confidence: 0.7,
      sourceText: _joinEvidence(correction ? before?.sourceText : null, source),
    );
  } else if (key == QsoFieldKey.power
      ? _powerInWatts(before.value) != _powerInWatts(value)
      : before.value.toLowerCase() != value.toLowerCase()) {
    values[key] = before.copyWith(
      confidence: 0.45,
      sourceText: _joinEvidence(before.sourceText, source),
    );
  }
}

String _joinEvidence(String? previous, String current) =>
    previous == null || previous.split('\n').contains(current)
    ? previous ?? current
    : '$previous\n$current';
