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
      _turn('73', 1500, speaker: _rx),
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
