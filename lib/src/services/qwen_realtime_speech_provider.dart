import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/app_models.dart';
import '../domain/service_contracts.dart';
import 'cloud_meter.dart';

// Qwen 实时语音识别（qwen3-asr-flash-realtime）WebSocket 实现。
//
// 协议要点（官方文档：实时语音识别-千问 / Qwen-ASR Realtime）：
// - 端点固定：wss://dashscope.aliyuncs.com/api-ws/v1/realtime?model=<model>
// - 握手头：Authorization: Bearer <apiKey>（握手阶段校验，失败返回 401/403）
// - 连接后发 session.update，启用 server_vad 自动断句；服务端回 session.updated 确认
// - 持续发 input_audio_buffer.append，audio 为 base64 的 PCM16 数据
// - 部分结果：conversation.item.input_audio_transcription.text（text 已确认前缀，stash 待定后缀）
// - 最终结果：conversation.item.input_audio_transcription.completed（transcript）
// - 单句失败：conversation.item.input_audio_transcription.failed
// - 结束发 session.finish，收到 session.finished 后断开

const _qwenRealtimeWsUrl = 'wss://dashscope.aliyuncs.com/api-ws/v1/realtime';

class QwenRealtimeSpeechProvider implements SpeechTranscriptionProvider {
  QwenRealtimeSpeechProvider({
    required String apiKey,
    required String modelName,
    this.language,
    String webSocketUrl = _qwenRealtimeWsUrl,
    this.readyTimeout = const Duration(seconds: 10),
    CloudMeter? meter,
  }) : _apiKey = apiKey,
       _modelName = modelName,
       _webSocketUrl = webSocketUrl,
       _meter = meter;

  final String _apiKey;
  final String _modelName;
  final String _webSocketUrl;
  final CloudMeter? _meter;
  final Duration readyTimeout;

  // 语种提示；为 null 时不指定，交由服务端自动检测（与文件转写一致）。
  final String? language;

  WebSocket? _socket;
  int _eventSeq = 0;
  bool _stopped = false;
  bool _connectionFailed = false;
  bool _sessionFinished = false;
  bool _started = false;
  CloudAttempt? _attempt;
  int _sentBytes = 0;
  bool _knownPcmDuration = true;
  final _stopCompleter = Completer<void>();
  // 等待服务端通过 session.updated 确认客户端配置已生效。
  final _readyCompleter = Completer<void>();
  final _transcriptController = StreamController<TranscriptSegment>.broadcast();
  final _speechStarts = <String, Duration>{};
  final _speechEnds = <String, Duration>{};

  // 最近一次识别返回的语种（zh/en/yue/...），供上层参考；为 null 表示尚未识别。
  String? lastDetectedLanguage;

  @override
  Stream<TranscriptSegment> get transcriptEvents =>
      _transcriptController.stream;

  String get _wsUrl => '$_webSocketUrl?model=$_modelName';

  @override
  Future<void> startSession() async {
    if (_started || _stopped) throw StateError('streaming_already_started');
    _started = true;
    try {
      _attempt = _meter?.start(
        provider: 'qwen',
        model: _modelName,
        kind: CloudUsageKind.realtime,
        priceScope: _webSocketUrl == _qwenRealtimeWsUrl ? 'official' : null,
      );
      final connecting = WebSocket.connect(
        _wsUrl,
        headers: {'Authorization': 'Bearer $_apiKey'},
      );
      _socket = await connecting.timeout(
        readyTimeout,
        onTimeout: () {
          unawaited(
            connecting
                .then<void>((socket) async {
                  await socket.close();
                })
                .catchError((Object _) {}),
          );
          throw TimeoutException('streaming_handshake_timeout', readyTimeout);
        },
      );
      _send(_buildSessionUpdate());
      _socket!.listen(
        _onData,
        onError: _abort,
        onDone: () {
          final closedBeforeReady = !_readyCompleter.isCompleted;
          if (!_readyCompleter.isCompleted) {
            _readyCompleter.completeError(
              StateError('streaming_closed_before_ready'),
            );
          } else if (!_stopped && !_sessionFinished && !_connectionFailed) {
            _connectionFailed = true;
            if (!_transcriptController.isClosed) {
              _transcriptController.addError(
                StateError('streaming_connection_closed'),
              );
            }
          }
          if (!_stopCompleter.isCompleted) {
            _stopCompleter.complete();
          }
          if (closedBeforeReady) {
            _connectionFailed = true;
          }
          if (!_sessionFinished) unawaited(_finishUsage());
        },
        cancelOnError: true,
      );
      // 等待服务端确认 session 配置生效后再返回，确保 VAD 配置按客户端设置生效，
      // 避免首批音频按默认配置（threshold 0.2 / silence 800ms）处理。
      // 超时或就绪前断开都必须向上抛出，避免未建立实时会话时启动录音。
      await _readyCompleter.future.timeout(readyTimeout);
    } catch (_) {
      _connectionFailed = true;
      if (!_stopCompleter.isCompleted) {
        _stopCompleter.complete();
      }
      await _socket?.close();
      await _finishUsage();
      rethrow;
    }
  }

  Map<String, Object?> _buildSessionUpdate() {
    return {
      'type': 'session.update',
      'event_id': _nextEventId(),
      'session': {
        'input_audio_format': 'pcm',
        'sample_rate': 16000,
        if (language != null)
          'input_audio_transcription': {'language': language},
        'turn_detection': {
          'type': 'server_vad',
          // 官方推荐：threshold 0.0（高灵敏度）+ silence 400ms（较快断句）。
          'threshold': 0.0,
          'silence_duration_ms': 400,
        },
      },
    };
  }

