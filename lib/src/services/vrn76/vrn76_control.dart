import 'radio_recording_evidence.dart';
import 'dart:async';
import 'dart:typed_data';

// Both public Benshi product codes identify a VR-N76-compatible radio.
// A name or a shared RFCOMM service alone cannot establish that identity.
const _n76ProductCodes = {0x0002, 0x0103};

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
    final product = (info[2] << 8) | info[3];
    return _n76ProductCodes.contains(product) ? RadioTemplate.n76 : null;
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

enum Vrn76Reading { identity, status, channel, frequency, battery, signal }

const vrn76StatusLifetime = Duration(seconds: 4);
const vrn76TuningLifetime = Duration(seconds: 8);
const vrn76BatteryLifetime = Duration(minutes: 2);

typedef Vrn76IdentityReply = ({
  int length,
  int status,
  int? product,
  int? channelCount,
});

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
    this.routeChanged,
    this.lateReply,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<void> Function(String operation, int? channel) query;
  final Future<String?> Function(Uint8List bytes) decodeName;
  final void Function() changed;
  final void Function(String code) failure;
  final void Function()? routeChanged;
  final void Function()? lateReply;
  final DateTime Function() _clock;
  final _buffer = <int>[];
  final _lateReplies = <int, bool Function(List<int>)>{};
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
  DateTime? _batteryAttemptAt;
  (String?, int?, int?)? _lastSelected;
  bool _routeChangeReported = false;
  int? _vfoHz;
  bool _leftVfo = false;
  bool _batteryPercentSupported = true;
  bool _batteryLevelSupported = true;
  bool _vfoSupported = true;
  bool identified = false;
  bool refreshed = false;
  int frames = 0;
  int parseErrors = 0;
  int? firmware;
  Vrn76IdentityReply? identityReply;
  final validAt = <Vrn76Reading, DateTime>{};
  final timeouts = <String, int>{};

  Vrn76Tuning? tuning;
  Vrn76Battery? _battery;
  bool get hasStatus =>
      _status != null &&
      (_signalAt?.add(vrn76StatusLifetime).isAfter(_clock()) ?? false);
  DateTime? get directionValidUntil => _signalAt?.add(vrn76StatusLifetime);

  RadioDirection get direction {
    final status = _status;
    final until = directionValidUntil;
    if (_closed ||
        status == null ||
        until == null ||
        !_clock().isBefore(until) ||
        !status.powered ||
        status.broadcast) {
      return RadioDirection.unknown;
    }
    if (status.tx) {
      return status.rx ? RadioDirection.overlap : RadioDirection.transmit;
    }
    return status.rx ? RadioDirection.receive : RadioDirection.idle;
  }

  Vrn76Battery? get battery {
    final at = _batteryAt;
    return at != null && _clock().isBefore(at.add(vrn76BatteryLifetime))
        ? _battery
        : null;
  }

  int? get signal {
    final at = _signalAt;
    final status = _status;
    if (at == null ||
        !_clock().isBefore(at.add(vrn76StatusLifetime)) ||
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
      if (info == null) {
        failure('control_handshake_timeout');
        close();
        return;
      }
      final identity = identityReply = (
        length: info.length,
        status: info.first,
        product: info.first == 0 && info.length >= 4
            ? (info[2] << 8) | info[3]
            : null,
        channelCount: info.first == 0 && info.length >= 10 ? info[9] : null,
      );
      if (info.length < 11 ||
          identity.status != 0 ||
          !_n76ProductCodes.contains(identity.product) ||
          identity.channelCount == 0) {
        failure('control_model_or_protocol');
        close();
        return;
      }
      _template = RadioTemplate.fromInfo(info);
      _channelCount = identity.channelCount;
      firmware = (info[5] << 8) | info[6];
      validAt[Vrn76Reading.identity] = _clock();
      identified = true;
      changed();
      // Notifications are opportunistic. REGISTER_NOTIFICATION has no
      // required reply and GET reads also work when a radio never pushes.
      for (final event in [1, 5, 6, 14]) {
        if (_closed) return;
        await query('subscribe', event).timeout(const Duration(seconds: 2));
      }
      if (_closed) return;
      _poll = Timer.periodic(const Duration(seconds: 2), (_) {
        changed();
        unawaited(refresh());
      });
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
    return _refreshing = Future.microtask(
      _refreshLoop,
    ).whenComplete(() => _refreshing = null);
  }

  Future<void> _refreshLoop() async {
    try {
      do {
        _again = false;
        await _refreshTuning();
        final lastBattery = _batteryAttemptAt;
        if (!_closed &&
            (lastBattery == null ||
                _clock().difference(lastBattery) >=
                    const Duration(minutes: 1))) {
          await _refreshBattery();
        }
        if (!_closed) {
          refreshed = true;
          changed();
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
    if (statusRevision == _statusRevision) {
      final parsed = rawStatus != null && rawStatus.first == 0
          ? _parseStatus(rawStatus.skip(1).toList())
          : null;
      if (rawStatus?.first == 0 && parsed == null) parseErrors++;
      if (_route(_status) != _route(parsed)) tuning = null;
      _setStatus(parsed);
      changed();
    }
    if (_closed || revision != _routeRevision) return;
    final status = _status;
    final settings = await _read('settings', 10);
    if (_closed) return;
    if (revision != _routeRevision) return;
    if (settings == null ||
        settings.length < 11 ||
        settings.first != 0 ||
        status?.powered == false ||
        status?.broadcast == true) {
      if (settings?.first == 0 && settings!.length < 11) parseErrors++;
      tuning = null;
      changed();
      return;
    }
    final a = (settings[1] >> 4) | (settings[10] & 0xf0);
    final b = (settings[1] & 15) | ((settings[10] & 15) << 4);
    final selection = (settings[2] >> 4) & 3;
    final dual = selection != 0;
    final side = switch (status?.side ?? selection) {
      0 when !dual => 'A',
      1 => 'A',
      2 => 'B',
      _ => null,
    };
    final reported = status?.channel;
    final receivingNow = status?.rx == true && status?.tx == false;
    final selectedId = side == 'A'
        ? a
        : side == 'B'
        ? b
        : null;
    // A unique memory ID while the receiver is active identifies the reported
    // side. Identical A/B IDs or special VFO slots cannot identify a side.
    final receivingSide = receivingNow && reported != null && a != b
        ? (reported == a
              ? 'A'
              : reported == b && dual
              ? 'B'
              : null)
        : null;
    final receivingId = receivingNow && (!dual || receivingSide != null)
        ? reported
        : null;
    final specialMode =
        reported != null && reported >= 254 && !dual && !_leftVfo;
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
      receiving: !receivingNow || (vfoChannel != null && dual)
          ? null
          : vfoChannel ?? resolved[receivingId],
      selectedSide: side,
      receivingSide: vfoChannel == null ? receivingSide : null,
      dualWatch: dual,
      time: _clock(),
    );
    final primary = tuning?.receiving ?? tuning?.selected;
    if (tuning?.selected case final selected?) {
      final next = (
        tuning!.selectedSide,
        selected.number,
        selected.frequencyHz,
      );
      if (_lastSelected != null &&
          _lastSelected != next &&
          !_routeChangeReported) {
        routeChanged?.call();
      }
      _lastSelected = next;
      _routeChangeReported = false;
    }
    if (primary != null) {
      validAt[Vrn76Reading.frequency] = _clock();
      if (primary.number != null) validAt[Vrn76Reading.channel] = _clock();
    }
    changed();
  }

  Future<Vrn76Channel?> _readChannel(int id, bool reported) async {
    if (id >= 254) {
      if (!reported || !_vfoSupported) return null;
      final reply = await _read('vfo', 36);
      if (reply != null && reply.first != 0) _vfoSupported = false;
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
    if (reply == null || reply.first != 0) return null;
    if (reply.length < 26) {
      parseErrors++;
      return null;
    }
    final hz = _frequency(reply, 6);
    if (hz == null) return null;
    final memory = id < _channelCount!;
    String? name;
    if (memory) {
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
    _batteryAttemptAt = _clock();
    Vrn76Battery? next;
    if (_batteryPercentSupported) {
      final value = await _power('batteryPercent', 4);
      if (value != null && value <= 100) {
        next = (percent: value, level: null);
      } else if (!_lateReplies.containsKey(5)) {
        _batteryPercentSupported = false;
      }
    }
    if (next == null && _batteryLevelSupported && !_closed) {
      final value = await _power('batteryLevel', 1);
      if (value != null && value != 255) {
        next = (percent: null, level: value);
      } else if (!_lateReplies.containsKey(5)) {
        _batteryLevelSupported = false;
      }
    }
    if (_closed) return;
    if (next != null) {
      _battery = next;
      _batteryAt = validAt[Vrn76Reading.battery] = _clock();
    }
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
    if (_closed || _lateReplies.containsKey(opcode)) return null;
    final result = Completer<List<int>>();
    final validate = matches ?? (_) => true;
    _pending = (opcode: opcode, matches: validate, result: result);
    try {
      await query(operation, channel).timeout(const Duration(seconds: 2));
      return await result.future.timeout(const Duration(milliseconds: 1200));
    } on TimeoutException {
      // GAIA has no transaction ID. Drain the outstanding reply before
      // issuing this opcode again, while other read types remain usable.
      if (!result.isCompleted) {
        _lateReplies[opcode] = validate;
        timeouts.update(operation, (count) => count + 1, ifAbsent: () => 1);
      }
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
        parseErrors++;
        _buffer.removeAt(0);
        continue;
      }
      final length = 8 + _buffer[3] + _buffer[2];
      if (_buffer.length < length) return;
      final frame = _buffer.sublist(0, length);
      _buffer.removeRange(0, length);
      if (frame[2] == 1 && frame.fold<int>(0, (xor, b) => xor ^ b) != 0) {
        parseErrors++;
        continue;
      }
      if (frame[4] != 0 || frame[5] != 2) continue;
      frames++;
      if (frame[3] == 0) {
        parseErrors++;
        continue;
      }
      final opcode = (frame[6] << 8) | frame[7];
      final body = frame.sublist(8, 8 + frame[3]);
      final pending = _pending;
      if (opcode == 9) {
        _notification(body);
      } else if ((opcode & 0x8000) != 0 &&
          _lateReplies[opcode & 0x7fff]?.call(body) == true) {
        _lateReplies.remove(opcode & 0x7fff);
        lateReply?.call();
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
        if (status == null) {
          parseErrors++;
          return;
        }
        final routeChanged = _route(_status) != _route(status);
        _setStatus(status);
        _statusRevision++;
        if (routeChanged) {
          _invalidateRoute();
        } else {
          changed();
        }
      case 5 || 6:
        _signalAt = null;
        _vfoHz = null;
        _statusRevision++;
        _invalidateRoute(report: true);
      case 14:
        if (body.length < 15) {
          parseErrors++;
          return;
        }
        _leftVfo =
            body[14] == 0 &&
            (_leftVfo ||
                _vfoHz != null ||
                (tuning?.selected != null && tuning?.selected?.number == null));
        _vfoHz = body[14] == 0 ? null : _frequency(body, 1);
        _signalAt = null;
        _statusRevision++;
        _invalidateRoute(report: true);
    }
  }

  void _invalidateRoute({bool report = false}) {
    _routeRevision++;
    tuning = null;
    if (report) {
      _routeChangeReported = true;
      routeChanged?.call();
    }
    changed();
    unawaited(refresh());
  }

  void _setStatus(_Status? status) {
    final channel = status?.channel;
    if (channel != null && channel < 254) _leftVfo = false;
    if (channel != null &&
        channel != _status?.channel &&
        channel < (_channelCount ?? 0)) {
      _vfoHz = null;
    }
    _status = status;
    _signalAt = status == null ? null : _clock();
    if (status != null) validAt[Vrn76Reading.status] = _clock();
    if (signal != null) validAt[Vrn76Reading.signal] = _clock();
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
    _lateReplies.clear();
  }
}
