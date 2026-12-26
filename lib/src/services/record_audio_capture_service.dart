import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../domain/service_contracts.dart';
import 'recording_foreground_bridge.dart';
import 'wav_audio.dart';
import 'vrn76/vrn76_receiver.dart';
import 'vrn76/vrn76_recording_health.dart';
import 'vrn76/radio_recording_evidence.dart';
import '../domain/app_models.dart';

class RecordAudioCaptureService implements AudioCaptureService {
  RecordAudioCaptureService({
    AudioRecorder? recorder,
    Future<Directory> Function()? applicationDirectory,
    DateTime Function()? clock,
    this.sampleRate = 16000,
    this.channels = 1,
    Vrn76Receiver? radio,
    RecordingForegroundBridge? foreground,
    bool Function()? chinese,
  }) : _recorder = recorder,
       _radio = radio,
       _foreground = foreground,
       _chinese = chinese ?? _useEnglish,
       _applicationDirectory =
           applicationDirectory ?? getApplicationDocumentsDirectory,
       _clock = clock ?? DateTime.now;

  AudioRecorder? _recorder;
  final Vrn76Receiver? _radio;
  final RecordingForegroundBridge? _foreground;
  final bool Function() _chinese;
  bool _radioCapture = false;
  final Future<Directory> Function() _applicationDirectory;
  final DateTime Function() _clock;
  final int sampleRate;
  final int channels;
  final _frames = StreamController<AudioFrame>.broadcast(sync: true);
  final _interruptions = StreamController<void>.broadcast();
  final _commands = StreamController<String?>.broadcast();

  StreamSubscription<Uint8List>? _subscription;
  StreamSubscription<RadioDirection>? _directions;
  RadioRecordingEvidence? _radioEvidence;
  List<TranscriptSegment> get radioEvidence =>
      _radioEvidence?.snapshot(_clock(), includeProof: true) ?? const [];
  StreamSubscription<void>? _radioInterruptions;
  StreamSubscription<Vrn76Status>? _radioStatus;
  StreamSubscription<String?>? _foregroundCommands;
  RandomAccessFile? _audioFile;
  String? _audioPath;
  bool _isRecording = false;
  bool _starting = false;
  bool _stopping = false;
  bool _interrupted = false;
  String? _interruptionReason;
  String? _startupFault;
  Timer? _microphoneDeadline;
  String? _inputStatus;
  final _sinceFlush = Stopwatch();
  int _audioBytes = 0;
  int _writtenBytes = 0;

  Duration get _audioOffset => Duration(
    microseconds:
        _audioBytes *
        Duration.microsecondsPerSecond ~/
        (sampleRate * channels * 2),
  );

  void _observeRadioDirection(RadioDirection direction, DateTime now) {
    _radioEvidence?.observeDirection(
      direction,
      now,
      validUntil: _radio?.directionValidUntil,
      audioOffset: _audioOffset,
    );
  }

  @override
  Stream<AudioFrame> get frames => _frames.stream;

  String? get currentAudioPath => _audioPath;
  Stream<void> get interruptions => _interruptions.stream;
  String? get interruptionReason => _interruptionReason;
  Stream<String?> get commands => _commands.stream;
  bool get backgroundActive => _foreground?.active == true;
  bool get notificationHidden =>
      backgroundActive && !_foreground!.notificationVisible;

  @override
  Future<void> start() async {
    await startCapture();
  }

