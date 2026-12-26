import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/station_session_repository.dart';
import '../domain/app_models.dart';
import '../domain/qso_geography.dart';
import '../domain/service_contracts.dart';
import '../services/qso_processing_service.dart';
import '../services/qso_segment_review.dart';
import '../services/qso_transcript_evidence.dart';
import '../services/record_audio_capture_service.dart';
import '../services/station_realtime_capture.dart';
import '../services/wav_audio.dart';
import '../services/vrn76/vrn76_counterparty.dart';
import '../services/vrn76/radio_recording_evidence.dart';
import '../services/vrn76/vrn76_receiver.dart';
import 'app_state.dart';

final stationRepositoryProvider = Provider<StationSessionRepository>(
  (ref) => StationSessionRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(recordingClockProvider),
  ),
);
final stationSessionsProvider = FutureProvider<List<StationSession>>(
  (ref) => ref.watch(stationRepositoryProvider).list(),
);
final stationRecordsProvider = FutureProvider.family<List<QsoDraft>, String>((
  ref,
  id,
) {
  ref.watch(qsoLogProvider);
  return ref.watch(qsoRepositoryProvider).stationRecordings(id);
});
final stationProfilesProvider = FutureProvider<List<StationParameters>>(
  (ref) => ref.watch(settingsRepositoryProvider).loadStationProfiles(),
);
final stationKeepAwakeProvider = FutureProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).loadStationKeepAwake(),
);

typedef StationLiveDraft = ({int segmentNumber, QsoCaptureState capture});

final stationLiveProvider = NotifierProvider<StationLive, StationLiveDraft?>(
  StationLive.new,
);

class StationLive extends Notifier<StationLiveDraft?> {
  @override
  StationLiveDraft? build() => null;

  void publish(StationLiveDraft? snapshot) => state = snapshot;
}

final microphoneLevelProvider = StreamProvider.autoDispose<double>((
  ref,
) async* {
  final frames = ref.watch(audioCaptureServiceProvider).frames;
  var lastUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  await for (final frame in frames) {
    if (frame.timestamp.difference(lastUpdate).inMilliseconds < 120) continue;
    lastUpdate = frame.timestamp;
    var peak = 0;
    for (var index = 0; index + 1 < frame.bytes.length; index += 2) {
      final unsigned = frame.bytes[index] | (frame.bytes[index + 1] << 8);
      final sample = unsigned < 32768 ? unsigned : unsigned - 65536;
      peak = math.max(peak, sample.abs());
    }
    yield peak / 32768;
  }
});

final stationQueueProvider = NotifierProvider<StationQueue, String?>(
  StationQueue.new,
);

class StationQueue extends Notifier<String?> {
  Future<void>? _draining;
  bool _requested = false;

  @override
  String? build() {
    ref.listen(cloudNetworkStatusProvider, (_, next) {
      if (next.hasValue) unawaited(drain().catchError((Object _) {}));
    });
    ref.listen(cloudBackfillPolicyProvider, (_, next) {
      if (next.hasValue) unawaited(drain().catchError((Object _) {}));
    });
    ref.listen(transcriptionModeProvider, (_, next) {
      if (next != TranscriptionMode.localAfterQso) {
        unawaited(drain().catchError((Object _) {}));
      }
    });
    return null;
  }

  Future<void> drain() {
    _requested = true;
    return _draining ??= _drain().whenComplete(() => _draining = null);
  }

  Future<void> _drain() async {
    await ref.read(recordingRecoveryProvider.future);
    final repository = ref.read(qsoRepositoryProvider);
    final log = ref.read(qsoLogProvider.notifier);
    try {
      while (ref.mounted) {
        _requested = false;
        final id = await repository.firstQueuedStationRecording();
        if (!ref.mounted) return;
        if (id == null) {
          if (_requested) continue;
          return;
        }
        state = id;
        final processed = await log.processRecording(id, automatic: true);
        // Wait for a new policy or connectivity event after a deferred request.
        if (processed?.recordingStatus == RecordingStatus.queued &&
            !_requested) {
          return;
        }
      }
    } finally {
      if (ref.mounted) state = null;
    }
  }
}

