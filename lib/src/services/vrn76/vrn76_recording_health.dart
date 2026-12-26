import 'dart:collection';

enum Vrn76HealthEvent {
  connecting,
  reconnecting,
  audioConnected,
  audioClosed,
  controlConnected,
  controlClosed,
  controlRetry,
  routeChanged,
  lateReply,
  recordingStarted,
  recordingInterrupted,
  segmentCut,
  wavPreserved,
  recordingEnded,
  background,
  foreground,
  recognitionUnavailable,
}

typedef Vrn76HealthEntry = ({
  Vrn76HealthEvent event,
  DateTime at,
  String? code,
});

/// In-memory evidence for the most recent N76 recording. No payloads or device
/// details cross into this object, and stream rates do not grow its timeline.
class Vrn76RecordingHealth {
  Vrn76RecordingHealth(this._clock);

  final DateTime Function() _clock;
  static const eventLimit = 48;
  final _events = Queue<Vrn76HealthEntry>();
  List<Vrn76HealthEntry> get events => List.unmodifiable(_events);

  DateTime? startedAt;
  DateTime? endedAt;
  int recordedMs = 0;
  DateTime? firstPcmAt;
  DateTime? lastPcmAt;
  int asrFrames = 0;
  DateTime? firstAsrAt;
  DateTime? lastAsrAt;
  int partialResults = 0;
  int finalResults = 0;
  DateTime? firstSubtitleAt;
  DateTime? lastSubtitleAt;
  bool? _foreground;

  bool get recording => startedAt != null && endedAt == null;

  void add(Vrn76HealthEvent event, {String? code}) {
    if (_events.length == eventLimit) _events.removeFirst();
    _events.add((event: event, at: _clock(), code: code));
  }

  void begin(DateTime time) {
    startedAt = time;
    endedAt = null;
    recordedMs = 0;
    firstPcmAt = lastPcmAt = null;
    asrFrames = 0;
    firstAsrAt = lastAsrAt = null;
    partialResults = finalResults = 0;
    firstSubtitleAt = lastSubtitleAt = null;
    _foreground = true;
    add(Vrn76HealthEvent.recordingStarted);
  }

  void wrotePcm(int totalMs) {
    recordedMs = totalMs;
    lastPcmAt = _clock();
    firstPcmAt ??= lastPcmAt;
  }

  void sentAsrFrame() {
    asrFrames++;
    lastAsrAt = _clock();
    firstAsrAt ??= lastAsrAt;
  }

  void receivedSubtitle({required bool isFinal}) {
    if (isFinal) {
      finalResults++;
    } else {
      partialResults++;
    }
    lastSubtitleAt = _clock();
    firstSubtitleAt ??= lastSubtitleAt;
  }

  void lifecycle({required bool foreground}) {
    if (!recording || foreground == _foreground) return;
    _foreground = foreground;
    add(foreground ? Vrn76HealthEvent.foreground : Vrn76HealthEvent.background);
  }

  void end({required bool playable}) {
    if (!recording) return;
    if (playable) add(Vrn76HealthEvent.wavPreserved);
    endedAt = _clock();
    add(Vrn76HealthEvent.recordingEnded);
  }
}
