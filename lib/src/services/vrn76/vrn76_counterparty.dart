import '../../domain/app_models.dart';

final _fields = <QsoFieldKey, RegExp>{
  QsoFieldKey.callsign: RegExp(
    r'(?:我的呼号(?:是|为)?|这里是|我是|本台是|this is\s+|my call(?:sign)? is\s+)([a-z]{1,3}[0-9][a-z0-9]{1,5}(?:/[a-z0-9]+)?)',
    caseSensitive: false,
  ),
  QsoFieldKey.qth: RegExp(
    r'(?:我(?:现在)?在|我的(?:QTH|位置)(?:是|在)?|my QTH is\s+|I am in\s+|I.m in\s+)([^，。！？；,.;!?\n]{2,36})',
    caseSensitive: false,
  ),
  QsoFieldKey.rig: RegExp(
    r'(?:我(?:现在)?用(?:的是|的)?|(?:^|[，,。]\s*)用(?:的是)?|我的(?:手台|电台|设备)(?:是|用)\s*|my (?:radio|rig) is\s+|I.m using\s+)\s*([a-z]{1,10}[ -]?\d[a-z0-9-]{0,13})',
    caseSensitive: false,
  ),
  QsoFieldKey.antenna: RegExp(
    r'(?:我的天线(?:是|用)|天线(?:是|用)|my antenna is\s+)([^，。！？；,.;!?\n]{2,36})|(?:^|[，,。]\s*)((?:原装|自制|车载|室外)[^，。！？；,;!?\n]{0,20}天线)',
    caseSensitive: false,
  ),
  QsoFieldKey.receivedRst: RegExp(
    r'(?:给(?:你|您)(?:的(?:信号)?报告)?(?:是)?|you are(?: a)?\s+|your report is\s+)\s*(五\s*[一二三四五六七八九]|5\s*[1-9](?:[1-9])?|five[ -]+nine)',
    caseSensitive: false,
  ),
  QsoFieldKey.sentRst: RegExp(
    r'(?:你(?:刚才)?给我(?:的(?:信号)?报告)?(?:是)?|you gave me(?: a)?\s+)\s*(五\s*[一二三四五六七八九]|5\s*[1-9](?:[1-9])?|five[ -]+nine)',
    caseSensitive: false,
  ),
};

/// Finalized segments from the current recording only. Unattributed phrases
/// need either first-person phrasing, a directed report, or an adjacent
/// first-person clause. The radio's identity is never evidence for a field.
QsoDraft applyVrn76Counterparty(
  QsoDraft draft,
  Iterable<TranscriptSegment> segments, {
  required Set<String> ignoredCallsigns,
}) {
  final values = <QsoFieldKey, QsoField<String>>{};
  var pauseAtOtherCall = false;
  for (final segment in segments) {
    if (!segment.isFinal || segment.speaker == TranscriptSpeaker.self) continue;
    final text = segment.text.trim().replaceAll(
      RegExp(r'(?<=\p{Script=Han})\s+|\s+(?=\p{Script=Han})', unicode: true),
      '',
    );
    if (text.isEmpty) continue;
    final correction = RegExp(
      r'更正|说错|纠正|correction|I meant',
      caseSensitive: false,
    ).firstMatch(text);
    final utterance = correction == null
        ? text
        : text.substring(correction.end);
    final fields = <QsoFieldKey, String>{};
    for (final entry in _fields.entries) {
      final match = entry.value.firstMatch(utterance);
      final value =
          match?.group(1) ??
          (entry.key == QsoFieldKey.antenna ? match?.group(2) : null);
      if (value == null) continue;
      fields[entry.key] = _normalize(entry.key, value.trim());
    }
    final explicitCall = fields[QsoFieldKey.callsign];
    final priorCall = values[QsoFieldKey.callsign];
    if (explicitCall != null) {
      if (ignoredCallsigns.contains(explicitCall.split('/').first)) {
        pauseAtOtherCall = true;
        continue;
      }
      pauseAtOtherCall =
          priorCall != null &&
          explicitCall != priorCall.value &&
          correction == null;
      if (pauseAtOtherCall) {
        values[QsoFieldKey.callsign] = priorCall.copyWith(
          confidence: 0.45,
          sourceText: _joinEvidence(priorCall.sourceText, text),
        );
      }
    }
    if (pauseAtOtherCall) continue;
    final context =
        segment.speaker == TranscriptSpeaker.other ||
        fields.keys.any(
          (field) => field != QsoFieldKey.antenna && field != QsoFieldKey.rig,
        ) ||
        RegExp(
          r'我用|我的|\bmy\b|\bI.m using',
          caseSensitive: false,
        ).hasMatch(utterance);
    if (!context) continue;
    for (final entry in fields.entries) {
      final before = values[entry.key];
      if (before == null || correction != null) {
        values[entry.key] = QsoField(
          value: entry.value,
          confidence: 0.7,
          sourceText: _joinEvidence(
            correction != null ? before?.sourceText : null,
            text,
          ),
        );
      } else if (before.value.toLowerCase() != entry.value.toLowerCase()) {
        values[entry.key] = before.copyWith(
          confidence: 0.45,
          sourceText: _joinEvidence(before.sourceText, text),
        );
      }
    }
  }

  QsoField<String>? field(QsoFieldKey key, QsoField<String>? existing) {
    return existing?.userEdited == true || existing?.reviewed == true
        ? existing
        : values[key];
  }

  const blank = QsoField(value: '', confidence: 0.2);
  final name = field(QsoFieldKey.qth, draft.qth);
  final rig = field(QsoFieldKey.rig, draft.rig);
  final antenna = field(QsoFieldKey.antenna, draft.antenna);
  return draft.copyWith(
    callsign: field(QsoFieldKey.callsign, draft.callsign) ?? blank,
    qth: name,
    clearQth: name == null,
    rig: rig,
    clearRig: rig == null,
    antenna: antenna,
    clearAntenna: antenna == null,
    sentRst: field(QsoFieldKey.sentRst, draft.sentRst) ?? blank,
    receivedRst: field(QsoFieldKey.receivedRst, draft.receivedRst) ?? blank,
  );
}

String _joinEvidence(String? previous, String current) =>
    previous == null || previous.contains(current)
    ? previous ?? current
    : '$previous\n$current';

String _normalize(QsoFieldKey field, String value) {
  if (field == QsoFieldKey.callsign) return value.toUpperCase();
  if (field != QsoFieldKey.sentRst && field != QsoFieldKey.receivedRst) {
    return value;
  }
  if (value.toLowerCase().startsWith('five')) return '59';
  final digits = value.replaceAll(RegExp(r'\s+'), '');
  return digits.startsWith('五')
      ? '5${'零一二三四五六七八九'.indexOf(digits[1])}'
      : digits;
}
