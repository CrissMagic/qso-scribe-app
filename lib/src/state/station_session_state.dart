import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/station_session_repository.dart';
import '../domain/app_models.dart';
import '../services/record_audio_capture_service.dart';
import '../services/wav_audio.dart';
import 'app_state.dart';

final stationRepositoryProvider = Provider<StationSessionRepository>(
  (ref) => StationSessionRepository(ref.watch(appDatabaseProvider)),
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
  String? build() => null;

  Future<void> drain() {
    _requested = true;
    return _draining ??= _drain().whenComplete(() => _draining = null);
  }

  Future<void> _drain() async {
    final repository = ref.read(qsoRepositoryProvider);
    final log = ref.read(qsoLogProvider.notifier);
    try {
      while (true) {
        _requested = false;
        final id = await repository.firstQueuedStationRecording();
        if (id == null) {
          if (_requested) continue;
          return;
        }
        state = id;
        final processed = await log.processRecording(id);
        // A concurrent operation changed the row. Avoid spinning on it.
        if (processed?.recordingStatus == RecordingStatus.queued) return;
      }
    } finally {
      state = null;
    }
  }
}

final stationCaptureProvider =
    NotifierProvider<StationCapture, StationSession?>(StationCapture.new);

class StationCapture extends Notifier<StationSession?> {
  QsoDraft? _current;
  bool _busy = false;
  bool _interrupted = false;

  @override
  StationSession? build() => null;

  bool get active => state != null;

  Future<void> start(StationSession station) => _run(() async {
    final recorder = ref.read(recordingSessionProvider.notifier);
    final current = ref.read(recordingSessionProvider);
    if (current.isRecording || current.isProcessing) return;
    await ref.read(recordingRecoveryProvider.future);
    state = station;
    final startedAt = DateTime.now();
    await recorder.start(
      TranscriptionMode.afterQso,
      startedAt: startedAt,
      journal: (path) async {
        _current = await _journal(station, path, startedAt);
      },
    );
    if (!ref.read(recordingSessionProvider).isRecording) {
      await _stop(interrupted: true);
    }
  });

  Future<void> next(StationSession station) => _run(() async {
    final before = _current;
    if (before == null) return;
    final service = ref.read(audioCaptureServiceProvider);
    if (service is! RecordAudioCaptureService) {
      throw StateError('rotation_unavailable');
    }
    final cut = await service.rotate((path, startedAt) async {
      _current = await _journal(station, path, startedAt);
    });
    state = station;
    ref.read(recordingSessionProvider.notifier).continueAt(cut.startedAt);
    await _seal(before, playable: cut.playable, queue: station.allowCloud);
  });

  Future<void> end(StationSession station) => _run(() async {
    await _stop(queue: station.allowCloud);
    await ref.read(stationRepositoryProvider).end(station.id);
    ref.invalidate(stationSessionsProvider);
  });

  Future<void> interrupt() {
    if (!active) return Future.value();
    if (_busy) {
      _interrupted = true;
      return Future.value();
    }
    return _run(() => _stop(interrupted: true));
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    _busy = true;
    try {
      await operation();
    } finally {
      try {
        if (_interrupted && active) await _stop(interrupted: true);
      } finally {
        _interrupted = false;
        _busy = false;
      }
    }
  }

  Future<QsoDraft> _journal(
    StationSession station,
    String path,
    DateTime time,
  ) async {
    final parameters = station.parameters;
    const blank = QsoField(value: '', confidence: 0.2);
    QsoField<String> snapshot(String value) =>
        value.isEmpty ? blank : QsoField(value: value, reviewed: true);

    final draft = QsoDraft(
      callsign: blank,
      dateTime: QsoField(value: time, reviewed: true),
      band: blank,
      frequency: snapshot(parameters.frequency),
      mode: snapshot(parameters.mode),
      power: parameters.power.isEmpty ? null : snapshot(parameters.power),
      sentRst: blank,
      receivedRst: blank,
      status: LogStatus.draft,
      recordedAt: time,
      audioPath: path,
      recordingStatus: RecordingStatus.capturing,
      stationSessionId: station.id,
      stationLocation: parameters.location,
    );
    final repository = ref.read(qsoRepositoryProvider);
    final id = await repository.saveQso(draft);
    return (await repository.findQso(id))!;
  }

  Future<void> _stop({bool interrupted = false, bool queue = false}) async {
    if (!active) return;
    final before = _current;
    try {
      final recorder = ref.read(recordingSessionProvider.notifier);
      final path = ref.read(recordingSessionProvider).isRecording
          ? await recorder.stop()
          : null;
      if (before != null) {
        final playable =
            path != null || await finalizeCapturedWav(before.audioPath!);
        await _seal(
          before,
          playable: playable,
          interrupted: interrupted || path == null,
          queue: queue && path != null,
        );
      }
    } finally {
      _current = null;
      state = null;
    }
  }

  Future<void> _seal(
    QsoDraft before, {
    required bool playable,
    required bool queue,
    bool interrupted = false,
  }) async {
    final repository = ref.read(qsoRepositoryProvider);
    final saved = await repository.replaceRecording(
      before,
      before.copyWith(
        status: LogStatus.needsReview,
        clearAudioPath: !playable,
        clearRecordingStatus: !playable,
        recordingStatus: queue
            ? RecordingStatus.queued
            : RecordingStatus.pending,
        recordingInterrupted: interrupted,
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
    if (queue && playable) {
      unawaited(
        ref
            .read(stationQueueProvider.notifier)
            .drain()
            .catchError((Object _) {}),
      );
    }
  }
}