final stationCaptureProvider =
    NotifierProvider<StationCapture, StationSession?>(StationCapture.new);

class StationCapture extends Notifier<StationSession?> {
  QsoDraft? _current;
  int _segmentNumber = 0;
  StationRealtimeCapture? _live;
  StreamSubscription<AudioFrame>? _frames;
  bool _realtime = false;
  bool _localAsr = false;
  bool _radioCapture = false;
  String? _radioWarning;
  String? _liveSessionId;
  bool _busy = false;
  bool _interrupted = false;
  String? _interruptionReason;
  bool _finishRequested = false;

  @override
  StationSession? build() {
    ref.onDispose(() {
      unawaited(_frames?.cancel());
      unawaited(_live?.finish());
    });
    return null;
  }

  bool get active => state != null;
  bool usesRealtime(String? sessionId) =>
      sessionId != null && _liveSessionId == sessionId && _realtime;

  Future<void> start(StationSession station, {bool? realtime}) =>
      _run(() async {
        final recorder = ref.read(recordingSessionProvider.notifier);
        final current = ref.read(recordingSessionProvider);
        if (current.isRecording || current.isProcessing) return;
        await ref.read(recordingRecoveryProvider.future);
        final count = await ref
            .read(qsoRepositoryProvider)
            .countStationSegments(station.id);
        final radio = ref.read(vrn76ReceiverProvider);
        _radioCapture = radio.isRadio;
        _localAsr =
            station.parameters.contest == null &&
            (await ref.read(appSettingsProvider.future)).transcriptionMode ==
                TranscriptionMode.localAfterQso;
        state = station;
        final requested = realtime ?? usesRealtime(station.id);
        _realtime =
            requested &&
            station.allowCloud &&
            !_localAsr &&
            (!_radioCapture || (radio.connected && radio.allowRealtime));
        _radioWarning = requested && !_realtime
            ? !station.allowCloud
                  ? 'vrn76_station_cloud_disabled'
                  : _localAsr
                  ? 'vrn76_local_mode_selected'
                  : 'vrn76_realtime_permission_needed'
            : null;
        _liveSessionId = station.id;
        if (_realtime) {
          _frames = ref
              .read(audioCaptureServiceProvider)
              .frames
              .listen((frame) => _live?.offer(frame));
        }
        await recorder.start(
          station.parameters.contest != null
              ? TranscriptionMode.recordOnly
              : _realtime
              ? TranscriptionMode.streaming
              : _localAsr || _radioCapture
              ? TranscriptionMode.localAfterQso
              : TranscriptionMode.afterQso,
          fromRadio: _radioCapture,
          journal: (path, startedAt) async {
            _bind(await _journal(station, path, startedAt), count + 1);
          },
        );
        if (!ref.read(recordingSessionProvider).isRecording) {
          await _stop(interrupted: true);
        }
      });

  Future<void> next(StationSession station) => _run(() async {
    final before = _current;
    if (before == null || before.stationSessionId != station.id) return;
    final previousLive = _live;
    final service = ref.read(audioCaptureServiceProvider);
    if (service is! RecordAudioCaptureService) {
      throw StateError('rotation_unavailable');
    }
    late QsoDraft next;
    final cut = await service.rotate(
      (path, startedAt) async =>
          next = await _journal(station, path, startedAt),
      onBoundary: (startedAt) {
        state = station;
        _bind(
          next.copyWith(
            recordedAt: startedAt,
            dateTime: QsoField(value: startedAt, reviewed: true),
          ),
          _segmentNumber + 1,
        );
        ref.read(recordingSessionProvider.notifier).continueAt(startedAt);
      },
    );
    await _seal(
      before,
      playable: cut.playable,
      interrupted: cut.interrupted,
      queue: station.allowCloud && !cut.interrupted,
      live: previousLive,
      radioEvidence: cut.radioEvidence,
    );
  });

