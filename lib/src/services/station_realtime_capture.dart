import 'dart:async';
import 'dart:collection';

import '../domain/app_models.dart';
import '../domain/service_contracts.dart';
import 'vrn76/radio_recording_evidence.dart';

/// Owns one provider connection and its buffered PCM for exactly one QSO.
class StationRealtimeCapture {
  StationRealtimeCapture({
    required Future<SpeechTranscriptionProvider?> Function() resolve,
    required this.onChange,
    required this.onStable,
    this.onFrameSent,
    this.onResult,
    this.radioEvidence,
  }) {
    _opening = Future.microtask(() => _open(resolve));
  }

  final void Function() onChange;
  final void Function(List<TranscriptSegment>) onStable;
  final void Function()? onFrameSent;
  final void Function(bool isFinal)? onResult;
  final RadioSubtitleEvidence? radioEvidence;
  final _buffer = Queue<AudioFrame>();
  final _stable = <TranscriptSegment>[];
  late final Future<void> _opening;
  SpeechTranscriptionProvider? _provider;
  StreamSubscription<TranscriptSegment>? _events;
  Future<void>? _sending;
  TranscriptSegment? _partial;
  int _bytes = 0;
  bool _sealed = false;
  bool _ready = false;
  bool _lostTiming = false;
  LiveRecognitionStatus status = LiveRecognitionStatus.connecting;

  List<TranscriptSegment> get stable => List.unmodifiable(_stable);
  List<TranscriptSegment> get visible => [..._stable, ?_partial];

  void offer(AudioFrame frame) {
    if (_sealed || status == LiveRecognitionStatus.unavailable && !_ready) {
      return;
    }
    _buffer.add(frame);
    _bytes += frame.bytes.length;
    // Keep up to ten seconds of 16 kHz mono PCM during setup or backpressure.
    while (_bytes > 320000 && _buffer.isNotEmpty) {
      _bytes -= _buffer.removeFirst().bytes.length;
      _lostTiming = true;
    }
    _flush();
  }

  Future<void> _open(
    Future<SpeechTranscriptionProvider?> Function() resolve,
  ) async {
    try {
      final provider = await resolve();
      if (provider == null) {
        _unavailable();
        return;
      }
      _provider = provider;
      _events = provider.transcriptEvents.listen(
        _onTranscript,
        onError: (Object _) => _unavailable(),
        onDone: () {
          if (!_sealed) _unavailable();
        },
      );
      await provider.startSession();
      if (status == LiveRecognitionStatus.unavailable) return;
      _ready = true;
      status = LiveRecognitionStatus.live;
      onChange();
      _flush();
    } catch (_) {
      _unavailable();
    }
  }

  void _onTranscript(TranscriptSegment incoming) {
    if (radioEvidence?.hasPcm == false) return;
    if (!incoming.hasText) return;
    if (incoming.id != null && _stable.any((item) => item.id == incoming.id)) {
      return;
    }
    final timed = incoming.copyWith(clearTiming: _lostTiming);
    final segment =
        radioEvidence?.attribute(
          timed.copyWith(id: timed.id ?? 'radio_result_${_stable.length}'),
        ) ??
        timed;
    if (status == LiveRecognitionStatus.unavailable && !segment.isFinal) return;
    onResult?.call(segment.isFinal);
    if (segment.isFinal) {
      _stable.add(segment);
      onStable(stable);
      if (segment.id == null ||
          _partial?.id == null ||
          _partial?.id == segment.id) {
        _partial = null;
      }
    } else {
      _partial = segment;
    }
    onChange();
  }

  void _flush() {
    if (!_ready || _sending != null || _buffer.isEmpty) return;
    _sending = _send().whenComplete(() {
      _sending = null;
      _flush();
    });
  }

  Future<void> _send() async {
    try {
      while (_buffer.isNotEmpty) {
        final frame = _buffer.removeFirst();
        _bytes -= frame.bytes.length;
        radioEvidence?.offer(frame);
        await _provider!.sendAudioFrame(frame);
        onFrameSent?.call();
      }
    } catch (_) {
      _ready = false;
      _unavailable();
    }
  }

  void _unavailable() {
    _ready = false;
    _buffer.clear();
    _bytes = 0;
    status = LiveRecognitionStatus.unavailable;
    _partial = null;
    onChange();
  }

  Future<void> finish() async {
    _sealed = true;
    await _opening;
    await _sending;
    try {
      await _provider?.stop().timeout(const Duration(seconds: 6));
    } catch (_) {
      _unavailable();
    } finally {
      await _events?.cancel();
    }
  }
}
