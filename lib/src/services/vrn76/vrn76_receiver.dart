import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vrn76_audio.dart';
import 'vrn76_control.dart';
import 'radio_recording_evidence.dart';
import 'vrn76_recording_health.dart';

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

enum Vrn76Freshness { missing, fresh, stale, unavailable }

enum Vrn76ControlStage {
  idle,
  connecting,
  identifying,
  reading,
  partial,
  ready,
  failed,
}

typedef Vrn76Device = ({int id, String name});
typedef Vrn76Platform = ({
  String? appVersion,
  int? appBuild,
  String? androidVersion,
  int? androidSdk,
  bool? permission,
  bool? hasBluetooth,
  bool? enabled,
  int? pairedCount,
  bool? selectedPaired,
});
typedef Vrn76Status = ({
  bool selected,
  bool listening,
  bool allowRealtime,
  Vrn76Phase phase,
  String? audioCode,
  String? controlCode,
  Vrn76ControlStage controlStage,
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
    DateTime Function()? clock,
  }) : _methods = methods,
       _events = events,
       _clock = clock ?? DateTime.now,
       supported =
           supported ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final MethodChannel _methods;
  final Stream<Object?>? _events;
  final DateTime Function() _clock;
  final bool supported;
  final _changes = StreamController<Vrn76Status>.broadcast();
  final _pcm = StreamController<Uint8List>.broadcast(sync: true);
  final _directions = StreamController<RadioDirection>.broadcast(sync: true);
  (RadioDirection, DateTime?) _lastDirection = (RadioDirection.unknown, null);
  Timer? _directionDeadline;
  final _interruptions = StreamController<void>.broadcast(sync: true);
  StreamSubscription<Object?>? _subscription;
  Vrn76Phase _phase = Vrn76Phase.idle;
  Vrn76Audio _audio = Vrn76Audio();
  Vrn76Control? _control;
  final _lastReads = <Vrn76Reading, DateTime>{};
  String? _audioCode;
  String? _controlCode;
  Vrn76ControlStage _controlStage = Vrn76ControlStage.idle;
  int _controlAttempt = 0;
  final _linkTime = Stopwatch();
  int? _audioConnectedMs;
  int? _controlConnectedMs;
  DateTime? lastAudioAt;
  int _session = 0;
  bool _selected = false;
  bool _listening = false;
  bool _speakerBusy = false;
  bool _interrupted = false;
  bool _disposed = false;
  int? _device;
  bool allowRealtime = false;
  late final health = Vrn76RecordingHealth(_clock);
  int recordingGeneration = 0;
  int get asrFrames => health.asrFrames;
  int get asrPartialResults => health.partialResults;
  int get asrFinalResults => health.finalResults;
  DateTime get now => _clock();
  double _level = 0;
  Timer? _silence;
  final _sinceMeter = Stopwatch()..start();
  Completer<bool>? _connection;

  Stream<Vrn76Status> get changes => _changes.stream;
  Stream<Uint8List> get pcm => _pcm.stream;
  Stream<RadioDirection> get directions => _directions.stream;
  RadioDirection get direction =>
      connected && _controlStage != Vrn76ControlStage.failed
      ? _control?.direction ?? RadioDirection.unknown
      : RadioDirection.unknown;
  DateTime? get directionValidUntil =>
      connected && _controlStage != Vrn76ControlStage.failed
      ? _control?.directionValidUntil
      : null;
  Stream<void> get interruptions => _interruptions.stream;
  bool get isRadio => _selected;
  bool get connected =>
      _phase == Vrn76Phase.waiting || _phase == Vrn76Phase.receiving;
  bool get canReconnect => _device != null;
  Vrn76Status get status {
    final control = _controlStage == Vrn76ControlStage.failed ? null : _control;
    final snapshot = control?.tuning;
    final tuning =
        snapshot != null && now.isBefore(snapshot.time.add(vrn76TuningLifetime))
        ? control?.direction == RadioDirection.receive
              ? snapshot
              : (
                  template: snapshot.template,
                  other: snapshot.other,
                  selected: snapshot.selected,
                  receiving: null,
                  selectedSide: snapshot.selectedSide,
                  receivingSide: null,
                  dualWatch: snapshot.dualWatch,
                  time: snapshot.time,
                )
        : null;
    final battery = control?.battery;
    final stage = control?.refreshed == true
        ? ((tuning?.selected != null || tuning?.receiving != null) &&
                  battery != null &&
                  control!.hasStatus
              ? Vrn76ControlStage.ready
              : Vrn76ControlStage.partial)
        : control?.identified == true
        ? Vrn76ControlStage.reading
        : _controlStage;
    return (
      selected: _selected,
      listening: _listening,
      allowRealtime: allowRealtime,
      phase: _phase,
      audioCode: _audioCode ?? (_audio.unsupportedFormat ? 'sbc_format' : null),
      controlCode: _controlCode,
      controlStage: stage,
      frames: _audio.frames,
      rejected: _audio.rejected,
      audioMs: _audio.samples * 1000 ~/ Vrn76Audio.sampleRate,
      level: _level,
      interrupted: _interrupted,
      tuning: tuning,
      battery: battery,
      signal: control?.signal,
    );
  }

  Map<Vrn76Reading, DateTime> get readingTimes =>
      Map.unmodifiable({..._lastReads, ...?_control?.validAt});

  Vrn76Freshness readingFreshness(Vrn76Reading reading) {
    final currentAt = _control?.validAt[reading];
    final at = currentAt ?? _lastReads[reading];
    if (at == null) return Vrn76Freshness.missing;
    if (currentAt == null || _controlStage == Vrn76ControlStage.failed) {
      return Vrn76Freshness.unavailable;
    }
    final lifetime = switch (reading) {
      Vrn76Reading.identity => null,
      Vrn76Reading.status || Vrn76Reading.signal => vrn76StatusLifetime,
      Vrn76Reading.channel || Vrn76Reading.frequency => vrn76TuningLifetime,
      Vrn76Reading.battery => vrn76BatteryLifetime,
    };
    if (lifetime != null && !now.isBefore(at.add(lifetime))) {
      return Vrn76Freshness.stale;
    }
    final current = status;
    final channel = current.tuning?.receiving ?? current.tuning?.selected;
    final available = switch (reading) {
      Vrn76Reading.identity => _control?.identified == true,
      Vrn76Reading.status => _control?.hasStatus == true,
      Vrn76Reading.channel => channel?.number != null,
      Vrn76Reading.frequency => channel != null,
      Vrn76Reading.battery => current.battery != null,
      Vrn76Reading.signal => current.signal != null,
    };
    return available ? Vrn76Freshness.fresh : Vrn76Freshness.unavailable;
  }

  Map<String, int> get readTimeouts =>
      Map.unmodifiable(_control?.timeouts ?? const {});
  Vrn76IdentityReply? get identityReply => _control?.identityReply;
  String? get firmware {
    final value = _control?.firmware;
    if (value == null || value == 0) return null;
    return '0x${value.toRadixString(16).padLeft(4, '0')}';
  }

  Future<Vrn76Platform> inspectPlatform() async {
    final data = await _methods.invokeMapMethod<String, Object?>('inspect', {
      'device': _selected ? _device : null,
    });
    String? version(String key) {
      final value = data?[key];
      return value is String &&
              RegExp(r'^[a-zA-Z0-9.+_-]{1,64}$').hasMatch(value)
          ? value
          : null;
    }

    return (
      appVersion: version('appVersion'),
      appBuild: data?['appBuild'] as int?,
      androidVersion: version('androidVersion'),
      androidSdk: data?['androidSdk'] as int?,
      permission: data?['permission'] as bool?,
      hasBluetooth: data?['hasBluetooth'] as bool?,
      enabled: data?['enabled'] as bool?,
      pairedCount: data?['pairedCount'] as int?,
      selectedPaired: data?['selectedPaired'] as bool?,
    );
  }

  String connectionDiagnostics(
    Vrn76Platform? platform, {
    bool? realtimeConfigured,
    String? activeMode,
  }) {
    final current = status;
    final now = _clock();
    final readings = readingTimes;
    final timeouts = readTimeouts;
    String age(DateTime? at) => at == null
        ? 'unknown'
        : now.difference(at).inMilliseconds.clamp(0, 1 << 53).toString();
    String utc(DateTime? at) => at?.toUtc().toIso8601String() ?? 'unknown';
    return [
      'VR-N76',
      'app_version=${platform?.appVersion ?? 'unknown'}',
      'app_build=${platform?.appBuild ?? 'unknown'}',
      'android_version=${platform?.androidVersion ?? 'unknown'}',
      'android_sdk=${platform?.androidSdk ?? 'unknown'}',
      'radio_firmware=${firmware ?? 'unknown'}',
      'bluetooth_permission=${platform?.permission ?? 'unknown'}',
      'bluetooth_supported=${platform?.hasBluetooth ?? 'unknown'}',
      'bluetooth_enabled=${platform?.enabled ?? 'unknown'}',
      'paired_count=${platform?.pairedCount ?? 'unknown'}',
      'selected_paired=${platform?.selectedPaired ?? 'unknown'}',
      'elapsed_ms=${_linkTime.elapsedMilliseconds}',
      'audio_stage=${current.phase.name}',
      if (current.audioCode != null) 'audio_code=${current.audioCode}',
      if (_audioConnectedMs != null) 'audio_connected_ms=$_audioConnectedMs',
      if (lastAudioAt case final at?) 'last_sbc_age_ms=${age(at)}',
      'last_sbc_utc=${utc(lastAudioAt)}',
      'valid_sbc_frames=${current.frames}',
      'rejected_sbc_frames=${current.rejected}',
      'decoded_audio_ms=${current.audioMs}',
      'realtime_authorized=${current.allowRealtime}',
      'realtime_configured=${realtimeConfigured ?? 'unknown'}',
      'active_mode=${activeMode ?? 'idle'}',
      'asr_frames=$asrFrames',
      'asr_partial_results=$asrPartialResults',
      'asr_final_results=$asrFinalResults',
      'recording_started_utc=${utc(health.startedAt)}',
      'recording_ended_utc=${utc(health.endedAt)}',
      'written_pcm_ms=${health.recordedMs}',
      'first_written_pcm_utc=${utc(health.firstPcmAt)}',
      'last_written_pcm_utc=${utc(health.lastPcmAt)}',
      'first_asr_input_utc=${utc(health.firstAsrAt)}',
      'last_asr_input_utc=${utc(health.lastAsrAt)}',
      'first_subtitle_utc=${utc(health.firstSubtitleAt)}',
      'last_subtitle_utc=${utc(health.lastSubtitleAt)}',
      'control_stage=${current.controlStage.name}',
      if (current.controlCode != null) 'control_code=${current.controlCode}',
      if (_controlConnectedMs != null)
        'control_connected_ms=$_controlConnectedMs',
      'control_attempts=$_controlAttempt',
      if (identityReply case final reply?) ...[
        'identity_reply_length=${reply.length}',
        'identity_reply_status=${reply.status}',
      ],
      'control_frames=${_control?.frames ?? 0}',
      'control_parse_errors=${_control?.parseErrors ?? 0}',
      'control_timeouts=${timeouts.values.fold<int>(0, (total, count) => total + count)}',
      for (final entry in timeouts.entries)
        '${entry.key}_timeouts=${entry.value}',
      for (final reading in Vrn76Reading.values) ...[
        '${reading.name}_last_valid_age_ms=${age(readings[reading])}',
        '${reading.name}_last_valid_utc=${utc(readings[reading])}',
        '${reading.name}_freshness=${readingFreshness(reading).name}',
      ],
      'tuning=${current.tuning?.selected != null || current.tuning?.receiving != null ? 'available' : 'unknown'}',
      'battery=${current.battery != null ? 'available' : 'unknown'}',
      'rf_signal=${current.signal != null ? 'available' : 'unknown'}',
      for (final entry in health.events)
        'event=${utc(entry.at)} ${entry.event.name}${entry.code == null ? '' : ' ${entry.code}'}',
    ].join('\n');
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
    if (!supported || _disposed || health.recording) return false;
    health.add(
      _device == device
          ? Vrn76HealthEvent.reconnecting
          : Vrn76HealthEvent.connecting,
    );
    _subscription ??=
        (_events ??
                const EventChannel(
                  'qso_scribe/vrn76_events',
                ).receiveBroadcastStream())
            .listen(
              _receive,
              onError: (Object _) {
                _controlFailed('platform_error');
                _closeAudio('platform_error');
              },
            );
    final session = ++_session;
    if (_device == device) {
      _lastReads.addAll(_control?.validAt ?? const {});
    } else {
      _lastReads.clear();
    }
    _device = device;
    _selected = true;
    _phase = Vrn76Phase.connecting;
    _listening = false;
    allowRealtime = false;
    _audioCode = null;
    _controlCode = null;
    _controlStage = Vrn76ControlStage.connecting;
    _controlAttempt = 1;
    _audioConnectedMs = null;
    _controlConnectedMs = null;
    lastAudioAt = null;
    _linkTime
      ..reset()
      ..start();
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
      if (session == _session) _connectFailed(_connectionCode(error.code));
    } on MissingPluginException {
      if (session == _session) _connectFailed('bluetooth_unavailable');
    }
    return connection.future.timeout(
      const Duration(seconds: 28),
      onTimeout: () {
        if (session == _session) _closeAudio('sdp_timeout');
        return false;
      },
    );
  }

  void _connectFailed(String code) {
    _controlFailed(code);
    _closeAudio(code);
  }

  Future<void> retryControl() async {
    if (_disposed ||
        !canReconnect ||
        !_selected ||
        _controlStage == Vrn76ControlStage.connecting) {
      return;
    }
    health.add(Vrn76HealthEvent.controlRetry);
    final attempt = ++_controlAttempt;
    final session = _session;
    _lastReads.addAll(_control?.validAt ?? const {});
    _control?.close();
    _control = null;
    _controlCode = null;
    _controlConnectedMs = null;
    _controlStage = Vrn76ControlStage.connecting;
    _publish();
    try {
      await _methods.invokeMethod<void>('retryControl', {
        'session': session,
        'attempt': attempt,
      });
    } on PlatformException catch (error) {
      if (session == _session && attempt == _controlAttempt) {
        _controlFailed(_connectionCode(error.code));
      }
    } on MissingPluginException {
      if (session == _session && attempt == _controlAttempt) {
        _controlFailed('bluetooth_unavailable');
      }
    }
  }

  Future<void> disconnect({bool phone = false}) async {
    ++_session;
    _lastReads.addAll(_control?.validAt ?? const {});
    _control?.close();
    _control = null;
    _controlCode = null;
    _controlStage = Vrn76ControlStage.idle;
    _linkTime.stop();
    allowRealtime = false;
    _selected = !phone;
    _closeAudio(null);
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

  void beginRecording(DateTime startedAt) {
    _interrupted = false;
    recordingGeneration++;
    health.begin(startedAt);
    _publish();
  }

  void countAsrFrame() => health.sentAsrFrame();

  void countAsrResult({required bool isFinal}) =>
      health.receivedSubtitle(isFinal: isFinal);

  void noteRecognitionUnavailable() {
    if (health.startedAt != null) {
      health.add(Vrn76HealthEvent.recognitionUnavailable);
    }
  }

  void _receive(Object? event) {
    if (event is! Map || event['session'] != _session) return;
    final kind = event['event'];
    if (event['lane'] == 'control') {
      if (event['attempt'] != _controlAttempt) return;
      switch (kind) {
        case 'connecting':
          _controlStage = Vrn76ControlStage.connecting;
        case 'connected':
          if (_controlStage != Vrn76ControlStage.connecting) return;
          _controlConnectedMs = _linkTime.elapsedMilliseconds;
          _controlStage = Vrn76ControlStage.identifying;
          health.add(Vrn76HealthEvent.controlConnected);
          _startControl();
        case 'closed':
          if (_controlStage != Vrn76ControlStage.failed) {
            _controlFailed(_connectionCode(event['code']));
          }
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
        _audioConnectedMs = _linkTime.elapsedMilliseconds;
        _phase = Vrn76Phase.waiting;
        health.add(Vrn76HealthEvent.audioConnected);
        _completeConnection(true);
        _publish();
      case 'closed':
        _closeAudio(_connectionCode(event['code']));
      case 'bytes':
        if (connected) _receiveAudio(event['bytes'] as Uint8List);
    }
  }

  void _startControl() {
    final session = _session;
    final attempt = _controlAttempt;
    bool current() =>
        session == _session && attempt == _controlAttempt && !_disposed;
    final control = _control = Vrn76Control(
      clock: _clock,
      query: (operation, channel) => _methods.invokeMethod<void>('query', {
        'session': session,
        'attempt': attempt,
        'operation': operation,
        'channel': channel,
      }),
      decodeName: (bytes) => _methods.invokeMethod<String>('decodeName', bytes),
      changed: () {
        if (current()) _publish();
      },
      routeChanged: () {
        if (current()) health.add(Vrn76HealthEvent.routeChanged);
      },
      lateReply: () {
        if (current()) health.add(Vrn76HealthEvent.lateReply);
      },
      failure: (code) {
        if (!current()) return;
        _controlFailed(code);
        unawaited(
          _methods
              .invokeMethod<void>('closeControl', {
                'session': session,
                'attempt': attempt,
              })
              .catchError((Object _) {}),
        );
      },
    );
    unawaited(control.start());
  }

  void _controlFailed(String code) {
    if (_controlStage == Vrn76ControlStage.failed && _controlCode == code) {
      return;
    }
    _control?.close();
    _controlCode = code;
    _controlStage = Vrn76ControlStage.failed;
    health.add(Vrn76HealthEvent.controlClosed, code: code);
    _publish();
  }

  String _connectionCode(Object? code) => switch (code) {
    'bluetooth_unavailable' ||
    'permission_denied' ||
    'bluetooth_off' ||
    'device_not_paired' ||
    'sdp_failed' ||
    'sdp_timeout' ||
    'link_lost' ||
    'input_overrun' ||
    'control_lost' ||
    'control_unavailable' => code as String,
    _ => 'platform_error',
  };

  void _receiveAudio(Uint8List bytes) {
    final rejected = _audio.rejected;
    final decoded = _audio.receive(bytes);
    if (decoded.isEmpty) {
      if (rejected != _audio.rejected) _publish();
      return;
    }
    lastAudioAt = _clock();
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
    if (_phase == Vrn76Phase.closed) return;
    final hadLink = connected;
    _phase = Vrn76Phase.closed;
    _audioCode = code;
    _level = 0;
    _listening = false;
    allowRealtime = false;
    _silence?.cancel();
    _completeConnection(false);
    health.add(Vrn76HealthEvent.audioClosed, code: code);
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
    if (_disposed) return;
    final latest = direction;
    final until = latest == RadioDirection.unknown ? null : directionValidUntil;
    if (_lastDirection != (latest, until)) {
      _lastDirection = (latest, until);
      _directionDeadline?.cancel();
      if (until != null) {
        _directionDeadline = Timer(until.difference(_clock()), _publish);
      }
      _directions.add(latest);
    }
    _changes.add(status);
  }

  void dispose() {
    _disposed = true;
    _directionDeadline?.cancel();
    _silence?.cancel();
    _control?.close();
    _completeConnection(false);
    unawaited(_subscription?.cancel());
    unawaited(_changes.close());
    unawaited(_pcm.close());
    unawaited(_directions.close());
    unawaited(_interruptions.close());
  }
}