  Future<void> end(StationSession station) => _run(() async {
    if (_current != null && _current!.stationSessionId != station.id) return;
    await _stop(queue: station.allowCloud);
    await ref.read(stationRepositoryProvider).end(station.id);
    ref.invalidate(stationSessionsProvider);
  });

  Future<void> finishSegment(StationSession station) => _run(() async {
    if (_current?.stationSessionId == station.id) {
      await _stop(queue: station.allowCloud);
    }
  });

  Future<bool> updateActivity(String id, QsoMapDetails details) async {
    var applied = false;
    await _run(() async {
      final draft = _current;
      if (draft == null || draft.id != id) return;
      if (!await ref
          .read(qsoRepositoryProvider)
          .updateCapturingStationActivity(id, details)) {
        return;
      }
      _current = draft.copyWith(mapDetails: details);
      final snapshot = ref.read(stationLiveProvider);
      if (snapshot != null && snapshot.capture.currentDraft.id == id) {
        ref.read(stationLiveProvider.notifier).publish((
          segmentNumber: snapshot.segmentNumber,
          capture: snapshot.capture.copyWith(
            currentDraft: snapshot.capture.currentDraft.copyWith(
              mapDetails: details,
            ),
          ),
        ));
      }
      applied = true;
    });
    return applied;
  }

  Future<void> updateContestExchange(QsoDraft edited) async {
    var saved = false;
    await _run(() async {
      final current = _current;
      final repository = ref.read(qsoRepositoryProvider);
      if (current == null ||
          current.id != edited.id ||
          current.contestExchange == null) {
        return;
      }
      saved = await repository.replaceRecording(current, edited);
      if (!saved) return;
      final refreshed = (await repository.findQso(current.id!))!;
      _current = refreshed;
      final live = ref.read(stationLiveProvider);
      if (live != null) {
        ref.read(stationLiveProvider.notifier).publish((
          segmentNumber: live.segmentNumber,
          capture: live.capture.copyWith(currentDraft: refreshed),
        ));
      }
    });
    if (!saved) throw StateError('recording_changed');
  }

  void _bind(QsoDraft draft, int number) {
    _current = draft;
    _segmentNumber = number;
    final publisher = ref.read(stationLiveProvider.notifier);
    void publish(QsoCaptureState capture) =>
        publisher.publish((segmentNumber: number, capture: capture));
    if (!_realtime) {
      publish(
        QsoCaptureState(
          currentDraft: draft,
          recognitionStatus: _radioCapture ? LiveRecognitionStatus.local : null,
          warningMessage: _radioWarning,
        ),
      );
      return;
    }
    final repository = ref.read(qsoRepositoryProvider);
    late final StationRealtimeCapture live;
    final radio = _radioCapture ? ref.read(vrn76ReceiverProvider) : null;
    final generation = radio?.recordingGeneration;
    var unavailableReported = false;
    String? liveWarning;
    live = StationRealtimeCapture(
      resolve: () async {
        if (radio != null && (!radio.connected || !radio.allowRealtime)) {
          liveWarning = 'vrn76_realtime_permission_needed';
          return null;
        }
        final provider = await ref.read(streamingSpeechResolverProvider)();
        if (provider == null) {
          liveWarning = 'streaming_not_configured';
        }
        return provider;
      },
      onFrameSent: radio == null
          ? null
          : () {
              if (radio.recordingGeneration == generation) {
                radio.countAsrFrame();
              }
            },
      radioEvidence: _radioCapture ? RadioSubtitleEvidence() : null,
      onResult: radio == null
          ? null
          : (isFinal) {
              if (radio.recordingGeneration == generation) {
                radio.countAsrResult(isFinal: isFinal);
              }
            },
      onChange: () {
        if (!ref.mounted || !identical(_live, live)) return;
        if (live.status == LiveRecognitionStatus.unavailable &&
            !unavailableReported &&
            radio?.recordingGeneration == generation) {
          unavailableReported = true;
          radio?.noteRecognitionUnavailable();
        }
        publish(
          QsoCaptureState(
            currentDraft: _transcribedDraft(_current!, live.stable),
            transcriptSegments: live.visible,
            recognitionStatus: live.status,
            warningMessage: live.status == LiveRecognitionStatus.unavailable
                ? liveWarning ?? 'streaming_connection_failed'
                : null,
          ),
        );
      },
      onStable: (segments) {
        unawaited(
          repository
              .checkpointStationTranscript(draft.id!, segments)
              .catchError((Object _) {}),
        );
      },
    );
    _live = live;
    publish(
      QsoCaptureState(
        currentDraft: draft,
        recognitionStatus: LiveRecognitionStatus.connecting,
      ),
    );
  }

