import '../../domain/app_models.dart';
import '../../domain/qso_spoken_values.dart';

RegExp _pattern(String pattern) => RegExp(pattern, caseSensitive: false);

const _digits = '0-9零〇洞一幺二两三四五六七八九拐勾';
final _model = _pattern(
  r'^(?:(八重洲|艾可慕|艾可姆|建伍|泉盛|宝锋|宝峰|威诺|摩托罗拉|Yaesu|Icom|Kenwood|Quansheng|Baofeng|Motorola)\s*)?'
  r'([a-z]{1,10})([ -]?)(['
  '$_digits'
  r'](?:[ -]?['
  '$_digits'
  r']){0,6})([a-z]{0,4}(?:[-/][a-z0-9]+)?)(?=$|[\s手电台机型款])',
);
final _turnBreak = RegExp(r'[，,。！？；;!?\n]+|\.(?=\s|$)');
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
  r'^(?:(?:天线(?:长度|增益|高度)?|长度|增益|架高)(?:是|为)?\s*约?\s*|约|(?:antenna (?:length|gain|height)(?: is)?|length(?: is)?|gain(?: is)?|height(?: is)?|about)\s+)?\d+(?:\.\d+)?\s*(?:米|厘米|英尺|m|cm|ft|dBi|dBd)(?:\s*(?:长|高|long|high))?$',
);
final _callIntroduction = _pattern(
  r'^(?:(.+?)\s+)?(?:我的呼号(?:是|为)?|这里是|我是|本台是|this is\b|my call(?:sign)? is\b)\s*(.+)',
);
final _invalidAntenna = _pattern(
  r'^(?:什么|哪[个种]|不知道|没有听清|不确定|what|which|unknown|not sure)|(?:吗|么)$',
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
  bool receiveOnly = true,
  bool includePartial = false,
}) {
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
  return draft.copyWith(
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
  );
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
  return [if (match.group(1) case final brand?) brand, model].join(' ');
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
  } else if (before.value.toLowerCase() != value.toLowerCase()) {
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
