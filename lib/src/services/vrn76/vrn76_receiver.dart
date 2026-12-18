import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vrn76_audio.dart';
import 'vrn76_control.dart';

final vrn76ReceiverProvider = Provider<Vrn76Receiver>((ref) {
  final receiver = Vrn76Receiver();
  ref.onDispose(receiver.dispose);
  return receiver;
});

final vrn76StatusProvider = StreamProvider<Vrn76Status>((ref) {
  final receiver = ref.watch(vrn76ReceiverProvider);
  return Stream.multi((controller) {
    final subscription = receiver.changes.listen(controller.addSync);
    controller.onCancel = subscription.cancel;
    controller.addSync(receiver.status);
  });
});

enum Vrn76Phase { idle, connecting, waiting, receiving, closed }

typedef Vrn76Device = ({int id, String name});
typedef Vrn76Status = ({
  bool selected,
  bool listening,
  bool allowRealtime,
  Vrn76Phase phase,
  String? audioCode,
  String? controlCode,
  int frames,
  int rejected,
  int audioMs,
  double level,
  bool interrupted,
  Vrn76Tuning? tuning,
  Vrn76Battery? battery,
  int? signal,
});

class Vrn76Receiver {
  Vrn76Receiver({
    MethodChannel methods = const MethodChannel('qso_scribe/vrn76'),
    Stream<Object?>? events,
    bool? supported,
  }) : _methods = methods,
       _events = events,
       supported =
           supported ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final MethodChannel _methods;
  final Stream<Object?>? _events;
  final bool supported;
  final _changes = StreamController<Vrn76Status>.broadcast();
  final _pcm = StreamController<Uint8List>.broadcast(sync: true);
  final _interruptions = StreamController<void>.broadcast(sync: true);
  StreamSubscription<Object?>? _subscription;
  Vrn76Phase _phase = Vrn76Phase.idle;
  Vrn76Audio _audio = Vrn76Audio();
  Vrn76Control? _control;
  String? _audioCode;
  String? _controlCode;
  int _session = 0;
  bool _selected = false;
  bool _listening = false;
  bool _speakerBusy = false;
  bool _interrupted = false;
  bool _disposed = false;
  int? _device;
  bool allowRealtime = false;
  double _level = 0;
  Timer? _silence;
  final _sinceMeter = Stopwatch()..start();
  Completer<bool>? _connection;

  Stream<Vrn76Status> get changes => _changes.stream;
  Stream<Uint8List> get pcm => _pcm.stream;
  Stream<void> get interruptions => _interruptions.stream;
  bool get isRadio => _selected;
  bool get connected =>
      _phase == Vrn76Phase.waiting || _phase == Vrn76Phase.receiving;
  bool get canReconnect => _device != null;
  Vrn76Status get status {
    final control = connected ? _control : null;
    final tuning = control?.tuning;
    final age = tuning == null ? null : DateTime.now().difference(tuning.time);
    return (
      selected: _selected,
      listening: _listening,
      allowRealtime: allowRealtime,
      phase: _phase,
      audioCode: _audioCode ?? (_audio.unsupportedFormat ? 'sbc_format' : null),
      controlCode: _controlCode,
      frames: _audio.frames,
      rejected: _audio.rejected,
      audioMs: _audio.samples * 1000 ~/ Vrn76Audio.sampleRate,
      level: _level,
      interrupted: _interrupted,
      tuning: age == null || age > const Duration(seconds: 8) ? null : tuning,
      battery: control?.battery,
      signal: control?.signal,
    );
  }

  Future<List<Vrn76Device>> pairedDevices() async {
    if (!supported) return const [];
    final devices = await _methods.invokeListMethod<Map<Object?, Object?>>(
      'paired',
    );
    return [
      for (final device in devices ?? const <Map<Object?, Object?>>[])
        (id: device['id'] as int, name: device['name'] as String),
    ];
  }

  Future<bool> reconnect() async {
    final device = _device;
    return device != null && await connect(device);
  }