  QsoDraft _transcribedDraft(QsoDraft draft, List<TranscriptSegment> segments) {
    if (segments.isEmpty) return draft;
    final text = formatTranscriptSegmentsForStructuring(segments);
    if (draft.vrn76Audio) {
      return applyVrn76Counterparty(
        draft,
        segments,
        ignoredCallsigns: callsignIdentities(ref.read(callsignProvider)),
      ).copyWith(rawTranscript: text, transcriptSegments: segments);
    }
    final patch = ref
        .read(qsoStructuringServiceProvider)
        .createDraftFromText(
          rawText: text,
          dateTime: draft.dateTime.value,
          ignoredCallsigns: callsignIdentities(ref.read(callsignProvider)),
        );
    return withContactEvidence(
      mergeStructuredFields(draft, patch),
      QsoTranscriptEvidence(segments, ownCallsign: ref.read(callsignProvider)),
    ).copyWith(rawTranscript: text, transcriptSegments: segments);
  }

  Future<void> interrupt({String? reason}) {
    if (!active) return Future.value();
    _interruptionReason = reason;
    if (_busy) {
      _interrupted = true;
      return Future.value();
    }
    return _run(() => _stop(interrupted: true));
  }

  Future<void> finishFromNotification() {
    if (!active) return Future.value();
    if (_busy) {
      _finishRequested = true;
      return Future.value();
    }
    return _run(() => _stop(deferProcessing: true));
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    _busy = true;
    try {
      await operation();
    } finally {
      try {
        if (_interrupted && active) await _stop(interrupted: true);
        if (_finishRequested && active) await _stop(deferProcessing: true);
      } finally {
        _interrupted = false;
        _interruptionReason = null;
        _finishRequested = false;
        _busy = false;
      }
    }
  }

  Future<QsoDraft> _journal(
    StationSession station,
    String path,
    DateTime time,
  ) async {
    final draft = station
        .newContact(time)
        .copyWith(
          audioPath: path,
          vrn76Audio: _radioCapture,
          recordingStatus: RecordingStatus.capturing,
        );
    final repository = ref.read(qsoRepositoryProvider);
    final id = await repository.saveQso(draft);
    return (await repository.findQso(id))!;
  }

  Future<void> _stop({
    bool interrupted = false,
    bool queue = false,
    bool deferProcessing = false,
  }) async {
    if (!active) return;
    final before = _current;
    final live = _live;
    try {
      final recorder = ref.read(recordingSessionProvider.notifier);
      final path = ref.read(recordingSessionProvider).isRecording
          ? await recorder.stop()
          : null;
      final inputInterrupted =
          interrupted ||
          ref.read(recordingSessionProvider).errorMessage != null;
      if (before != null) {
        final playable =
            path != null || await finalizeCapturedWav(before.audioPath!);
        await _seal(
          before,
          playable: playable,
          interrupted: inputInterrupted || (path == null && !before.vrn76Audio),
          queue: queue && path != null && !inputInterrupted,
          live: live,
          deferProcessing: deferProcessing,
          radioEvidence: switch (ref.read(audioCaptureServiceProvider)) {
            RecordAudioCaptureService service when before.vrn76Audio =>
              service.radioEvidence,
            _ => const [],
          },
        );
      }
    } finally {
      _current = null;
      _live = null;
      await _frames?.cancel();
      _frames = null;
      ref.read(stationLiveProvider.notifier).publish(null);
      state = null;
      if (_interruptionReason case final reason? when interrupted) {
        ref.read(recordingSessionProvider.notifier).reportRecordingEnd(reason);
      }
    }
  }