  Future<DateTime> startCapture({
    DateTime? startedAt,
    Future<void> Function(String path, DateTime startedAt)? journal,
    bool? fromRadio,
  }) async {
    if (_isRecording || _starting || _stopping) {
      throw StateError('recording_already_started');
    }
    final foreground = _foreground;
    final radio = _radio;
    _radioCapture = fromRadio ?? (radio?.isRadio == true);
    if (_radioCapture && (radio?.isRadio != true || radio?.connected != true)) {
      throw StateError('vrn76_not_connected');
    }
    _starting = true;
    _interrupted = false;
    _interruptionReason = null;
    _startupFault = null;
    _inputStatus = null;
    _audioPath = null;
    _radioEvidence = null;
    _audioBytes = 0;
    _writtenBytes = 0;
    final recorder = _radioCapture || foreground != null
        ? null
        : (_recorder ??= AudioRecorder());
    late final DateTime time;
    var capturingInput = false;
    try {
      if (recorder != null && !await recorder.hasPermission()) {
        throw StateError('microphone_permission_denied');
      }
      _foregroundCommands = foreground?.commands.listen((command) {
        if (command != null) _signalInterruption(command);
        if (command == null && _isRecording && !_stopping) _commands.add(null);
      });
      final platformStart = await foreground?.start(
        radio: _radioCapture,
        chinese: _chinese(),
        sampleRate: sampleRate,
        channels: channels,
      );
      final stream = _radioCapture
          ? radio!.pcm
          : foreground != null
          ? foreground.phonePcm
          : await recorder!.startStream(
              RecordConfig(
                encoder: AudioEncoder.pcm16bits,
                sampleRate: sampleRate,
                numChannels: channels,
                streamBufferSize: 4096,
              ),
            );
      capturingInput = recorder != null;
      if (_radioCapture) {
        if (!radio!.connected) throw StateError('vrn76_not_connected');
        _radioInterruptions = radio.interruptions.listen(
          (_) => _signalInterruption('recording_radio_interrupted'),
        );
        _radioStatus = radio.changes.listen((status) {
          if (status.phase == Vrn76Phase.waiting && _isRecording) {
            _showInput('waiting');
          }
        });
      }
      if (_startupFault case final reason?) throw StateError(reason);
      final activeAt = startedAt ?? platformStart ?? _clock();
      time = activeAt;
      // Buffer the first frames while opening the file and saving its journal.
      if (_radioCapture) {
        radio!.beginRecording(activeAt);
        _radioEvidence = RadioRecordingEvidence(activeAt);
        _observeRadioDirection(radio.direction, _clock());
        _directions = radio.directions.listen((direction) {
          if (!_interrupted && !_stopping && _startupFault == null) {
            _observeRadioDirection(direction, _clock());
          }
        });
      }
      final pending = <AudioFrame>[];
      _subscription = stream.listen(
        (bytes) {
          if (bytes.isEmpty ||
              _interrupted ||
              _startupFault != null ||
              (_radioCapture && _stopping)) {
            return;
          }
          final frame = AudioFrame(
            bytes: bytes,
            sampleRate: sampleRate,
            channels: channels,
            timestamp: _clock(),
            radioReceived:
                _radioCapture && radio!.direction == RadioDirection.receive,
            recordingAudioOffset: _radioCapture ? _audioOffset : null,
          );
          _audioBytes += bytes.length;
          if (_isRecording) {
            _writeFrame(frame);
          } else {
            pending.add(frame);
            if (_audioOffset >= const Duration(seconds: 10)) {
              _signalInterruption('recording_storage_failed');
            }
          }
        },
        onError: (Object _) =>
            _signalInterruption('recording_input_unavailable'),
        onDone: () => _signalInterruption('recording_input_unavailable'),
      );
      final next = await _prepareAudio(
        activeAt,
        journal == null ? null : (path) => journal(path, activeAt),
      );
      _audioPath = next.path;
      _audioFile = next.file;
      _isRecording = true;
      _sinceFlush
        ..reset()
        ..start();
      if (_radioCapture) {
        _showInput('waiting');
      } else if (foreground != null) {
        _watchMicrophone();
      }
      for (final frame in pending) {
        _writeFrame(frame);
      }
      pending.clear();
      if (_startupFault case final reason?) _signalInterruption(reason);
    } catch (_) {
      try {
        if (capturingInput) await recorder?.stop();
      } finally {
        await _detachInput();
        await _audioFile?.close();
        _audioFile = null;
        if (_radioCapture) radio?.health.end(playable: false);
      }
      rethrow;
    } finally {
      _starting = false;
    }
    return time;
  }

  static bool _useEnglish() => false;

  void _showInput(String value) {
    if (_inputStatus == value) return;
    _inputStatus = value;
    unawaited(_foreground?.status(value));
  }

  void _watchMicrophone() {
    // A quiet room still delivers PCM. An input with no frames has failed.
    _microphoneDeadline?.cancel();
    _microphoneDeadline = Timer(
      const Duration(seconds: 4),
      () => _signalInterruption('recording_input_unavailable'),
    );
  }

  void _writeFrame(AudioFrame frame) {
    if (!_isRecording || _interrupted) return;
    try {
      _audioFile!.writeFromSync(frame.bytes);
      if (_radioCapture) {
        _writtenBytes += frame.bytes.length;
        _radio!.health.wrotePcm(
          _writtenBytes * 1000 ~/ (sampleRate * channels * 2),
        );
      }
      if (_sinceFlush.elapsed >= const Duration(seconds: 1)) {
        _audioFile!.flushSync();
        _sinceFlush.reset();
      }
    } on FileSystemException {
      _signalInterruption('recording_storage_failed');
      return;
    }
    _radioEvidence?.observePcm(frame.radioReceived);
    _showInput('recording');
    if (!_radioCapture && _foreground != null) _watchMicrophone();
    _frames.add(frame);
  }

