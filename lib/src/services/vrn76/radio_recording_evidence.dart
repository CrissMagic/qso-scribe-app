import '../../domain/app_models.dart';

enum RadioDirection { unknown, idle, receive, transmit, overlap }

/// Offsets for TX markers are elapsed recording time, independent of WAV
/// offsets. The radio can report TX without supplying any microphone audio.
class RadioRecordingEvidence {
  RadioRecordingEvidence(this.startedAt);

  final DateTime startedAt;
  final _markers = <TranscriptSegment>[];
  Duration? _txStart;
  bool _hasPcm = false;
  bool _receiveOnly = true;

  void observePcm(bool received) {
    _hasPcm = true;
    _receiveOnly &= received;
  }

  void observeDirection(RadioDirection direction, DateTime now) {
    final offset = now.difference(startedAt);
    if (direction == RadioDirection.transmit ||
        direction == RadioDirection.overlap) {
      _txStart ??= offset.isNegative ? Duration.zero : offset;
    } else if (_txStart case final start?) {
      if (offset > start) _markers.add(_tx(start, offset));
      _txStart = null;
    }
  }

  List<TranscriptSegment> snapshot(DateTime now, {bool includeProof = false}) {
    final end = now.difference(startedAt);
    return [
      ..._markers,
      if (_txStart case final start? when end > start) _tx(start, end),
      if (includeProof && _hasPcm && _receiveOnly)
        const TranscriptSegment(
          speaker: TranscriptSpeaker.channelReceive,
          text: '',
          isFinal: true,
        ),
    ];
  }

  TranscriptSegment _tx(Duration start, Duration end) => TranscriptSegment(
    speaker: TranscriptSpeaker.localTransmit,
    text: '',
    isFinal: true,
    startOffset: start,
    endOffset: end,
    duration: end - start,
  );
}

/// Providers can emit a result after the radio changes direction. Attribute
/// only against the PCM already offered to that provider, never current RF
/// state. Untimed results from a mixed/unknown input stay unassigned.
class RadioSubtitleEvidence {
  bool _hasPcm = false;
  bool _receiveOnly = true;

  void offer(bool received) {
    _hasPcm = true;
    _receiveOnly &= received;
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
  return [
    for (final turn in transcript)
      if (turn.hasText)
        turn.copyWith(
          speaker: verified
              ? TranscriptSpeaker.channelReceive
              : TranscriptSpeaker.radioUncertain,
        ),
    ...evidence.where((turn) => turn.isRadioTransmitMarker),
  ];
}
