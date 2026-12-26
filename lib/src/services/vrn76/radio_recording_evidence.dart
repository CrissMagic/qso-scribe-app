import '../../domain/app_models.dart';
import '../../domain/service_contracts.dart';

enum RadioDirection { unknown, idle, receive, transmit, overlap }

/// Offsets for TX markers are elapsed recording time, independent of WAV
/// offsets. The radio can report TX without supplying any microphone audio.
class RadioRecordingEvidence {
  RadioRecordingEvidence(this.startedAt);

  final DateTime startedAt;
  final _markers = <TranscriptSegment>[];
  Duration? _txStart;
  Duration? _txDeadline;
  Duration? _txAudioOffset;
  bool _hasPcm = false;
  bool _receiveOnly = true;

  void observePcm(bool received) {
    _hasPcm = true;
    _receiveOnly &= received;
  }

  void observeDirection(
    RadioDirection direction,
    DateTime now, {
    DateTime? validUntil,
    Duration? audioOffset,
  }) {
    final offset = now.difference(startedAt);
    final transmitting =
        direction == RadioDirection.transmit ||
        direction == RadioDirection.overlap;
    if (!transmitting || (_txDeadline != null && offset > _txDeadline!)) {
      if (_openMarker(offset) case final marker?) _markers.add(marker);
      _txStart = null;
      _txDeadline = null;
      _txAudioOffset = null;
    }
    if (transmitting) {
      if (_txStart == null) {
        _txStart = offset.isNegative ? Duration.zero : offset;
        _txAudioOffset = audioOffset;
      }
      _txDeadline = validUntil?.difference(startedAt);
    }
  }

  List<TranscriptSegment> snapshot(DateTime now, {bool includeProof = false}) {
    final end = now.difference(startedAt);
    return [
      ..._markers,
      ?_openMarker(end),
      if (includeProof && _hasPcm && _receiveOnly)
        const TranscriptSegment(
          speaker: TranscriptSpeaker.channelReceive,
          text: '',
          isFinal: true,
        ),
    ];
  }

  TranscriptSegment? _openMarker(Duration end) {
    final start = _txStart;
    if (start == null) return null;
    if (_txDeadline case final deadline? when deadline < end) end = deadline;
    if (end <= start) return null;
    return TranscriptSegment(
      id: 'tx_${startedAt.microsecondsSinceEpoch}_${start.inMicroseconds}',
      speaker: TranscriptSpeaker.localTransmit,
      text: '',
      isFinal: true,
      startOffset: start,
      endOffset: end,
      duration: end - start,
      recordingAudioOffset: _txAudioOffset,
    );
  }
}

/// Providers can emit a result after the radio changes direction. Attribute
/// only against the PCM already offered to that provider, never current RF
/// state. Untimed results from a mixed/unknown input stay unassigned.
class RadioSubtitleEvidence {
  bool _hasPcm = false;
  bool _receiveOnly = true;
  Duration? _nextResultOffset;
  Duration? _lastOfferedOffset;

  void offer(AudioFrame frame) {
    _hasPcm = true;
    _receiveOnly &= frame.radioReceived;
    _lastOfferedOffset = frame.recordingAudioOffset;
    _nextResultOffset ??= _lastOfferedOffset;
  }

  TranscriptSegment attribute(TranscriptSegment result) {
    final marked = result.copyWith(
      speaker: speaker,
      recordingAudioOffset: _nextResultOffset ?? _lastOfferedOffset,
    );
    if (result.isFinal && result.hasText) _nextResultOffset = null;
    return marked;
  }

  bool get hasPcm => _hasPcm;

  TranscriptSpeaker get speaker => _hasPcm && _receiveOnly
      ? TranscriptSpeaker.channelReceive
      : TranscriptSpeaker.radioUncertain;
}

List<TranscriptSegment> attributeRecordedRadio(
  List<TranscriptSegment> transcript,
  List<TranscriptSegment> evidence,
) {
  final verified = evidence.any((turn) => turn.isRadioReceptionProof);
  return orderRadioTranscript([
    for (final turn in transcript)
      if (turn.hasText)
        turn.copyWith(
          speaker: verified
              ? TranscriptSpeaker.channelReceive
              : TranscriptSpeaker.radioUncertain,
        ),
    ...evidence.where(
      (turn) => turn.isRadioTransmitMarker || turn.isRadioReceptionProof,
    ),
  ]);
}

/// Compare positions in the WAV, never elapsed TX time against ASR time.
/// Rows without a comparable position (including v31 TX) retain their slots.
List<TranscriptSegment> orderRadioTranscript(List<TranscriptSegment> turns) {
  final hasTransmit = turns.any((turn) => turn.isRadioTransmitMarker);
  Duration? position(TranscriptSegment turn) => turn.isRadioTransmitMarker
      ? turn.recordingAudioOffset
      : turn.startOffset ?? (hasTransmit ? turn.recordingAudioOffset : null);

  final positioned =
      [
        for (final (index, turn) in turns.indexed)
          if (position(turn) case final offset?) (index, turn, offset),
      ]..sort((a, b) {
        final byOffset = a.$3.compareTo(b.$3);
        if (byOffset != 0) return byOffset;
        if (a.$2.isRadioTransmitMarker != b.$2.isRadioTransmitMarker) {
          return a.$2.isRadioTransmitMarker ? -1 : 1;
        }
        return a.$1.compareTo(b.$1);
      });
  var index = 0;
  return [
    for (final turn in turns)
      if (position(turn) == null) turn else positioned[index++].$2,
  ];
}
