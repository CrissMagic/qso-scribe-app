import '../domain/app_models.dart';
import '../domain/qso_contest.dart';
import '../domain/qso_spoken_values.dart';
import 'qso_transcript_evidence.dart';
import 'review_audio_clip.dart';
import 'transcript_timeline.dart';
import 'vrn76/radio_recording_evidence.dart';
import 'vrn76/vrn76_counterparty.dart';

List<TranscriptSegment> recordingReviewTurns(QsoDraft draft) {
  final retained = normalizeRecordingTranscript(draft.transcriptSegments);
  if (retained.any((turn) => turn.hasText || turn.isRadioTransmitMarker)) {
    return retained
        .where(
          (turn) =>
              !turn.isRadioReceptionProof &&
              (turn.hasText || turn.isRadioTransmitMarker),
        )
        .toList();
  }
  return normalizeRecordingTranscript(
    transcriptTextTurns(draft.rawTranscript ?? '', radio: draft.vrn76Audio),
  );
}

bool canReviewRecording(QsoDraft draft) =>
    draft.id != null &&
    !draft.manualEntry &&
    !draft.isFmo &&
    draft.status != LogStatus.confirmed &&
    draft.status != LogStatus.exported &&
    !const {
      RecordingStatus.capturing,
      RecordingStatus.finishingRealtime,
      RecordingStatus.queued,
      RecordingStatus.processingCloud,
    }.contains(draft.recordingStatus) &&
    recordingReviewTurns(draft).isNotEmpty;

bool isRecordingSpeechWindow(QsoDraft draft, ReviewAudioWindow window) {
  final (start, end) = window;
  if (start.isNegative || end <= start) return false;
  if (draft.recordingRange case final range?) {
    if (start < Duration(milliseconds: range.startMs) ||
        end > Duration(milliseconds: range.endMs)) {
      return false;
    }
  }
  // A PTT marker's elapsed start/end are not audio coordinates. Its WAV
  // anchor, when available, prevents listening across the TX discontinuity.
  return !draft.transcriptSegments.any((turn) {
    final anchor = turn.recordingAudioOffset;
    return turn.isRadioTransmitMarker &&
        anchor != null &&
        start < anchor &&
        anchor < end;
  });
}

bool _stationSnapshot(QsoDraft draft, QsoField<String> field) =>
    draft.stationSessionId != null &&
    field.reviewed &&
    !field.userEdited &&
    field.sourceText == null;

bool _protectFields(QsoDraft draft) =>
    draft.hasOperatorEdits ||
    (draft.dateTime.reviewed &&
        (draft.recordedAt == null ||
            draft.dateTime.value?.isAtSameMomentAs(draft.recordedAt!) !=
                true)) ||
    [
      draft.frequency,
      draft.mode,
      draft.band,
      ?draft.power,
    ].any((field) => field.reviewed && !_stationSnapshot(draft, field));

class RecordingSegmentReview {
  RecordingSegmentReview(this.sources, this.durationMs, this.ownCallsign) {
    final entries = [
      for (final source in sources)
        for (final turn in recordingReviewTurns(source)) (source, turn),
    ];
    turns = [for (final (_, turn) in entries) turn];
    _turnSources = [for (final (source, _) in entries) source];
    evidence = QsoTranscriptEvidence(
      turns,
      ownCallsign: ownCallsign,
      radioAudio: radioAudio,
    );
    final duration = durationMs;
    if (duration == null ||
        sources.any((source) => !canReviewRecording(source)) ||
        sources.any(_protectFields)) {
      return;
    }
    final tagged = sources.map((source) {
      final raw = source.rawTranscript;
      if (raw == _transcript(source.transcriptSegments, tagged: false)) {
        return false;
      }
      if (raw == _transcript(source.transcriptSegments, tagged: true)) {
        return true;
      }
      return null;
    }).toSet();
    if (tagged.length != 1 || tagged.single == null) return;
    _tagged = tagged.single!;

    var position = 0;
    var turnIndex = 0;
    for (final source in sources) {
      final range = source.recordingRange;
      if ((range == null && sources.length != 1) ||
          (range != null &&
              (range.startMs != position || range.durationMs != duration))) {
        return;
      }
      final end = range?.endMs ?? duration;
      final visible = recordingReviewTurns(source);
      final speech = visible.where((turn) => turn.hasText);
      if (speech.isEmpty ||
          speech.any((turn) {
            final window = audioWindow(turn, duration);
            return window == null ||
                !turn.isFinal ||
                window.$1.inMilliseconds < position ||
                window.$2.inMilliseconds > end;
          })) {
        return;
      }
      if (turnIndex > 0) {
        originalCuts[turnIndex + visible.indexWhere((turn) => turn.hasText)] =
            position;
      }
      turnIndex += visible.length;
      position = end;
    }
    if (position != duration) return;

    // A legal cut leaves every utterance entirely on one side. Overlapping
    // turns can still be reviewed as evidence and played individually.
    final earliestAfter = List.filled(turns.length, duration);
    for (var index = turns.length - 1; index >= 0; index--) {
      final later = index + 1 == turns.length
          ? duration
          : earliestAfter[index + 1];
      final start = turns[index].hasText
          ? turns[index].startOffset!.inMilliseconds
          : later;
      earliestAfter[index] = start < later ? start : later;
    }
    var latestBefore = 0;
    for (final (index, turn) in turns.indexed) {
      if (!turn.hasText) continue;
      final cut = originalCuts[index] ?? turn.startOffset!.inMilliseconds;
      if (latestBefore > 0 &&
          cut >= latestBefore &&
          cut <= earliestAfter[index] &&
          cut < duration) {
        cuts[index] = cut;
      }
      final end = turn.endOffset!.inMilliseconds;
      if (end > latestBefore) latestBefore = end;
    }
    if (!originalCuts.keys.every(cuts.containsKey)) cuts.clear();
  }

