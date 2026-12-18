import 'dart:async';
import 'dart:typed_data';

class Vrn76Channel {
  const Vrn76Channel(this.frequencyHz, this.number, this.name);

  final int frequencyHz;
  final int? number;
  final String? name;

  String get mhz {
    final digits = (frequencyHz / 1000000).toStringAsFixed(6);
    return digits.replaceFirstMapped(
      RegExp(r'(\.[0-9]{3}[0-9]*?)0+$'),
      (match) => match[1]!,
    );
  }
}

enum RadioTemplate {
  n76;

  // A protocol layout, not proof of the retail brand.
  static RadioTemplate? fromInfo(List<int> info) {
    if (info.length < 11 ||
        info[0] != 0 ||
        info[1] == 0 ||
        info[1] == 255 ||
        info[4] == 0 ||
        info[9] == 0 ||
        info[8] & 6 != 2) {
      return null;
    }
    return switch ((info[2] << 8) | info[3]) {
      2 => RadioTemplate.n76,
      _ => null,
    };
  }
}

typedef Vrn76Tuning = ({
  RadioTemplate? template,
  Vrn76Channel? other,
  Vrn76Channel? selected,
  Vrn76Channel? receiving,
  String? selectedSide,
  String? receivingSide,
  bool dualWatch,
  DateTime time,
});

typedef Vrn76Battery = ({int? percent, int? level});

typedef _Status = ({
  int? channel,
  int? region,
  int side,
  bool powered,
  bool rx,
  bool tx,
  bool broadcast,
  int? rssi,
});

