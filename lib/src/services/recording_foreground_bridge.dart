import 'dart:async';

import 'package:flutter/services.dart';

/// Android owns the foreground service and phone input. Dart still owns the
/// recording journal, WAV files, segment boundaries and transcription.
class RecordingForegroundBridge {
  RecordingForegroundBridge({
    MethodChannel channel = const MethodChannel(
      'qso_scribe/recording_foreground',
    ),
  }) : _channel = channel {
    _channel.setMethodCallHandler(_receive);
  }

  final MethodChannel _channel;
  final _commands = StreamController<String?>.broadcast(sync: true);
  StreamController<Uint8List>? _pcm;
  bool active = false;
  bool notificationVisible = true;

  // A null command is an explicit notification stop. Other values are faults.
  Stream<String?> get commands => _commands.stream;
  Stream<Uint8List> get phonePcm => _pcm!.stream;

  Future<DateTime> start({
    required bool radio,
    required bool chinese,
    required int sampleRate,
    required int channels,
  }) async {
    if (!radio) _pcm = StreamController<Uint8List>();
    try {
      final response = await _channel
          .invokeMapMethod<String, Object?>('start', {
            'radio': radio,
            'chinese': chinese,
            'sampleRate': sampleRate,
            'channels': channels,
          });
      active = true;
      notificationVisible = response!['notificationVisible'] == true;
      return DateTime.fromMillisecondsSinceEpoch(response['startedAt'] as int);
    } on PlatformException catch (error) {
      throw StateError(error.code);
    }
  }

  Future<void> status(String value) async {
    if (!active) return;
    try {
      await _channel.invokeMethod<void>('status', value);
    } on PlatformException {
      // Capture is still owned by the running service.
    }
  }

  Future<void> stop() async {
    try {
      if (active) await _channel.invokeMethod<void>('stop');
    } finally {
      active = false;
      final pcm = _pcm;
      _pcm = null;
      unawaited(pcm?.close());
    }
  }

  Future<void> _receive(MethodCall call) async {
    switch (call.method) {
      case 'pcm':
        _pcm?.add(call.arguments as Uint8List);
      case 'stopRequested':
        _commands.add(null);
      case 'fault':
        _commands.add(call.arguments as String);
    }
  }

  Future<void> dispose() async {
    await stop();
    _channel.setMethodCallHandler(null);
    await _commands.close();
  }
}