  // Keep the microphone stream running across a boundary. No callback can
  // write to the previous file after the two references have been swapped.
  Future<
    ({
      DateTime startedAt,
      bool playable,
      bool interrupted,
      List<TranscriptSegment> radioEvidence,
    })
  >
  rotate(
    Future<void> Function(String path, DateTime startedAt) journal, {
    void Function(DateTime startedAt)? onBoundary,
  }) async {
    if (!_isRecording || _stopping) throw StateError('recording_stopped');
    final startedAt = _clock();
    final next = await _prepareAudio(
      startedAt,
      (path) => journal(path, startedAt),
    );
    // A disconnect is sealed by the session notifier. The segment journal
    // and file swap still complete together when a boundary is in progress.
    final previous = _audioFile!;
    final previousPath = _audioPath!;
    final boundary = _radioCapture ? _clock() : startedAt;
    final interrupted = _interrupted;
    final evidence =
        _radioEvidence?.snapshot(boundary, includeProof: true) ??
        const <TranscriptSegment>[];
    _audioFile = next.file;
    _audioPath = next.path;
    _audioBytes = 0;
    if (_radioCapture) {
      final radio = _radio!;
      radio.health.add(Vrn76HealthEvent.segmentCut);
      _radioEvidence = RadioRecordingEvidence(boundary);
      if (!interrupted) _observeRadioDirection(radio.direction, boundary);
    }
    _sinceFlush.reset();
    onBoundary?.call(boundary);
    await previous.close();
    final playable = await finalizeCapturedWav(previousPath);
    if (playable && _radioCapture) {
      _radio!.health.add(Vrn76HealthEvent.wavPreserved);
    }
    return (
      startedAt: boundary,
      radioEvidence: evidence,
      playable: playable,
      interrupted: interrupted,
    );
  }

  Future<({String path, RandomAccessFile file})> _prepareAudio(
    DateTime startedAt,
    Future<void> Function(String path)? journal,
  ) async {
    final dir = await _applicationDirectory();
    final audioDir = Directory(p.join(dir.path, 'audio'));
    await audioDir.create(recursive: true);
    final prefix = p.join(
      audioDir.path,
      'qso_${startedAt.microsecondsSinceEpoch}',
    );
    var suffix = 0;
    var target = File('$prefix.wav');
    while (true) {
      try {
        await target.create(exclusive: true);
        break;
      } on FileSystemException {
        if (!await target.exists()) rethrow;
        target = File('${prefix}_${++suffix}.wav');
      }
    }
    final file = await target.open(mode: FileMode.write);
    try {
      await file.writeFrom(
        wavHeader(dataLength: 0, sampleRate: sampleRate, channels: channels),
      );
      await file.flush();
      await journal?.call(target.path);
      return (path: target.path, file: file);
    } catch (_) {
      await file.close();
      await target.delete();
      rethrow;
    }
  }

  void _signalInterruption(String reason) {
    if (_stopping || _interrupted) return;
    if (!_isRecording && _starting) {
      _startupFault ??= reason;
      _radioEvidence?.observeDirection(RadioDirection.unknown, _clock());
      return;
    }
    if (!_isRecording) return;
    _interrupted = true;
    if (_radioCapture) {
      _radio!.health.add(
        Vrn76HealthEvent.recordingInterrupted,
        code: switch (reason) {
          'recording_radio_interrupted' ||
          'recording_storage_failed' ||
          'recording_input_unavailable' => reason,
          _ => 'recording_service_interrupted',
        },
      );
    }
    _radioEvidence?.observeDirection(RadioDirection.unknown, _clock());
    _interruptionReason = reason;
    _interruptions.add(null);
    // The start caller publishes its journal and RecordingSessionState first.
    Timer.run(() {
      if (!_commands.isClosed && _isRecording) _commands.add(reason);
    });
  }

  Future<void> _detachInput() async {
    _microphoneDeadline?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    await _radioInterruptions?.cancel();
    _radioInterruptions = null;
    await _radioStatus?.cancel();
    _radioStatus = null;
    await _directions?.cancel();
    _directions = null;
    await _foregroundCommands?.cancel();
    _foregroundCommands = null;
    await _foreground?.stop();
  }

  @override
  Future<String?> stop() async {
    if (!_isRecording) {
      return _audioPath;
    }

    _stopping = true;
    var playable = false;
    try {
      if (!_radioCapture) await _recorder?.stop();
    } finally {
      _isRecording = false;
      _sinceFlush.stop();
      _radioEvidence?.observeDirection(RadioDirection.unknown, _clock());
      try {
        try {
          await _detachInput();
        } finally {
          final audioFile = _audioFile;
          _audioFile = null;
          await audioFile?.close();
          playable = await finalizeCapturedWav(_audioPath!);
        }
      } finally {
        if (_radioCapture) _radio!.health.end(playable: playable);
        _stopping = false;
      }
    }
    return playable ? _audioPath : null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _frames.close();
    await _interruptions.close();
    await _commands.close();
    await _foreground?.dispose();
    await _recorder?.dispose();
  }
}
