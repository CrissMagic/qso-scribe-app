import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_control.dart';
import 'package:qso_scribe_app/src/services/vrn76/radio_recording_evidence.dart';

void main() {
  test(
    'a missing tuning response does not prevent a battery reading',
    () async {
      final radio = _RadioReplay()..ignoreStatus = true;
      addTearDown(radio.control.close);
      await radio.control.start();

      expect(radio.control.battery, (percent: 0, level: null));
      expect(radio.control.tuning?.selected?.number, 5);
    },
  );

  test('template rejects unknown, malformed or incompatible information', () {
    for (final info in [
      [0, 1, 0, 2],
      [0, 1, 0, 1, 1, 0, 0, 0, 2, 32, 0],
      [0, 0, 0, 2, 1, 0, 0, 0, 2, 32, 0],
      [0, 1, 0, 2, 1, 0, 0, 0, 6, 32, 0],
    ]) {
      expect(RadioTemplate.fromInfo(info), isNull);
    }
  });
  test(
    'separates selected A from active B, reads RX Hz and valid zero readings',
    () async {
      final radio = _RadioReplay()..nameB = 'Repeater';
      addTearDown(radio.control.close);
      await radio.control.start();

      final tuning = radio.control.tuning!;
      expect(tuning.template, RadioTemplate.n76);
      expect(tuning.other!.frequencyHz, 438512500);
      expect(tuning.selectedSide, 'A');
      expect(tuning.receivingSide, 'B');
      expect(tuning.dualWatch, isTrue);
      expect(tuning.selected!.number, 5);
      expect(tuning.receiving!.number, 8);
      expect(tuning.receiving!.name, 'Repeater');
      expect(tuning.receiving!.frequencyHz, 438512500);
      expect(tuning.receiving!.mhz, '438.5125');
      expect(radio.control.signal, 0);
      expect(radio.control.direction, RadioDirection.receive);
      expect(radio.control.battery, (percent: 0, level: null));
      expect(radio.sent, [
        'info',
        'subscribe',
        'subscribe',
        'subscribe',
        'subscribe',
        'status',
        'settings',
        'channel',
        'channel',
        'batteryPercent',
      ]);

      radio.feed(_event(1, _status(channel: 7, rssi: 10)));
      expect(radio.control.signal, 10);
      radio.flags = 0xc4;
      radio.feed(_event(1, _status(channel: 7, rssi: 15, flags: radio.flags)));
      expect(radio.control.signal, isNull);
      expect(radio.control.direction, RadioDirection.transmit);
      radio.feed(_event(1, _status(channel: 7, flags: 0xd4)));
      expect(radio.control.direction, RadioDirection.overlap);
      await radio.control.refresh();
      expect(radio.control.tuning!.receiving, isNull);
      radio.clock = radio.clock.add(const Duration(seconds: 5));
      expect(radio.control.direction, RadioDirection.unknown);
      expect(radio.control.signal, isNull);
    },
  );

  test(
    'stale channel response cannot overwrite a tuning notification',
    () async {
      final radio = _RadioReplay();
      addTearDown(radio.control.close);
      await radio.control.start();
      expect(radio.control.tuning!.selected!.name, isNull);
      final firstChannel = Completer<void>();
      radio.holdChannel = firstChannel;
      final refreshing = radio.control.refresh();
      await radio.held.future;
      radio
        ..a = 8
        ..b = 8
        ..current = 8;
      radio.feed(_event(6, _settings(a: 8, b: 8).skip(1).toList()));
      expect(radio.control.tuning, isNull);
      expect(radio.routeChanges, 1);
      radio.visible.clear();
      radio.holdChannel = null;
      firstChannel.complete();
      await refreshing;
      expect(radio.control.tuning!.selected!.number, 9);
      expect(radio.control.tuning!.receivingSide, isNull);
      expect(radio.control.tuning!.receiving, isNull);
      expect(
        radio.visible.whereType<Vrn76Tuning>().map(
          (value) => value.selected!.number,
        ),
        everyElement(9),
      );
    },
  );

  test('expired status stays unknown when its late reply is drained', () async {
    final radio = _RadioReplay();
    addTearDown(radio.control.close);
    await radio.control.start();
    final firstStatus = radio.control.validAt[Vrn76Reading.status];
    radio.clock = radio.clock.add(vrn76StatusLifetime);
    expect(radio.control.hasStatus, isFalse);
    radio.ignoreStatus = true;
    await radio.control.refresh();
    expect(radio.control.timeouts['status'], 1);
    radio.feed(_reply(20, [0, ..._status(channel: 7, rssi: 15)]));
    expect(radio.lateReplies, 1);
    expect(radio.control.validAt[Vrn76Reading.status], firstStatus);
    expect(radio.control.signal, isNull);
    radio.ignoreStatus = false;
    await radio.control.refresh();
    expect(radio.control.signal, 0);
    expect(radio.control.validAt[Vrn76Reading.status], radio.clock);
  });

  test(
    'legacy status lacks RSSI, battery fallback preserves level zero and VFO has no number',
    () async {
      final radio = _RadioReplay()
        ..a = 252
        ..b = 2
        ..legacy = true
        ..batteryPercent = null;
      addTearDown(radio.control.close);
      await radio.control.start();
      expect(radio.control.signal, isNull);
      expect(radio.control.battery, (percent: null, level: 0));
      expect(radio.control.tuning!.selected!.number, isNull);
      expect(radio.control.tuning!.selected!.name, isNull);
      expect(radio.control.tuning!.selected!.frequencyHz, 145512500);
      expect(radio.sent, contains('batteryLevel'));
      expect(radio.sent, isNot(contains('batteryRemote')));
    },
  );

  test('unrecognized product codes never subscribe', () async {
    for (final product in [1, 3, 0x0203]) {
      final radio = _RadioReplay()..product = product;
      addTearDown(radio.control.close);
      await radio.control.start();
      expect(radio.sent, ['info']);
      expect(radio.failure, 'control_model_or_protocol');
      expect(radio.control.tuning, isNull);
    }
  });

  test(
    'initial idle special mode uses confirmed VFO flags and clears on memory change',
    () async {
      final radio = _RadioReplay()
        ..dualWatch = false
        ..current = 254
        ..flags = 0x80;
      addTearDown(radio.control.close);
      await radio.control.start();
      expect(radio.control.tuning!.selected!.frequencyHz, 145612500);
      expect(radio.control.tuning!.selected!.number, isNull);
      expect(radio.control.tuning!.receiving, isNull);
      expect(radio.sent, contains('vfo'));

      radio.feed(_event(14, [8, 173, 227, 100, ...List.filled(9, 0), 64]));
      radio.current = 4;
      radio.feed(_event(1, _status(channel: 4, flags: 0x80)));
      await radio.control.refresh();
      expect(radio.control.tuning!.selected!.number, 5);
      expect(radio.control.tuning!.selected!.frequencyHz, 145512500);
    },
  );
}