  final List<QsoDraft> sources;
  final int? durationMs;
  final String ownCallsign;
  late final List<TranscriptSegment> turns;
  late final List<QsoDraft> _turnSources;
  late final QsoTranscriptEvidence evidence;
  final originalCuts = <int, int>{};
  final cuts = <int, int>{};
  bool _tagged = false;
  bool get radioAudio => sources.any((source) => source.vrn76Audio);

  bool get hasProtectedFields => sources.any(
    (source) =>
        _protectFields(source) ||
        source.status == LogStatus.confirmed ||
        source.status == LogStatus.exported,
  );

  static (Duration, Duration)? audioWindow(
    TranscriptSegment turn,
    int? lengthMs,
  ) {
    final start = turn.startOffset;
    final end = turn.endOffset;
    if (!turn.hasText ||
        turn.isRadioTransmitMarker ||
        start == null ||
        end == null ||
        lengthMs == null ||
        start.isNegative ||
        end <= start ||
        end > Duration(milliseconds: lengthMs)) {
      return null;
    }
    return (start, end);
  }

  ReviewAudioWindow? playbackWindow(int index) {
    final window = audioWindow(turns[index], durationMs);
    return window != null &&
            isRecordingSpeechWindow(_turnSources[index], window)
        ? window
        : null;
  }

  List<QsoDraft> buildSegments(Set<int> selected) {
    if (cuts.isEmpty || !selected.every(cuts.containsKey)) {
      throw StateError('recording_changed');
    }
    final boundaries = [0, ...(selected.toList()..sort()), turns.length];
    final first = sources.first;
    final duration = durationMs!;
    const blank = QsoField(value: '', confidence: 0.2);
    return [
      for (var index = 0; index < boundaries.length - 1; index++)
        _segment(
          first,
          turns.sublist(boundaries[index], boundaries[index + 1]),
          start: cuts[boundaries[index]] ?? 0,
          end: cuts[boundaries[index + 1]] ?? duration,
          duration: duration,
          keepRange: selected.isNotEmpty,
          contextField: (field) =>
              _stationSnapshot(first, field) ? field : blank,
        ),
    ];
  }

  QsoDraft _segment(
    QsoDraft first,
    List<TranscriptSegment> segmentTurns, {
    required int start,
    required int end,
    required int duration,
    required bool keepRange,
    required QsoField<String> Function(QsoField<String>) contextField,
  }) {
    final previous = sources
        .where((source) => (source.recordingRange?.startMs ?? 0) == start)
        .firstOrNull;
    final groupId = keepRange ? first.recordingGroupId ?? first.id : null;
    if (previous?.recordingRange?.endMs == end && keepRange) {
      return previous!.recordingGroupId == groupId
          ? previous
          : previous.copyWith(recordingGroupId: groupId);
    }
    final speech = segmentTurns.where((turn) => turn.hasText).toList();
    final markers = <TranscriptSegment>[];
    var receptionProof = false;
    for (final source in sources) {
      final sourceStart = source.recordingRange?.startMs ?? 0;
      final sourceEnd = source.recordingRange?.endMs ?? duration;
      for (final turn in source.transcriptSegments.where(
        (turn) => !turn.hasText,
      )) {
        if (turn.isRadioReceptionProof) {
          receptionProof |= sourceStart < end && start < sourceEnd;
        } else if (turn.recordingAudioOffset case final anchor?) {
          final point = anchor.inMilliseconds;
          if ((point > start || start == 0) && point <= end) markers.add(turn);
        } else if (sourceStart >= start && sourceStart < end) {
          // Legacy TX has an elapsed range but no position in the WAV.
          markers.add(turn);
        }
      }
    }
    final transcript = orderRadioTranscript([
      ...speech,
      ...markers,
      if (receptionProof)
        sources
            .expand((part) => part.transcriptSegments)
            .firstWhere((turn) => turn.isRadioReceptionProof),
    ]);
    final draft = QsoDraft(
      id: previous?.id,
      callsign: const QsoField(value: ''),
      dateTime: start == 0 ? first.dateTime : const QsoField(value: null),
      band: contextField(first.band),
      frequency: contextField(first.frequency),
      mode: contextField(first.mode),
      sentRst: const QsoField(value: ''),
      receivedRst: const QsoField(value: ''),
      power: first.power != null && _stationSnapshot(first, first.power!)
          ? first.power
          : null,
      status: LogStatus.needsReview,
      audioPath: first.audioPath,
      rawTranscript: _transcript(speech, tagged: _tagged),
      locallyTranscribed: first.locallyTranscribed,
      vrn76Audio: radioAudio,
      transcriptSegments: transcript,
      recordingInterrupted: first.recordingInterrupted,
      recordedAt: first.recordedAt,
      stationSessionId: first.stationSessionId,
      stationLocation: first.stationLocation,
      mapDetails: previous?.mapDetails ?? first.mapDetails.forOtherContact(),
      satellite: previous?.satellite ?? first.satellite,
      contestExchange:
          previous?.contestExchange ??
          (first.contestExchange == null ? null : const ContestExchange()),
      recordingRange: keepRange
          ? (startMs: start, endMs: end, durationMs: duration)
          : null,
      recordingGroupId: groupId,
    );
    return radioAudio
        ? applyVrn76Counterparty(
            draft,
            speech,
            ignoredCallsigns: callsignIdentities(ownCallsign),
          )
        : withRecordingEvidence(
            draft,
            QsoTranscriptEvidence(speech, ownCallsign: ownCallsign),
          );
  }
}

