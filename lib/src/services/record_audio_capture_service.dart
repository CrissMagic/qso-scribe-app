import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../domain/service_contracts.dart';
import 'wav_audio.dart';

class RecordAudioCaptureService implements AudioCaptureService {
  RecordAudioCaptureService({
    AudioRecorder? recorder,
    Future<Directory> Function()? applicationDirectory,
    DateTime Function()? clock,
    this.sampleRate = 16000,
    this.channels = 1,
  }) : _recorder = recorder ?? AudioRecorder(),
       _applicationDirectory =
           applicationDirectory ?? getApplicationDocumentsDirectory,
       _clock = clock ?? DateTime.now;

  final AudioRecorder _recorder;
  final Future<Directory> Function() _applicationDirectory;
  final DateTime Function() _clock;
  final int sampleRate;
  final int channels;
  final _frames = StreamController<AudioFrame>.broadcast(sync: true);
  final _interruptions = StreamController<void>.broadcast();

  StreamSubscription<Uint8List>? _subscription;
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

    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      throw StateError('microphone_permission_denied');
    }

    final time = startedAt ?? _clock();
    late final Stream<Uint8List> stream;
    try {
      final next = await _prepareAudio(
        time,
        journal == null ? null : (path) => journal(path, time),
      );
      _audioPath = next.path;
      _audioFile = next.file;
      stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: channels,
          streamBufferSize: 4096,
        ),
      );
    } catch (_) {
      await _audioFile?.close();
      _audioFile = null;
      rethrow;
    }

    _isRecording = true;
    _sinceFlush
      ..reset()
      ..start();
    _subscription = stream.listen(
      (bytes) {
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
      },
      onError: (Object _) => _signalInterruption(),
      onDone: _signalInterruption,
    );
    return time;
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
      await _recorder.stop();
    } finally {
      _isRecording = false;
      _stopping = false;
      _sinceFlush.stop();
      await _subscription?.cancel();
      _subscription = null;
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
    await _recorder.dispose();
  }
}