  @override
  Future<void> sendAudioFrame(AudioFrame frame) async {
    final socket = _socket;
    if (_connectionFailed ||
        socket == null ||
        socket.readyState != WebSocket.open) {
      throw StateError('streaming_connection_closed');
    }
    if (_stopped) throw StateError('streaming_connection_closed');
    _send({
      'type': 'input_audio_buffer.append',
      'event_id': _nextEventId(),
      'audio': base64Encode(frame.bytes),
    });
    _sentBytes += frame.bytes.length;
    _knownPcmDuration &= frame.sampleRate == 16000 && frame.channels == 1;
  }

  @override
  Future<void> stop() async {
    if (_stopped) {
      return;
    }
    _stopped = true;
    final socket = _socket;
    if (!_connectionFailed &&
        socket != null &&
        socket.readyState == WebSocket.open) {
      _send({'type': 'session.finish', 'event_id': _nextEventId()});
    }
    await _stopCompleter.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );
    await socket?.close();
    await _finishUsage();
    if (!_transcriptController.isClosed) {
      await _transcriptController.close();
    }
  }

  Future<void> _finishUsage() async {
    await _attempt?.finish(
      outcome: _sessionFinished && !_connectionFailed
          ? CloudUsageOutcome.completed
          : CloudUsageOutcome.failed,
      audioMs: _knownPcmDuration ? (_sentBytes / 32).ceil() : null,
    );
  }

  void _onData(Object? data) {
    if (data is! String) {
      return;
    }
    Object? decoded;
    try {
      decoded = jsonDecode(data);
    } catch (_) {
      return;
    }
    if (decoded is Map<String, Object?>) {
      final type = decoded['type']?.toString();
      final item = decoded['item_id'];
      final lang = decoded['language']?.toString();
      if (lang != null && lang.isNotEmpty) {
        lastDetectedLanguage = lang;
      }
      switch (type) {
        case 'input_audio_buffer.speech_started':
          final start = decoded['audio_start_ms'];
          if (item is String && start is int && start >= 0) {
            _speechStarts.putIfAbsent(
              item,
              () => Duration(milliseconds: start),
            );
          }
          return;
        case 'input_audio_buffer.speech_stopped':
          final end = decoded['audio_end_ms'];
          if (item is String && end is int && end >= 0) {
            _speechEnds[item] = Duration(milliseconds: end);
          }
          return;
        case 'session.created':
          return;
        case 'session.updated':
          if (!_readyCompleter.isCompleted) {
            _readyCompleter.complete();
          }
          return;
        case 'session.finished':
          _sessionFinished = true;
          if (!_stopCompleter.isCompleted) {
            _stopCompleter.complete();
          }
          return;
        case 'error':
          _abort(StateError('streaming_error:${_errorMessage(decoded)}'));
          return;
        case 'conversation.item.input_audio_transcription.failed':
          _speechStarts.remove(item);
          _speechEnds.remove(item);
          // 单句识别失败：上报错误但不终止整个会话，后续句子仍可继续。
          _transcriptController.addError(
            StateError('transcription_failed:${_errorMessage(decoded)}'),
          );
          return;
      }
    }
    final segment = parseTranscriptionEvent(decoded);
    if (segment != null) {
      final id = segment.id;
      final start = segment.isFinal
          ? _speechStarts.remove(id)
          : _speechStarts[id];
      final end = segment.isFinal ? _speechEnds.remove(id) : _speechEnds[id];
      final validRange = start != null && end != null && end >= start;
      _transcriptController.add(
        segment.copyWith(
          speechStartOffset: start,
          startOffset: validRange ? start : null,
          endOffset: validRange ? end : null,
        ),
      );
    }
  }

  // 从 error / transcription.failed 事件中提取可读 message。
  String _errorMessage(Map<String, Object?> event) {
    final error = event['error'];
    if (error is Map<String, Object?>) {
      final msg = error['message'];
      if (msg != null) return msg.toString();
      final code = error['code'];
      if (code != null) return code.toString();
    }
    return error?.toString() ?? 'unknown';
  }

  void _abort(Object error, [StackTrace? stackTrace]) {
    _connectionFailed = true;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.completeError(error, stackTrace);
    }
    if (!_stopCompleter.isCompleted) {
      _stopCompleter.complete();
    }
    if (!_transcriptController.isClosed) {
      _transcriptController.addError(error, stackTrace);
    }
    unawaited(_socket?.close());
  }

  void _send(Map<String, Object?> event) {
    _socket?.add(jsonEncode(event));
  }

  String _nextEventId() => 'evt_${_eventSeq++}';
}

// 解析服务端事件为转写片段；返回 null 表示该事件不是转写结果（由调用方另行处理）。
// 抽为顶层纯函数以便单测。
TranscriptSegment? parseTranscriptionEvent(Object? raw) {
  if (raw is! Map<String, Object?>) {
    return null;
  }
  final itemId = raw['item_id'];
  switch (raw['type']) {
    case 'conversation.item.input_audio_transcription.text':
      final text = raw['text']?.toString() ?? '';
      final stash = raw['stash']?.toString() ?? '';
      return TranscriptSegment(
        id: itemId is String ? itemId : null,
        speaker: TranscriptSpeaker.unknown,
        text: '$text$stash',
        isFinal: false,
      );
    case 'conversation.item.input_audio_transcription.completed':
      return TranscriptSegment(
        id: itemId is String ? itemId : null,
        speaker: TranscriptSpeaker.unknown,
        text: raw['transcript']?.toString() ?? '',
        isFinal: true,
      );
    default:
      return null;
  }
}