  Future<bool> connect(int device) async {
    if (!supported || _disposed) return false;
    _subscription ??=
        (_events ??
                const EventChannel(
                  'qso_scribe/vrn76_events',
                ).receiveBroadcastStream())
            .listen(
              _receive,
              onError: (Object _) => _closeAudio('platform_error'),
            );
    final session = ++_session;
    _device = device;
    _selected = true;
    _phase = Vrn76Phase.connecting;
    _listening = false;
    allowRealtime = false;
    _audioCode = null;
    _controlCode = null;
    _level = 0;
    _silence?.cancel();
    _audio = Vrn76Audio();
    _control?.close();
    _control = null;
    _completeConnection(false);
    final connection = _connection = Completer<bool>();
    _publish();
    try {
      await _methods.invokeMethod<void>('connect', {
        'device': device,
        'session': session,
      });
    } on PlatformException catch (error) {
      if (session == _session) _closeAudio(error.code);
    } on MissingPluginException {
      if (session == _session) _closeAudio('bluetooth_unavailable');
    }
    return connection.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        if (session == _session) _closeAudio('sdp_timeout');
        return false;
      },
    );
  }

  Future<void> disconnect({bool phone = false}) async {
    ++_session;
    _closeAudio(null);
    _control?.close();
    _control = null;
    _controlCode = null;
    allowRealtime = false;
    _selected = !phone;
    _publish();
    await _methods.invokeMethod<void>('disconnect');
  }

  Future<void> listen(bool value) async {
    if (!connected) return;
    final session = _session;
    await _methods.invokeMethod<void>('listen', value);
    if (session != _session || !connected) return;
    _listening = value;
    _publish();
  }

  void authorizeRealtime(bool value) {
    allowRealtime = connected && value;
    _publish();
  }

  void beginRecording() {
    _interrupted = false;
    _publish();
  }

  void _receive(Object? event) {
    if (event is! Map || event['session'] != _session) return;
    final kind = event['event'];
    if (event['lane'] == 'control') {
      switch (kind) {
        case 'connecting':
          _controlCode = 'control_connecting';
        case 'connected':
          _controlCode = null;
          _startControl();
        case 'closed':
          _control?.close();
          _control = null;
          _controlCode ??= event['code'] as String?;
        case 'bytes':
          _control?.receive(event['bytes'] as Uint8List);
          return;
      }
      _publish();
      return;
    }
    switch (kind) {
      case 'connected':
        if (_phase != Vrn76Phase.connecting) return;
        _phase = Vrn76Phase.waiting;
        _completeConnection(true);
        _publish();
      case 'closed':
        _closeAudio(event['code'] as String?);
      case 'bytes':
        if (connected) _receiveAudio(event['bytes'] as Uint8List);
    }
  }

  void _startControl() {
    final session = _session;
    final control = _control = Vrn76Control(
      query: (operation, channel) => _methods.invokeMethod<void>('query', {
        'session': session,
        'operation': operation,
        'channel': channel,
      }),
      decodeName: (bytes) => _methods.invokeMethod<String>('decodeName', bytes),
      changed: _publish,
      failure: (code) {
        if (_session != session || _disposed) return;
        _control = null;
        _controlCode = code;
        _publish();
        unawaited(
          _methods.invokeMethod<void>('closeControl').catchError((Object _) {}),
        );
      },
    );
    unawaited(control.start());
  }

  void _receiveAudio(Uint8List bytes) {
    final rejected = _audio.rejected;
    final decoded = _audio.receive(bytes);
    if (decoded.isEmpty) {
      if (rejected != _audio.rejected) _publish();
      return;
    }
    final wasReceiving = _phase == Vrn76Phase.receiving;
    _phase = Vrn76Phase.receiving;
    _silence?.cancel();
    _silence = Timer(const Duration(milliseconds: 900), () {
      _phase = Vrn76Phase.waiting;
      _level = 0;
      _publish();
    });
    _pcm.add(decoded);
    if (_listening && !_speakerBusy) {
      _speakerBusy = true;
      unawaited(
        _methods
            .invokeMethod<void>('speaker', decoded)
            .catchError((Object _) {
              _listening = false;
              _publish();
            })
            .whenComplete(() => _speakerBusy = false),
      );
    }
    if (!wasReceiving || _sinceMeter.elapsedMilliseconds >= 120) {
      _sinceMeter.reset();
      var peak = 0;
      final data = ByteData.sublistView(decoded);
      for (var offset = 0; offset < data.lengthInBytes; offset += 2) {
        final value = data.getInt16(offset, Endian.little).abs();
        if (value > peak) peak = value;
      }
      _level = peak / 32768;
      _publish();
    }
  }

  void _closeAudio(String? code) {
    final hadLink = connected;
    _phase = Vrn76Phase.closed;
    _audioCode = code;
    _level = 0;
    _listening = false;
    allowRealtime = false;
    _silence?.cancel();
    _completeConnection(false);
    if (hadLink && _pcm.hasListener) {
      _interrupted = true;
      _interruptions.add(null);
    }
    _publish();
  }

  void _completeConnection(bool connected) {
    _connection?.complete(connected);
    _connection = null;
  }

  void _publish() {
    if (!_disposed) _changes.add(status);
  }

  void dispose() {
    _disposed = true;
    _silence?.cancel();
    _control?.close();
    _completeConnection(false);
    unawaited(_subscription?.cancel());
    unawaited(_changes.close());
    unawaited(_pcm.close());
    unawaited(_interruptions.close());
  }
}
