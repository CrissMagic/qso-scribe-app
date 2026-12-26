import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/services/heuristic_qso_structuring_service.dart';

void main() {
  const service = HeuristicQsoStructuringService();

  test('signal reports do not become frequencies in a live draft', () {
    const report = 'This is K1FIX. Sent RST 59, received RST 57.';
    expect(
      service.createDraftFromText(rawText: report).frequency.value,
      isEmpty,
    );
    expect(
      service
          .createDraftFromText(rawText: '$report On 7.100 MHz USB.')
          .frequency
          .value,
      '7.100',
    );
  });

  test('启发式提取的每个有值字段都保留来源片段', () {
    final draft = service.createDraftFromText(
      rawText: 'I worked K1ABC on 14.250 SSB, I sent 59, I received 57',
    );

    expect(draft.callsign.sourceText, isNotEmpty);
    expect(draft.band.sourceText, isNotEmpty);
    expect(draft.frequency.sourceText, isNotEmpty);
    expect(draft.mode.sourceText, isNotEmpty);
    expect(draft.sentRst.sourceText, isNotEmpty);
    expect(draft.receivedRst.sourceText, isNotEmpty);
  });

  test('调用方提供的 QSO 开始时间不伪造转写来源', () {
    final startedAt = DateTime(2026, 7, 17, 9, 30);
    final draft = service.createDraftFromText(
      rawText: 'K1ABC on 20m SSB',
      dateTime: startedAt,
    );

    expect(draft.dateTime.value, startedAt);
    expect(draft.dateTime.confidence, 1);
    expect(draft.dateTime.sourceText, isNull);
  });

  test('启发式解析忽略我方资料，只保留真实转写', () {
    final draft = service.createDraftFromText(
      rawText:
          '[我方资料] callsign=BA1SELF; qth=Beijing\n'
          '[待确认] K1ABC on 14.250 SSB',
    );

    expect(draft.callsign.value, isEmpty);
    expect(draft.rawTranscript, '[待确认] K1ABC on 14.250 SSB');
    expect(draft.callsign.sourceText, contains('K1ABC'));
    expect(draft.callsign.sourceText, isNot(contains('BA1SELF')));
  });

  test('启发式解析跳过我方呼号并继续提取对方呼号', () {
    final draft = service.createDraftFromText(
      rawText: 'BA1SELF this is K1ABC on 14.250 SSB',
      ignoredCallsigns: const {'BA1SELF'},
    );

    expect(draft.callsign.value, 'K1ABC');
  });
}
