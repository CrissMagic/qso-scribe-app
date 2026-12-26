import '../domain/app_models.dart';
import 'vrn76/radio_recording_evidence.dart';

final _silence = RegExp(
  r'\[\s*(?:blank_audio|no[ _-]?speech|silence|静音|无语音)\s*\]|'
  r'\(\s*(?:silence|静音|无语音)\s*\)|<\|(?:nospeech|no_speech)\|>',
  caseSensitive: false,
);
final _onlyPunctuation = RegExp(r'^[\s.。…，,、!?！？-]+$');
final _space = RegExp(r'\s+');

/// Silence tokens may appear on their own or beside actual model text.
/// Keep the original text for any result that contains speech.
bool isTranscriptSilence(String text) {
  final remaining = text.replaceAll(_silence, '').trim();
  return remaining.isEmpty || _onlyPunctuation.hasMatch(remaining);
}

bool hasSpeechWindow(TranscriptSegment turn) {
  final start = turn.startOffset;
  final end = turn.endOffset;
  return !turn.isRadioTransmitMarker &&
      start != null &&
      end != null &&
      !start.isNegative &&
      end > start;
}

bool sameTranscriptText(TranscriptSegment left, TranscriptSegment right) =>
    left.text.trim().replaceAll(_space, ' ') ==
    right.text.trim().replaceAll(_space, ' ');

bool isRepeatedResult(TranscriptSegment prior, TranscriptSegment incoming) {
  if (incoming.id != null && prior.id == incoming.id) return true;
  if (!hasSpeechWindow(prior) || !hasSpeechWindow(incoming)) return false;
  return prior.speaker == incoming.speaker &&
      prior.startOffset == incoming.startOffset &&
      prior.endOffset == incoming.endOffset &&
      sameTranscriptText(prior, incoming);
}

/// The WAV positions come from the recognizer. An invalid result stays
/// readable without manufacturing a playback window or a split point.
List<TranscriptSegment> normalizeRecordingTranscript(
  Iterable<TranscriptSegment> incoming,
) {
  final retained = <TranscriptSegment>[];
  for (final turn in incoming) {
    if (turn.isRadioTransmitMarker ||
        turn.isRadioReceptionProof ||
        turn.errorMessage != null && !turn.hasText) {
      retained.add(turn);
      continue;
    }
    if (isTranscriptSilence(turn.text)) continue;
    if (retained.any((prior) => isRepeatedResult(prior, turn))) continue;
    retained.add(
      hasSpeechWindow(turn) ? turn : turn.copyWith(clearTiming: true),
    );
  }
  return orderRadioTranscript(retained);
}