class _RadioReplay {
  _RadioReplay() {
    control = Vrn76Control(
      query: _answer,
      decodeName: (bytes) async => String.fromCharCodes(bytes),
      changed: () => visible.add(control.tuning),
      failure: (code) => failure = code,
      clock: () => clock,
      routeChanged: () => routeChanges++,
      lateReply: () => lateReplies++,
    );
  }

  late final Vrn76Control control;
  DateTime clock = DateTime(2026, 12, 18);
  final sent = <String>[];
  final visible = <Vrn76Tuning?>[];
  final held = Completer<void>();
  Completer<void>? holdChannel;
  String? failure;
  int a = 4;
  int b = 7;
  int current = 7;
  int product = 2;
  int flags = 0x94;
  int? batteryPercent = 0;
  String nameB = '';
  bool legacy = false;
  bool dualWatch = true;
  bool ignoreStatus = false;
  int routeChanges = 0;
  int lateReplies = 0;

  Future<void> _answer(String operation, int? channel) async {
    sent.add(operation);
    switch (operation) {
      case 'info':
        feed(
          _reply(4, [0, 1, product >> 8, product & 0xff, 1, 0, 0, 0, 2, 32, 0]),
        );
      case 'subscribe':
        break;
      case 'settings':
        feed(_reply(10, _settings(a: a, b: b, dualWatch: dualWatch)));
      case 'status':
        if (ignoreStatus) return;
        feed(
          _reply(20, [
            0,
            ..._status(channel: current, flags: flags, legacy: legacy),
          ]),
        );
      case 'channel':
        final heldChannel = holdChannel;
        if (heldChannel != null) {
          if (!held.isCompleted) held.complete();
          await heldChannel.future;
        }
        final id = channel!;
        final data = ByteData(26)
          ..setUint8(1, id)
          ..setUint32(2, id == 7 ? 433512500 : 145012500)
          ..setUint32(6, id == 7 ? 438512500 : 145512500);
        if (id == 7) data.buffer.asUint8List().setAll(16, nameB.codeUnits);
        feed(_reply(13, data.buffer.asUint8List()));
      case 'batteryPercent':
        feed(
          _reply(5, batteryPercent == null ? [1] : [0, 0, 4, batteryPercent!]),
        );
      case 'batteryLevel':
        feed(_reply(5, [0, 0, 1, 0]));
      case 'vfo':
        final data = ByteData(15)
          ..setUint32(1, 145612500)
          ..setUint8(14, 64);
        feed(_reply(36, data.buffer.asUint8List()));
      default:
        fail('Unexpected GAIA operation $operation');
    }
  }

  void feed(Uint8List frame) {
    control.receive(frame.sublist(0, 3));
    control.receive(frame.sublist(3));
  }
}

List<int> _status({
  required int channel,
  int flags = 0x94,
  int rssi = 0,
  bool legacy = false,
}) => [
  flags,
  (channel & 15) << 4,
  if (!legacy) ...[rssi << 4, (channel >> 4) << 2],
];

List<int> _settings({required int a, required int b, bool dualWatch = true}) =>
    [
      0,
      ((a & 15) << 4) | (b & 15),
      if (dualWatch) 0x10 else 0,
      ...List.filled(7, 0),
      (a & 0xf0) | (b >> 4),
    ];

Uint8List _event(int event, List<int> body) => Uint8List.fromList([
  255,
  1,
  0,
  body.length + 1,
  0,
  2,
  0,
  9,
  event,
  ...body,
]);

Uint8List _reply(int operation, List<int> body) =>
    Uint8List.fromList([255, 1, 0, body.length, 0, 2, 128, operation, ...body]);