String _transcript(List<TranscriptSegment> turns, {required bool tagged}) =>
    tagged
    ? formatTranscriptSegmentsForStructuring(turns)
    : turns.where((turn) => turn.hasText).map((turn) => turn.text).join('\n');

QsoDraft withRecordingEvidence(QsoDraft draft, QsoTranscriptEvidence evidence) {
  final callsign = evidence.field(QsoFieldKey.callsign);
  final previousCallsign = draft.callsign;
  final callChanged =
      callsign.sourceText != null &&
      (callsign.value.isEmpty ||
          (previousCallsign.value.isNotEmpty &&
              !callsignsMatch(previousCallsign.value, callsign.value)));
  final lockedCallsign =
      previousCallsign.userEdited || previousCallsign.reviewed;

  QsoField<String> field(QsoFieldKey key, QsoField<String>? current) {
    if (current != null && (current.userEdited || current.reviewed)) {
      return current;
    }
    final proposal = evidence.field(key);
    if (key != QsoFieldKey.callsign &&
        callChanged &&
        (lockedCallsign || proposal.sourceText == null)) {
      if (proposal.sourceText == null &&
          (current?.value.trim().isEmpty ?? true)) {
        return current ?? const QsoField(value: '', confidence: 0.2);
      }
      return QsoField(
        value: '',
        confidence: 0.5,
        sourceText: {
          callsign.sourceText!,
          ?current?.sourceText,
          ?proposal.sourceText,
        }.join('\n'),
      );
    }
    return proposal.sourceText == null
        ? current ?? const QsoField(value: '', confidence: 0.2)
        : proposal;
  }

  QsoField<String>? optional(QsoFieldKey key, QsoField<String>? current) {
    final proposal = field(key, current);
    return proposal.sourceText != null ||
            proposal.value.isNotEmpty ||
            proposal.userEdited ||
            proposal.reviewed
        ? proposal
        : null;
  }

  return draft.copyWith(
    callsign: field(QsoFieldKey.callsign, draft.callsign),
    sentRst: field(QsoFieldKey.sentRst, draft.sentRst),
    receivedRst: field(QsoFieldKey.receivedRst, draft.receivedRst),
    qth: optional(QsoFieldKey.qth, draft.qth),
    rig: optional(QsoFieldKey.rig, draft.rig),
    antenna: optional(QsoFieldKey.antenna, draft.antenna),
    power: optional(QsoFieldKey.power, draft.power),
  );
}

/// Validate the three contact fields against the retained speech.
QsoDraft withContactEvidence(QsoDraft draft, QsoTranscriptEvidence evidence) {
  if (draft.status == LogStatus.confirmed ||
      draft.status == LogStatus.exported) {
    return draft;
  }
  final proposal = evidence.field(QsoFieldKey.callsign);
  bool protected(QsoField<String> field) => field.userEdited || field.reviewed;
  final linked =
      !protected(draft.callsign) ||
      callsignsMatch(draft.callsign.value, proposal.value);
  QsoField<String> report(QsoFieldKey key, QsoField<String> field) {
    if (protected(field)) return field;
    final suggested = evidence.field(key);
    return linked ? suggested : suggested.copyWith(value: '');
  }

  return draft.copyWith(
    callsign: protected(draft.callsign) ? draft.callsign : proposal,
    sentRst: report(QsoFieldKey.sentRst, draft.sentRst),
    receivedRst: report(QsoFieldKey.receivedRst, draft.receivedRst),
  );
}