  Future<void> _seal(
    QsoDraft before, {
    required bool playable,
    required bool queue,
    bool interrupted = false,
    StationRealtimeCapture? live,
    bool deferProcessing = false,
    List<TranscriptSegment> radioEvidence = const [],
  }) async {
    final repository = ref.read(qsoRepositoryProvider);
    final radio = before.vrn76Audio;
    final continuedOnline = queue && playable && !_localAsr && !radio;
    final finalizeRealtime =
        playable &&
        live != null &&
        (radio || continuedOnline || deferProcessing);
    final closing = live?.finish();
    final draft = live == null
        ? before
        : _transcribedDraft(before, live.stable);
    final saved = await repository.replaceRecording(
      before,
      draft.copyWith(
        status: LogStatus.needsReview,
        clearAudioPath: !playable,
        clearRecordingStatus: !playable,
        recordingStatus: finalizeRealtime
            ? RecordingStatus.finishingRealtime
            : continuedOnline
            ? RecordingStatus.queued
            : RecordingStatus.pending,
        recordingInterrupted: interrupted,
        transcriptSegments: orderRadioTranscript([
          ...draft.transcriptSegments,
          ...radioEvidence,
        ]),
      ),
    );
    if (!saved) throw StateError('recording_changed');
    if (!playable) {
      await ref
          .read(qsoArtifactServiceProvider)
          .deleteOwnedAudioFileIfExists(before.audioPath!);
    }
    ref.invalidate(stationRecordsProvider(before.stationSessionId!));
    ref.invalidate(localDataSummaryProvider);
    // Rendering the session and cutting another segment never await a model.
    unawaited(ref.read(qsoLogProvider.notifier).refresh());
    if (finalizeRealtime) {
      unawaited(
        _settleLive(
          before.id!,
          live,
          closing!,
          backfill: continuedOnline,
        ).catchError((Object _) {}),
      );
    } else if (continuedOnline) {
      _drainQueue();
    } else if (_localAsr && playable && !interrupted) {
      unawaited(
        ref
            .read(qsoLogProvider.notifier)
            .transcribeSavedRecordingOnDevice(before.id!)
            .whenComplete(() {
              if (ref.mounted) {
                ref.invalidate(
                  stationRecordsProvider(before.stationSessionId!),
                );
              }
            }),
      );
    }
  }

  Future<void> _settleLive(
    String id,
    StationRealtimeCapture live,
    Future<void> closing, {
    required bool backfill,
  }) async {
    await closing;
    if (!ref.mounted) return;
    final repository = ref.read(qsoRepositoryProvider);
    try {
      // Completion may race a review save. Re-read to preserve that edit.
      for (var attempt = 0; attempt < 2; attempt++) {
        final current = await repository.findQso(id);
        if (!ref.mounted ||
            current?.recordingStatus != RecordingStatus.finishingRealtime) {
          return;
        }
        final result = _transcribedDraft(current!, live.stable).copyWith(
          transcriptSegments: orderRadioTranscript([
            ...live.stable,
            ...current.transcriptSegments.where((turn) => !turn.hasText),
          ]),
          recordingStatus: backfill
              ? RecordingStatus.queued
              : RecordingStatus.pending,
          clearRecordingStatus:
              !backfill && live.stable.any((segment) => segment.hasText),
        );
        if (await repository.replaceRecording(current, result)) {
          if (ref.mounted) {
            ref.invalidate(stationRecordsProvider(current.stationSessionId!));
            unawaited(ref.read(qsoLogProvider.notifier).refresh());
          }
          return;
        }
      }
    } finally {
      if (ref.mounted && backfill) _drainQueue();
    }
  }

  void _drainQueue() {
    unawaited(
      ref.read(stationQueueProvider.notifier).drain().catchError((Object _) {}),
    );
  }
}
