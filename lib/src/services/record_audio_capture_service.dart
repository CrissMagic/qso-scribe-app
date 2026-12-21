import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../domain/service_contracts.dart';
import 'wav_audio.dart';
import 'vrn76/vrn76_receiver.dart';

class RecordAudioCaptureService implements AudioCaptureService {
  RecordAudioCaptureService({
    AudioRecorder? recorder,
    Future<Directory> Function()? applicationDirectory,
    DateTime Function()? clock,
    this.sampleRate = 16000,
    this.channels = 1,
    Vrn76Receiver? radio,
  }) : _recorder = recorder,
       _radio = radio,
       _applicationDirectory =
           applicationDirectory ?? getApplicationDocumentsDirectory,
       _clock = clock ?? DateTime.now;

  AudioRecorder? _recorder;
  final Vrn76Receiver? _radio;
  bool _radioCapture = false;
  final Future<Directory> Function() _applicationDirectory;
  final DateTime Function() _clock;
  final int sampleRate;
  final int channels;
  final _frames = StreamController<AudioFrame>.broadcast(sync: true);
  final _interruptions = StreamController<void>.broadcast();

  StreamSubscription<Uint8List>? _subscription;
  StreamSubscription<void>? _radioInterruptions;
  RandomAccessFile? _audioFile;
  String? _audioPath;
  bool _isRecording = false;
  bool _stopping = false;
  final _sinceFlush = Stopwatch();

  @override
  Stream<AudioFrame> get frames => _frames.stream;

  String? get currentAudioPath => _audioPath;
  Stream<void> get interruptions => _interruptions.stream;

  @override
  Future<void> start() async {
    await startCapture();
  }

  Future<DateTime> startCapture({
    DateTime? startedAt,
    Future<void> Function(String path, DateTime startedAt)? journal,
  }) async {
    if (_isRecording) throw StateError('recording_already_started');

    final radio = _radio;
    _radioCapture = radio?.isRadio == true;
    final recorder = _radioCapture ? null : (_recorder ??= AudioRecorder());
    if (_radioCapture && !radio!.connected) {
      throw StateError('vrn76_not_connected');
    }
    if (recorder != null && !await recorder.hasPermission()) {
      throw StateError('microphone_permission_denied');
    }

    late final DateTime time;
    var capturingInput = false;
    try {
      final stream = recorder == null
          ? radio!.pcm
          : await recorder.startStream(
              RecordConfig(
                encoder: AudioEncoder.pcm16bits,
                sampleRate: sampleRate,
                numChannels: channels,
                streamBufferSize: 4096,
              ),
            );
      capturingInput = recorder != null;
      if (recorder == null) {
        if (!radio!.connected) throw StateError('vrn76_not_connected');
        radio.beginRecording();
        _radioInterruptions = radio.interruptions.listen(
          (_) => _signalInterruption(),
        );
      }
      final activeAt = startedAt ?? _clock();
      time = activeAt;
      // Buffer the first frames while opening the file and saving its journal.
      _subscription = stream.listen(
        _writeFrame,
        onError: (Object _) => _signalInterruption(),
        onDone: _signalInterruption,
      )..pause();
      final next = await _prepareAudio(
        activeAt,
        journal == null ? null : (path) => journal(path, activeAt),
      );
      _audioPath = next.path;
      _audioFile = next.file;
    } catch (_) {
      await _subscription?.cancel();
      _subscription = null;
      await _radioInterruptions?.cancel();
      _radioInterruptions = null;
      if (capturingInput) await recorder?.stop();
      await _audioFile?.close();
      _audioFile = null;
      rethrow;
    }

    _isRecording = true;
    _sinceFlush
      ..reset()
      ..start();
    _subscription!.resume();
    return time;
  }

  void _writeFrame(Uint8List bytes) {
    if (!_isRecording) return;
    try {
      _audioFile!.writeFromSync(bytes);
      if (_sinceFlush.elapsed >= const Duration(seconds: 1)) {
        _audioFile!.flushSync();
        _sinceFlush.reset();
      }
    } on FileSystemException {
      _signalInterruption();
      return;
    }
    _frames.add(
      AudioFrame(
        bytes: bytes,
        sampleRate: sampleRate,
        channels: channels,
        timestamp: _clock(),
      ),
    );
  }

  // Keep the microphone stream running across a boundary. No callback can
  // write to the previous file after the two references have been swapped.
  Future<({DateTime startedAt, bool playable})> rotate(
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
    _audioFile = next.file;
    _audioPath = next.path;
    _sinceFlush.reset();
    onBoundary?.call(startedAt);
    try {
      await previous.close();
      return (
        startedAt: startedAt,
        playable: await finalizeCapturedWav(previousPath),
      );
    } on FileSystemException {
      return (startedAt: startedAt, playable: false);
    }
  }

  Future<({String path, RandomAccessFile file})> _prepareAudio(
    DateTime startedAt,
    Future<void> Function(String path)? journal,
  ) async {
    final dir = await _applicationDirectory();
    final audioDir = Directory(p.join(dir.path, 'audio'));
    await audioDir.create(recursive: true);
    final path = p.join(
      audioDir.path,
      'qso_${startedAt.microsecondsSinceEpoch}.wav',
    );
    final file = await File(path).open(mode: FileMode.write);
    try {
      await file.writeFrom(
        wavHeader(dataLength: 0, sampleRate: sampleRate, channels: channels),
      );
      await file.flush();
      await journal?.call(path);
      return (path: path, file: file);
    } catch (_) {
      await file.close();
      await File(path).delete();
      rethrow;
    }
  }

  void _signalInterruption() {
    if (_isRecording && !_stopping) _interruptions.add(null);
  }

  @override
  Future<String?> stop() async {
    if (!_isRecording) {
      return _audioPath;
    }

    _stopping = true;
    try {
      if (!_radioCapture) await _recorder?.stop();
    } finally {
      _isRecording = false;
      _stopping = false;
      _sinceFlush.stop();
      await _subscription?.cancel();
      _subscription = null;
      await _radioInterruptions?.cancel();
      _radioInterruptions = null;
      final audioFile = _audioFile;
      _audioFile = null;
      await audioFile?.close();
    }
    return await finalizeCapturedWav(_audioPath!) ? _audioPath : null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _frames.close();
    await _interruptions.close();
    await _recorder?.dispose();
  }
}