/// Link-scoped, single outstanding GAIA read. No transaction ID is available.
/// Unsolicited routing updates invalidate in-progress channel snapshots.
class Vrn76Control {
  Vrn76Control({
    required this.query,
    required this.decodeName,
    required this.changed,
    required this.failure,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<void> Function(String operation, int? channel) query;
  final Future<String?> Function(Uint8List bytes) decodeName;
  final void Function() changed;
  final void Function(String code) failure;
  final DateTime Function() _clock;
  final _buffer = <int>[];
  ({int opcode, bool Function(List<int>) matches, Completer<List<int>> result})?
  _pending;
  Timer? _poll;
  bool _closed = false;
  Future<void>? _refreshing;
  bool _again = false;
  int _routeRevision = 0;
  int _statusRevision = 0;
  int? _channelCount;
  RadioTemplate? _template;
  _Status? _status;
  DateTime? _signalAt;
  DateTime? _batteryAt;
  int? _vfoHz;
  bool _batteryPercentSupported = true;
  bool _batteryLevelSupported = true;
  bool _vfoSupported = true;

  Vrn76Tuning? tuning;
  Vrn76Battery? battery;
  int? get signal {
    final at = _signalAt;
    final status = _status;
    if (at == null ||
        _clock().difference(at) > const Duration(seconds: 4) ||
        status == null ||
        !status.powered ||
        !status.rx ||
        status.tx ||
        status.broadcast) {
      return null;
    }
    return status.rssi;
  }

  Future<void> start() async {
    try {
      final info = await _read('info', 4);
      if (_closed) return;
      if (info == null ||
          info.length < 10 ||
          info[0] != 0 ||
          info[2] != 0 ||
          info[3] != 2 ||
          info[9] == 0) {
        failure('control_model_or_protocol');
        close();
        return;
      }
      _template = RadioTemplate.fromInfo(info);
      _channelCount = info[9];
      await query('subscribe', null).timeout(const Duration(seconds: 2));
      if (_closed) return;
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
      await refresh();
    } catch (_) {
      if (!_closed) failure('control_failed');
      close();
    }
  }

  Future<void> refresh() {
    if (_closed || _channelCount == null) return Future.value();
    final current = _refreshing;
    if (current != null) {
      _again = true;
      return current;
    }
    return _refreshing = _refreshLoop().whenComplete(() => _refreshing = null);
  }

  Future<void> _refreshLoop() async {
    try {
      do {
        _again = false;
        await _refreshTuning();
        final lastBattery = _batteryAt;
        if (!_again &&
            !_closed &&
            (lastBattery == null ||
                _clock().difference(lastBattery) >=
                    const Duration(minutes: 1))) {
          await _refreshBattery();
        }
      } while (_again && !_closed);
    } catch (_) {
      if (!_closed) failure('control_failed');
      close();
    }
  }

  Future<void> _refreshTuning() async {
    final revision = _routeRevision;
    final statusRevision = _statusRevision;
    final rawStatus = await _read('status', 20);
    if (_closed) return;
    if (rawStatus == null) {
      failure('control_timeout');
      close();
      return;
    }
    if (statusRevision == _statusRevision) {
      final parsed = rawStatus.first == 0
          ? _parseStatus(rawStatus.skip(1).toList())
          : null;
      if (_route(_status) != _route(parsed)) tuning = null;
      _setStatus(parsed);
      _signalAt = _clock();
      changed();
    }
    if (_closed || revision != _routeRevision) return;
    final status = _status;
    final settings = await _read('settings', 10);
    if (_closed) return;
    if (settings == null) {
      failure('control_timeout');
      close();
      return;
    }
    if (revision != _routeRevision) return;
    if (status == null ||
        !status.powered ||
        status.broadcast ||
        settings.length < 11 ||
        settings.first != 0) {
      tuning = null;
      changed();
      return;
    }
    final a = (settings[1] >> 4) | (settings[10] & 0xf0);
    final b = (settings[1] & 15) | ((settings[10] & 15) << 4);
    final dual = (settings[2] & 0x30) != 0;
    final side = switch (status.side) {
      0 when !dual => 'A',
      1 => 'A',
      2 => 'B',
      _ => null,
    };
    final reported = status.channel;
    final selectedId = side == 'A'
        ? a
        : side == 'B'
        ? b
        : null;
    // A unique memory ID while the receiver is active identifies the reported
    // side. Identical A/B IDs or special VFO slots cannot identify a side.
    final receivingSide = status.rx && !status.tx && reported != null && a != b
        ? (reported == a
              ? 'A'
              : reported == b && dual
              ? 'B'
              : null)
        : null;
    final receivingId =
        status.rx && !status.tx && (!dual || receivingSide != null)
        ? reported
        : null;
    final specialMode = reported != null && reported >= 254 && !dual;
    final resolved = <int, Vrn76Channel?>{};
    final otherId = dual && side != null ? (side == 'A' ? b : a) : null;
    final channelIds = {
      if (specialMode) reported else selectedId,
      receivingId,
      if (_template != null && otherId != null && otherId < _channelCount!)
        otherId,
    };
    for (final id in channelIds.whereType<int>()) {
      if (_closed || revision != _routeRevision) return;
      resolved[id] = await _readChannel(id, reported == id);
    }
    if (_closed || revision != _routeRevision) return;
    final vfo = _vfoHz;
    final vfoChannel = vfo == null
        ? (specialMode ? resolved[reported] : null)
        : Vrn76Channel(vfo, null, null);
    tuning = (
      template: _template,
      other: vfoChannel == null ? resolved[otherId] : null,
      selected: vfoChannel ?? (specialMode ? null : resolved[selectedId]),
      receiving: !status.rx || status.tx || (vfoChannel != null && dual)
          ? null
          : vfoChannel ?? resolved[receivingId],
      selectedSide: side,
      receivingSide: vfoChannel == null ? receivingSide : null,
      dualWatch: dual,
      time: _clock(),
    );
    changed();
  }

  Future<Vrn76Channel?> _readChannel(int id, bool reported) async {
    if (id >= 254) {
      if (!reported || !_vfoSupported) return null;
      final reply = await _read('vfo', 36);
      if (reply == null || reply.first != 0) _vfoSupported = false;
      // The four-byte legacy response does not distinguish WX from VFO.
      final hz =
          reply != null &&
              reply.length >= 15 &&
              reply.first == 0 &&
              reply[14] != 0
          ? _frequency(reply, 1)
          : null;
      return hz == null ? null : Vrn76Channel(hz, null, null);
    }
    final reply = await _read(
      'channel',
      13,
      channel: id,
      matches: (body) => body.first != 0 || (body.length > 1 && body[1] == id),
    );
    if (reply == null) {
      if (!_closed) failure('control_timeout');
      close();
      return null;
    }
    if (reply.length < 10 || reply.first != 0) return null;
    final hz = _frequency(reply, 6);
    if (hz == null) return null;
    final memory = id < _channelCount!;
    String? name;
    if (memory && reply.length >= 26) {
      final bytes = Uint8List.fromList(
        reply.skip(16).take(10).takeWhile((b) => b != 0).toList(),
      );
      if (bytes.isNotEmpty) {
        name = (await decodeName(
          bytes,
        ))?.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
      }
    }
    return Vrn76Channel(
      hz,
      memory ? id + 1 : null,
      name?.isEmpty == true ? null : name,
    );
  }

  Future<void> _refreshBattery() async {
    _batteryAt = _clock();
    Vrn76Battery? next;
    if (_batteryPercentSupported) {
      final value = await _power('batteryPercent', 4);
      if (value != null && value <= 100) {
        next = (percent: value, level: null);
      } else {
        _batteryPercentSupported = false;
      }
    }
    if (next == null && _batteryLevelSupported && !_closed) {
      final value = await _power('batteryLevel', 1);
      if (value != null && value != 255) {
        next = (percent: null, level: value);
      } else {
        _batteryLevelSupported = false;
      }
    }
    if (_closed) return;
    battery = next;
    changed();
  }

  Future<int?> _power(String operation, int type) async {
    final reply = await _read(
      operation,
      5,
      matches: (body) =>
          body.first != 0 ||
          (body.length >= 3 && body[1] == 0 && body[2] == type),
    );
    return reply != null && reply.length >= 4 && reply.first == 0
        ? reply[3]
        : null;
  }

  Future<List<int>?> _read(
    String operation,
    int opcode, {
    int? channel,
    bool Function(List<int>)? matches,
  }) async {
    if (_closed) return null;
    final result = Completer<List<int>>();
    _pending = (
      opcode: opcode,
      matches: matches ?? (_) => true,
      result: result,
    );
    try {
      await query(operation, channel).timeout(const Duration(seconds: 2));
      return await result.future.timeout(const Duration(milliseconds: 900));
    } on TimeoutException {
      return null;
    } finally {
      _pending = null;
    }
  }

  void receive(Uint8List input) {
    if (_closed) return;
    _buffer.addAll(input);
    while (_buffer.length >= 4 && !_closed) {
      if (_buffer[0] != 0xff || _buffer[1] != 1 || _buffer[2] > 1) {
        _buffer.removeAt(0);
        continue;
      }
      final length = 8 + _buffer[3] + _buffer[2];
      if (_buffer.length < length) return;
      final frame = _buffer.sublist(0, length);
      _buffer.removeRange(0, length);
      if (frame[2] == 1 && frame.fold<int>(0, (xor, b) => xor ^ b) != 0) {
        continue;
      }
      if (frame[4] != 0 || frame[5] != 2 || frame[3] == 0) continue;
      final opcode = (frame[6] << 8) | frame[7];
      final body = frame.sublist(8, 8 + frame[3]);
      final pending = _pending;
      if (opcode == 9) {
        _notification(body);
      } else if (pending != null &&
          opcode == (0x8000 | pending.opcode) &&
          !pending.result.isCompleted &&
          pending.matches(body)) {
        pending.result.complete(body);
      }
    }
  }

  void _notification(List<int> body) {
    switch (body.first) {
      case 1:
        final status = _parseStatus(body.skip(1).toList());
        if (status == null) return;
        final routeChanged = _route(_status) != _route(status);
        _setStatus(status);
        _statusRevision++;
        _signalAt = _clock();
        if (routeChanged) {
          _invalidateRoute();
        } else {
          changed();
        }
      case 5 || 6:
        _signalAt = null;
        _vfoHz = null;
        _statusRevision++;
        _invalidateRoute();
      case 14:
        if (body.length < 15) return;
        _vfoHz = body[14] == 0 ? null : _frequency(body, 1);
        _signalAt = null;
        _statusRevision++;
        _invalidateRoute();
    }
  }

  void _invalidateRoute() {
    _routeRevision++;
    tuning = null;
    changed();
    unawaited(refresh());
  }

  void _setStatus(_Status? status) {
    final channel = status?.channel;
    if (channel != null &&
        channel != _status?.channel &&
        channel < (_channelCount ?? 0)) {
      _vfoHz = null;
    }
    _status = status;
  }

  Object? _route(_Status? status) => status == null
      ? null
      : (
          status.channel,
          status.region,
          status.side,
          status.powered,
          status.rx,
          status.tx,
          status.broadcast,
        );

  _Status? _parseStatus(List<int> bytes) {
    if (bytes.length != 2 && bytes.length < 4) return null;
    final extended = bytes.length >= 4;
    final flags = bytes[0];
    return (
      channel: extended
          ? ((bytes[3] & 0x3c) << 2) | (bytes[1] >> 4)
          : (_channelCount ?? 255) <= 16
          ? bytes[1] >> 4
          : null,
      region: extended ? ((bytes[2] & 15) << 2) | (bytes[3] >> 6) : null,
      side: (flags >> 2) & 3,
      powered: (flags & 0x80) != 0,
      rx: (flags & 0x10) != 0,
      tx: (flags & 0x40) != 0,
      broadcast: (flags & 1) != 0,
      rssi: extended ? bytes[2] >> 4 : null,
    );
  }

  int? _frequency(List<int> bytes, int offset) {
    final hz =
        ((bytes[offset] & 0x3f) << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    return hz == 0 ? null : hz;
  }

  void close() {
    _closed = true;
    _poll?.cancel();
    final pending = _pending;
    if (pending != null && !pending.result.isCompleted) {
      pending.result.complete(const [255]);
    }
    _buffer.clear();
  }
}
