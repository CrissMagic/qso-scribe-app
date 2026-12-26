import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/local_speech_service.dart';
import 'package:qso_scribe_app/src/services/qso_transcript_evidence.dart';
import 'package:qso_scribe_app/src/services/station_realtime_capture.dart';
import 'package:qso_scribe_app/src/services/vrn76/radio_recording_evidence.dart';

const _own = 'N1OWN';
const _rx = TranscriptSpeaker.channelReceive;
const _self = TranscriptSpeaker.self;

void main() {
  test('scoped CQ preserves a complete phonetic callsign as overheard', () {
    final examples = {
      'CQ DX Kilo Two Bravo Charlie Delta': 'K2BCD',
      'CQ CQ South America Sierra Mike Four November Oscar Tango': 'SM4NOT',
      'CQ 远距离 Bravo Victor Two Alpha Charlie Sierra over': 'BV2ACS',
    };
    for (final entry in examples.entries) {
      final evidence = QsoTranscriptEvidence([_turn(entry.key, 0)]);
      final call = evidence.calls.single;
      expect(
        (call.value, call.role, call.excerpt),
        (entry.value, QsoCallRole.overheard, entry.key),
      );
      expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
      expect(evidence.boundaries, isEmpty);
    }
  });

  test('scoped CQ requires a bounded complete spelling in a CQ call', () {
    for (final text in [
      'CQ Europe SierraMike Four November Oscar Tango',
      'CQ Europe Sierra Mike Four November Oscar Tango said another station',
      'CQ Europe please repeat Sierra Mike Four November Oscar Tango',
      'CQ Europe Sierra Mike Four',
      'CQ Europe Sierra Mike Four November Oscar Tango watts',
      'QRZ Europe Sierra Mike Four November Oscar Tango',
      'Listening in Europe Sierra Mike Four November Oscar Tango',
    ]) {
      expect(
        QsoTranscriptEvidence([_turn(text, 0)]).calls,
        isEmpty,
        reason: text,
      );
    }
  });

  test('recognizer slash reports keep both values and require a speaker', () {
    const speech =
        'This is Kilo2 Bravo Charlie Delta. You are 5/7. You gave me 5/9.';
    final unknown = QsoTranscriptEvidence([_turn(speech, 0)]);
    expect(unknown.calls.single.value, 'K2BCD');
    for (final key in [QsoFieldKey.sentRst, QsoFieldKey.receivedRst]) {
      expect(unknown.field(key).value, isEmpty);
      expect(unknown.candidates(key).map((item) => item.value), ['57', '59']);
    }
    final addressed = QsoTranscriptEvidence(
      [_turn('N1OWN, $speech', 0, speaker: _rx)],
      ownCallsign: _own,
      radioAudio: true,
    );
    expect(addressed.field(QsoFieldKey.callsign).value, 'K2BCD');
    expect(addressed.field(QsoFieldKey.sentRst).value, '59');
    expect(addressed.field(QsoFieldKey.receivedRst).value, '57');

    final noReport = QsoTranscriptEvidence([
      _turn(
        'I worked K2BCD. I received 5/70. You are 5/7/2026. I gave 5/9 watts.',
        0,
      ),
    ]);
    expect(noReport.candidates(QsoFieldKey.sentRst), isEmpty);
    expect(noReport.candidates(QsoFieldKey.receivedRst), isEmpty);
  });

  test('cross-window spelling keeps the report after the continuation', () {
    final evidence = QsoTranscriptEvidence([
      _turn('This is Sierra Mike Four', 0),
      _turn('November Oscar Tango. You are 4/6.', 1000),
    ]);
    final call = evidence.calls.single;
    expect(
      (call.value, call.role, call.turn, call.continuationTurn),
      ('SM4NOT', QsoCallRole.unknown, 0, 1),
    );
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    final report = evidence.candidates(QsoFieldKey.receivedRst).single;
    expect((report.value, report.turn, report.explicit), ('46', 1, false));
    final separate = QsoTranscriptEvidence([
      _turn('This is Bravo', 0),
      _turn('K3ABC', 1000),
    ]);
    expect(separate.calls.single.value, 'K3ABC');

    final unlabeledContact = QsoTranscriptEvidence([
      _turn('I worked Sierra Mike Four', 0),
      _turn('November Oscar Tango', 1000),
    ]);
    expect(unlabeledContact.calls.single.value, 'SM4NOT');
    expect(unlabeledContact.field(QsoFieldKey.callsign).value, isEmpty);
  });

  test('an unidentified correction cannot substitute a received station', () {
    final evidence = QsoTranscriptEvidence(
      [
        _turn(
          'N1OWN, this is K2BCD. Correction W4ABC. You are 5/7.',
          0,
          speaker: _rx,
        ),
      ],
      ownCallsign: _own,
      radioAudio: true,
    );
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    expect(evidence.field(QsoFieldKey.receivedRst).value, isEmpty);
    expect(evidence.calls.map((item) => item.value), contains('W4ABC'));
    expect(evidence.boundaries, isEmpty);
  });

  test('punctuated spelling stays verifiable without assigning a role', () {
    final evidence = QsoTranscriptEvidence([
      _turn('Break N.Z. Six B.R.K.', 0),
      _turn('Juliet Alpha, two Foxtrot Lima Sierra. Over.', 1300),
      _turn('five seven', 2600),
    ]);

    expect(
      evidence.calls.map((item) => (item.value, item.role)),
      containsAll([
        ('NZ6BRK', QsoCallRole.thirdParty),
        ('JA2FLS', QsoCallRole.unknown),
      ]),
    );
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    expect(
      evidence.field(QsoFieldKey.callsign).sourceText,
      contains('Juliet Alpha, two'),
    );
    expect(evidence.field(QsoFieldKey.sentRst).value, isEmpty);
    expect(evidence.field(QsoFieldKey.receivedRst).sourceText, 'five seven');
  });

  test(
    'spelling spans adjacent audio and a correction retains both excerpts',
    () {
      final evidence = QsoTranscriptEvidence([
        _turn('通联 Bravo Victor 两', 0, speaker: _self),
        _turn('阿尔法 B Charlie', 1200, speaker: _self),
        _turn('更正 BV2ABD，我给五勾，对方给我 five by seven', 2400, speaker: _self),
      ], ownCallsign: _own);

      final callsign = evidence.field(QsoFieldKey.callsign);
      expect(callsign.value, 'BV2ABD');
      expect(
        callsign.sourceText,
        '通联 Bravo Victor 两\n阿尔法 B Charlie\n更正 BV2ABD',
      );
      expect(evidence.boundaries, isEmpty);
      expect(evidence.field(QsoFieldKey.sentRst).value, '59');
      expect(evidence.field(QsoFieldKey.receivedRst).value, '57');
    },
  );

  test('addressed reception establishes report direction for this turn', () {
    final evidence = QsoTranscriptEvidence(
      [
        _turn(
          'N1OWN, this is Kilo Two Bravo Charlie Delta, you are five seven, you gave me five nine',
          0,
          speaker: _rx,
        ),
        _turn('Third station W3ABC, you are five six', 1700, speaker: _rx),
      ],
      ownCallsign: _own,
      radioAudio: true,
    );

    expect(evidence.field(QsoFieldKey.callsign).value, 'K2BCD');
    expect(evidence.field(QsoFieldKey.sentRst).value, '59');
    expect(evidence.field(QsoFieldKey.receivedRst).value, '57');
    expect(
      evidence.calls.map((item) => (item.value, item.role)),
      containsAll([
        ('N1OWN', QsoCallRole.target),
        ('K2BCD', QsoCallRole.counterparty),
        ('W3ABC', QsoCallRole.thirdParty),
      ]),
    );
  });

  test('calling and overhearing offer no own-contact fields', () {
    final evidence = QsoTranscriptEvidence([
      _turn('W3ABC this is N1OWN', 0, speaker: _self),
      _turn('W4ABC this is K2BCD, you are 57', 1600, speaker: _rx),
      _turn('对方呼号是 UV 5R，网格 EM12AB，频率 145.500 MHz', 3200),
    ], ownCallsign: _own);

    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    expect(evidence.field(QsoFieldKey.sentRst).value, isEmpty);
    expect(evidence.field(QsoFieldKey.receivedRst).value, isEmpty);
    expect(
      evidence.calls.map((item) => (item.value, item.role)),
      containsAll([
        ('W3ABC', QsoCallRole.target),
        ('K2BCD', QsoCallRole.overheard),
      ]),
    );
    expect(evidence.calls.map((item) => item.value), isNot(contains('UV5R')));
    expect(evidence.calls.map((item) => item.value), isNot(contains('EM12AB')));
  });

  test('a new addressed peer after sign-off suggests the new audio window', () {
    final turns = [
      _turn('N1OWN, this is Kilo Two Bravo Charlie Delta', 0, speaker: _rx),
      _turn('7/3.', 1500, speaker: _rx),
      _turn(
        'N1OWN, this is Whisky Four Alpha Bravo Charlie',
        2700,
        speaker: _rx,
      ),
    ];
    final evidence = QsoTranscriptEvidence(
      turns,
      ownCallsign: _own,
      radioAudio: true,
    );
    expect(evidence.boundaries, {2: 'W4ABC'});
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
  });

  test(
    'on-device results keep genuine repeated speech and chronological windows',
    () {
      final turns = decodeLocalSpeechSegments([
        {'text': 'CQ K2BCD', 'startMs': 1600, 'endMs': 2400},
        {'text': '[BLANK_AUDIO]', 'startMs': 800, 'endMs': 1600},
        {'text': 'CQ K2BCD', 'startMs': 0, 'endMs': 800},
        {'text': 'CQ K2BCD', 'startMs': 0, 'endMs': 800},
        {'text': 'Weak copy', 'startMs': 5000, 'endMs': 4900},
      ]);
      expect(turns.map((turn) => turn.text), [
        'CQ K2BCD',
        'CQ K2BCD',
        'Weak copy',
      ]);
      expect(turns.map((turn) => turn.startOffset?.inMilliseconds), [
        0,
        1600,
        null,
      ]);
    },
  );

  test(
    'late finals stay with their capture and retransmission counts once',
    () async {
      final first = _Provider();
      final second = _Provider();
      final counts = <bool>[];
      StationRealtimeCapture capture(_Provider provider) =>
          StationRealtimeCapture(
            resolve: () async => provider,
            onChange: () {},
            onStable: (_) {},
            onResult: counts.add,
            radioEvidence: RadioSubtitleEvidence(),
          );
      final a = capture(first);
      final b = capture(second);
      final frame = AudioFrame(
        bytes: [0, 0],
        sampleRate: 16000,
        channels: 1,
        timestamp: DateTime.utc(2026),
        radioReceived: true,
        recordingAudioOffset: Duration.zero,
      );
      a.offer(frame);
      b.offer(frame);
      await first.sent.future;
      await second.sent.future;
      first.events.add(_turn('[BLANK_AUDIO]', 0));
      final late = _turn('N1OWN this is K2BCD', 1400).copyWith(id: 'shared-id');
      first.onStop = () {
        first.events.add(late);
        first.events.add(late);
        first.events.add(_turn('CQ K2BCD', 0));
      };
      second.events.add(
        _turn('N1OWN this is W4ABC', 0).copyWith(id: 'shared-id'),
      );
      await a.finish();
      await b.finish();
      expect(a.stable.map((turn) => turn.text), ['CQ K2BCD', late.text]);
      expect(b.stable.single.text, 'N1OWN this is W4ABC');
      expect(counts, [true, true, true]);
      await first.events.close();
      await second.events.close();
    },
  );
}

TranscriptSegment _turn(
  String text,
  int start, {
  TranscriptSpeaker speaker = TranscriptSpeaker.unknown,
}) => TranscriptSegment(
  text: text,
  speaker: speaker,
  isFinal: true,
  startOffset: Duration(milliseconds: start),
  endOffset: Duration(milliseconds: start + 900),
);

class _Provider implements SpeechTranscriptionProvider {
  final events = StreamController<TranscriptSegment>.broadcast(sync: true);
  final sent = Completer<void>();
  void Function()? onStop;

  @override
  Stream<TranscriptSegment> get transcriptEvents => events.stream;

  @override
  Future<void> startSession() async {}

  @override
  Future<void> sendAudioFrame(AudioFrame frame) async => sent.complete();

  @override
  Future<void> stop() async => onStop?.call();
}
