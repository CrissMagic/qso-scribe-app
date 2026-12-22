import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_counterparty.dart';

void main() {
  test(
    'counterparty power keeps its value and unit and never edits local power',
    () {
      final local = _draft.copyWith(
        power: const QsoField(value: '10 W', userEdited: true),
      );
      for (final (utterance, expected) in [
        ('发射功率五瓦', '5 W'),
        ('发射功率零点五瓦', '0.5 W'),
        ('发射功率 500 毫瓦', '500 mW'),
        ('发射功率 5 W', '5 W'),
        ('My transmit power is five watts', '5 W'),
        ('I am transmitting at 1 kW', '1 kW'),
        ("I'm running one point five watts", '1.5 W'),
      ]) {
        final result = readCounterparty(local, [
          _heard(utterance),
        ], ignoredCallsigns: {});
        expect(result.transmitPower?.value, expected, reason: utterance);
        expect(result.draft.power, local.power);
      }
      final turns = [
        _heard('我用 FT-65，原装短天线，发射功率五瓦，给你五九'),
        _heard('厂家标称最大功率十瓦，天线能承受 50 W'),
        _heard('我的发射功率是 10 W', speaker: TranscriptSpeaker.self),
        _heard('你刚才说发射功率三瓦'),
        _heard('发射功率是三瓦吗？'),
        _heard('发射功率 5 W，频率 14.270 MHz'),
        _heard('现在改成两瓦了', finalText: false),
      ];
      expect(
        readCounterparty(
          local,
          turns,
          ignoredCallsigns: {},
        ).transmitPower?.value,
        '5 W',
      );
      final partial = readCounterparty(
        local,
        turns,
        ignoredCallsigns: {},
        includePartial: true,
      );
      expect(partial.transmitPower?.value, '2 W');
      expect(partial.draft.receivedRst.value, '59');
      expect(partial.draft.power?.value, '10 W');
      final conflict = readCounterparty(local, [
        ...turns,
        _heard('我的实际发射功率 3 W'),
        _heard('同频插话，我发射功率 8 W'),
      ], ignoredCallsigns: {}).transmitPower;
      expect(conflict?.value, '5 W');
      expect(conflict?.confidence, lessThan(0.5));
      expect(conflict?.sourceText, contains('实际发射功率 3 W'));
      expect(
        readCounterparty(local, const [], ignoredCallsigns: {}).transmitPower,
        isNull,
      );
    },
  );

  test(
    'partial equipment is reversible and stable antenna details accumulate',
    () {
      final turns = [
        _heard('我在深圳南山，用 FT-65'),
        _heard('天线是原装短天线，给你五九'),
        _heard('天线长度约 20 厘米'),
        _heard('更正，手台是八重洲 FT-七零D', finalText: false),
      ];
      QsoDraft read({bool preview = false}) => readCounterparty(
        _draft,
        turns,
        ignoredCallsigns: {},
        includePartial: preview,
      ).draft;
      expect(read().rig?.value, 'FT-65');
      expect(read(preview: true).rig?.value, '八重洲 FT-70D');
      expect(read().antenna?.value, '原装短天线 · 天线长度约 20 厘米');
      expect(read().receivedRst.value, '59');
    },
  );

  test(
    'microphone rejects unattributed equipment, repetitions and self turns',
    () {
      final result = readCounterparty(
        _draft,
        [
          _heard('我用 VR-N76'),
          _heard('我是 BH4ABC，我在深圳南山，用八重洲 FT-六五'),
          _heard('天线是 Diamond SRH77CA，给你五九', speaker: TranscriptSpeaker.other),
          _heard('你说用 UV-5R，天线是室外天线', speaker: TranscriptSpeaker.other),
          _heard('My rig is IC-705.', speaker: TranscriptSpeaker.self),
          _heard('同频插话，我是 K1NEW，我用 IC-7300'),
          _heard('天线是长线天线'),
        ],
        receiveOnly: false,
        ignoredCallsigns: {'BH4OWN'},
      ).draft;
      expect(result.callsign.value, 'BH4ABC');
      expect(result.rig?.value, '八重洲 FT-65');
      expect(result.antenna?.value, 'Diamond SRH77CA');
      expect(result.receivedRst.value, '59');
    },
  );

  test('channel participants remain separate without an addressed contact', () {
    final turns = [
      _heard(
        'This is K1ABC, my rig is FT-65.',
        speaker: TranscriptSpeaker.channelReceive,
      ),
      _heard(
        'K1ABC this is N7NEW, you are 55.',
        speaker: TranscriptSpeaker.channelReceive,
      ),
      _heard(
        'K1OWN, I have heard them.',
        speaker: TranscriptSpeaker.channelReceive,
      ),
      _heard('My call is K1OWN.', speaker: TranscriptSpeaker.radioUncertain),
    ];
    expect(turns.map(radioReportedCallsign), ['K1ABC', 'N7NEW', null, null]);
    final result = applyVrn76Counterparty(
      _draft,
      turns,
      ignoredCallsigns: {'K1OWN'},
    );
    expect(result.callsign.value, isEmpty);
    expect(result.rig, isNull);
    expect(result.receivedRst.value, isEmpty);
  });

  test('multiple addressed calls are ambiguous across result boundaries', () {
    const a = 'K1OWN this is K1ABC';
    const b = 'K1OWN this is N7NEW';
    for (final texts in [
      ['$a. $b.'],
      [a, b],
      ['$a or N7NEW.'],
      ['$a, or N7NEW.'],
      ['$a $b'],
      ['$a. This is N7NEW.'],
      [a, 'This is N7NEW.'],
    ]) {
      final turns = [
        for (final text in texts)
          _heard(text, speaker: TranscriptSpeaker.channelReceive),
      ];
      final result = applyVrn76Counterparty(
        _draft,
        turns,
        ignoredCallsigns: {'K1OWN'},
      );
      expect(result.callsign.value, isEmpty, reason: '$texts');
      expect(result.sentRst.value, isEmpty);
      expect(result.receivedRst.value, isEmpty);
    }
  });

  test(
    'only final reception expressly addressed to this station can suggest a contact',
    () {
      const locked = QsoField(value: 'confirmed', userEdited: true);
      final turns = [
        _heard(
          'K1OWN this is K1ABC',
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _heard(
          'Third station this is N7NEW',
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _heard('My rig is IC-705.', speaker: TranscriptSpeaker.channelReceive),
        _heard(
          'K1OWN this is W3BAD',
          finalText: false,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _heard(
          'K1OWN this is W4BAD',
          speaker: TranscriptSpeaker.radioUncertain,
        ),
      ];
      final draft = applyVrn76Counterparty(
        _draft.copyWith(qth: locked),
        turns,
        ignoredCallsigns: {'K1OWN'},
      );
      expect(draft.callsign.value, 'K1ABC');
      expect(draft.qth, locked);
      expect(draft.rig, isNull);
      expect(draft.receivedRst.value, isEmpty);

      final ambiguous = applyVrn76Counterparty(
        _draft,
        [
          ...turns,
          _heard(
            'K1OWN this is W2NEW',
            speaker: TranscriptSpeaker.channelReceive,
          ),
        ],
        ignoredCallsigns: {'K1OWN'},
      );
      expect(ambiguous.callsign.value, isEmpty);
    },
  );
}

TranscriptSegment _heard(
  String text, {
  bool finalText = true,
  TranscriptSpeaker speaker = TranscriptSpeaker.unknown,
}) => TranscriptSegment(text: text, isFinal: finalText, speaker: speaker);

const _draft = QsoDraft(
  callsign: QsoField(value: ''),
  dateTime: QsoField(value: null),
  band: QsoField(value: ''),
  frequency: QsoField(value: ''),
  mode: QsoField(value: ''),
  sentRst: QsoField(value: ''),
  receivedRst: QsoField(value: ''),
  status: LogStatus.needsReview,
);
