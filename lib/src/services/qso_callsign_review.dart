import '../domain/app_models.dart';
import '../domain/qso_spoken_values.dart';
import 'qso_segment_review.dart';
import 'qso_transcript_evidence.dart';
import 'transcript_timeline.dart';

typedef CallsignReviewSource = ({
  String excerpt,
  Duration? start,
  Duration? end,
});

typedef CallsignReviewCandidate = ({
  String callsign,
  List<CallsignReviewSource> sources,
});

({bool needsSplit, List<CallsignReviewCandidate> candidates}) callsignReview(
  QsoDraft draft, {
  required String ownCallsign,
  Set<String> ownIdentities = const {},
}) {
  final range = draft.recordingRange;
  final turns = _callsignReviewTurns(draft).where((turn) {
    if (range == null || turn.isRadioTransmitMarker) return true;
    return hasSpeechWindow(turn) &&
        turn.startOffset! >= Duration(milliseconds: range.startMs) &&
        turn.endOffset! <= Duration(milliseconds: range.endMs);
  }).toList();
  final own = {...callsignIdentities(ownCallsign), ...ownIdentities};
  final evidence = QsoTranscriptEvidence(
    turns,
    ownIdentities: own,
    radioAudio: draft.vrn76Audio,
  );
  if (evidence.boundaries.isNotEmpty) {
    return (needsSplit: true, candidates: const []);
  }

  final continuationTurns = {
    for (final call in evidence.calls)
      if (call.role == QsoCallRole.counterparty &&
          call.continuationTurn != null)
        (call.value, call.turn, call.excerpt): call.continuationTurn!,
  };
  final observations = <String, List<CallsignReviewSource>>{};
  for (final item in evidence.explicitCallsigns) {
    if (callsignIdentities(item.value).any(own.contains)) continue;
    final turn = turns[item.turn];
    final last =
        turns[continuationTurns[(item.value, item.turn, item.excerpt)] ??
            item.turn];
    final timed = hasSpeechWindow(turn) && hasSpeechWindow(last);
    (observations[item.value] ??= []).add((
      excerpt: item.excerpt,
      start: timed ? turn.startOffset : null,
      end: timed ? last.endOffset : null,
    ));
  }
  final candidates = [
    for (final entry in observations.entries)
      (callsign: entry.key, sources: _independentSources(entry.value)),
  ];
  final originalOrder = {
    for (final (i, call) in observations.keys.indexed) call: i,
  };
  candidates.sort((a, b) {
    final count = b.sources.length.compareTo(a.sources.length);
    return count != 0
        ? count
        : originalOrder[a.callsign]!.compareTo(originalOrder[b.callsign]!);
  });
  return (needsSplit: false, candidates: candidates);
}

List<CallsignReviewSource> callsignReviewSpeech(QsoDraft draft) => [
  for (final turn in _callsignReviewTurns(draft))
    if (turn.hasText &&
        hasSpeechWindow(turn) &&
        isRecordingSpeechWindow(draft, (turn.startOffset!, turn.endOffset!)))
      (excerpt: turn.text, start: turn.startOffset, end: turn.endOffset),
];

List<TranscriptSegment> _callsignReviewTurns(QsoDraft draft) =>
    recordingReviewTurns(
      draft.copyWith(
        transcriptSegments: draft.transcriptSegments
            .where((turn) => turn.isFinal || turn.isRadioTransmitMarker)
            .toList(),
      ),
    );

List<CallsignReviewSource> _independentSources(
  List<CallsignReviewSource> items,
) {
  final timed = items.where((item) => item.start != null).toList()
    ..sort((a, b) {
      final start = a.start!.compareTo(b.start!);
      return start != 0 ? start : a.end!.compareTo(b.end!);
    });
  if (timed.isEmpty) return [items.first];

  // A connected set of overlapping windows may describe a single utterance.
  // Keep one original excerpt and window from that set for playback.
  final independent = <CallsignReviewSource>[];
  Duration? end;
  for (final item in timed) {
    if (end == null || item.start! >= end) {
      independent.add(item);
      end = item.end;
    } else if (item.end! > end) {
      end = item.end;
    }
  }
  return independent;
}
