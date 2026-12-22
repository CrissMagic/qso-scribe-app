import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/record_audio_capture_service.dart';
import 'package:qso_scribe_app/src/services/station_realtime_capture.dart';
import 'package:qso_scribe_app/src/services/vrn76/radio_recording_evidence.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('journal latency cannot relabel or retime buffered PCM', () async {
    final directory = await Directory.systemTemp.createTemp('qso-radio-start-');
    addTearDown(() => directory.delete(recursive: true));
    final radio = _Radio();
    addTearDown(radio.dispose);
    final base = DateTime.utc(2026);
    var now = base;
    final capture = RecordAudioCaptureService(
      radio: radio,
      clock: () => now,
      applicationDirectory: () async => directory,
    );
    addTearDown(capture.dispose);
    final frames = <AudioFrame>[];
    final subscription = capture.frames.listen(frames.add);
    addTearDown(subscription.cancel);
    final entered = Completer<void>();
    final release = Completer<void>();
    final start = capture.startCapture(
      journal: (_, _) async {
        entered.complete();
        await release.future;
      },
    );
    await entered.future;
    now = base.add(const Duration(milliseconds: 200));
    radio.setDirection(RadioDirection.overlap);
    final uncertain = _tone(530);
    radio.audio.add(uncertain);
    now = base.add(const Duration(seconds: 1));
    radio.setDirection(RadioDirection.receive);
    final received = _tone(870);
    radio.audio.add(received);
    now = base.add(const Duration(seconds: 2));
    release.complete();
    await start;
    await Future<void>.delayed(Duration.zero);
    final path = (await capture.stop())!;
    expect((await File(path).readAsBytes()).skip(44), [
      ...uncertain,
      ...received,
    ]);
    expect(frames.map((frame) => frame.radioReceived), [false, true]);
    expect(frames.map((frame) => frame.timestamp.difference(base)), [
      const Duration(milliseconds: 200),
      const Duration(seconds: 1),
    ]);
    expect(
      capture.radioEvidence.where((turn) => turn.isRadioReceptionProof),
      isEmpty,
    );
  });

  test('received PCM survives a local TX gap, overlap and rotation', () async {
    final directory = await Directory.systemTemp.createTemp('qso-radio-lanes-');
    addTearDown(() => directory.delete(recursive: true));
    final radio = _Radio();
    addTearDown(radio.dispose);
    var now = DateTime.utc(2026);
    final capture = RecordAudioCaptureService(
      radio: radio,
      clock: () => now,
      applicationDirectory: () async => directory,
    );
    addTearDown(capture.dispose);
    final speech = _Speech();
    addTearDown(speech.results.close);
    final transport = StationRealtimeCapture(
      resolve: () async => speech,
      onStable: (_) {},
      onChange: () {},
      radioEvidence: RadioSubtitleEvidence(),
    );
    final subscription = capture.frames.listen(transport.offer);
    addTearDown(subscription.cancel);
    await capture.startCapture(fromRadio: true);
    await speech.ready.future;
    final first = capture.currentAudioPath!;
    final a = _tone(530);
    final b = _tone(870);

    // Already in RX when the user starts. No own station or prior content.
    radio.audio.add(a);
    radio.audio.add(b);
    now = now.add(const Duration(seconds: 2));
    radio.setDirection(RadioDirection.transmit);
    await Future<void>.delayed(Duration.zero);
    speech.say('a', 'This is K1ABC');
    speech.say('b', 'K1ABC this is N7NEW');
    expect(
      transport.stable.map((turn) => turn.speaker),
      everyElement(TranscriptSpeaker.channelReceive),
    );

    now = now.add(const Duration(seconds: 3));
    radio.setDirection(RadioDirection.unknown);
    final cut = await capture.rotate((_, _) async {});
    expect(cut.playable, isTrue);
    final marker = cut.radioEvidence.singleWhere(
      (turn) => turn.isRadioTransmitMarker,
    );
    expect(marker.startOffset, const Duration(seconds: 2));
    expect(marker.endOffset, const Duration(seconds: 5));
    expect(marker.hasText, isFalse);
    expect((await File(first).readAsBytes()).skip(44), [...a, ...b]);

    // Bytes near a conflicting/unknown control state are retained. They cannot
    // be assigned to the local operator or inherited by the previous WAV.
    radio.audio.add(a);
    await Future<void>.delayed(Duration.zero);
    speech.say('overlap', 'There is another voice');
    expect(transport.stable.last.speaker, TranscriptSpeaker.radioUncertain);
    expect(
      transport.stable.where((turn) => turn.speaker == TranscriptSpeaker.self),
      isEmpty,
    );
    await transport.finish();
    final second = (await capture.stop())!;
    expect((await File(second).readAsBytes()).skip(44), a);
    expect(capture.radioEvidence, isEmpty);

    final post = attributeRecordedRadio([
      const TranscriptSegment(
        speaker: TranscriptSpeaker.self,
        text: 'This is K1ABC',
        isFinal: true,
      ),
    ], cut.radioEvidence);
    expect(post.first.speaker, TranscriptSpeaker.channelReceive);
    expect(post.where((turn) => turn.isRadioTransmitMarker), hasLength(1));
    expect(post.where((turn) => turn.isRadioReceptionProof), hasLength(1));
  });

  test('TX-only reports a range and produces no PCM or subtitles', () async {
    final base = DateTime.utc(2026);
    final evidence = RadioRecordingEvidence(base)
      ..observeDirection(RadioDirection.transmit, base)
      ..observeDirection(
        RadioDirection.idle,
        base.add(const Duration(seconds: 2)),
      );
    final marks = evidence.snapshot(
      base.add(const Duration(seconds: 5)),
      includeProof: true,
    );
    expect(marks, hasLength(1));
    expect(marks.single.isRadioTransmitMarker, isTrue);
    expect(formatTranscriptSegmentsForStructuring(marks), isEmpty);
    final later = attributeRecordedRadio(
      const [
        TranscriptSegment(
          speaker: TranscriptSpeaker.unknown,
          text: 'Local result',
          isFinal: true,
        ),
      ],
      const [
        TranscriptSegment(
          speaker: TranscriptSpeaker.channelReceive,
          text: '',
          isFinal: true,
          startOffset: Duration.zero,
          endOffset: Duration(seconds: 2),
        ),
      ],
    );
    expect(later.single.speaker, TranscriptSpeaker.radioUncertain);
  });

  test(
    'RX, TX and later RX share WAV order despite a gap without PCM',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'qso-radio-order-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final radio = _Radio();
      addTearDown(radio.dispose);
      final base = DateTime.utc(2026);
      var now = base;
      final capture = RecordAudioCaptureService(
        radio: radio,
        clock: () => now,
        applicationDirectory: () async => directory,
      );
      addTearDown(capture.dispose);
      final speech = _Speech();
      addTearDown(speech.results.close);
      final transport = StationRealtimeCapture(
        resolve: () async => speech,
        onStable: (_) {},
        onChange: () {},
        radioEvidence: RadioSubtitleEvidence(),
      );
      final subscription = capture.frames.listen(transport.offer);
      addTearDown(subscription.cancel);
      await capture.startCapture();
      await speech.ready.future;
      final a = _tone(530);
      final b = _tone(870);
      radio.audio.add(a);
      await Future<void>.delayed(Duration.zero);
      speech.say('a', 'This is K1ABC');
      now = base.add(const Duration(seconds: 2));
      radio.setDirection(RadioDirection.transmit);
      now = base.add(const Duration(seconds: 4));
      final liveTx = capture.radioEvidence.singleWhere(
        (turn) => turn.isRadioTransmitMarker,
      );
      now = base.add(const Duration(seconds: 5));
      radio.setDirection(RadioDirection.receive);
      radio.audio.add(b);
      await Future<void>.delayed(Duration.zero);
      speech.say('b', 'This is N7NEW');
      await transport.finish();
      final wav = await File((await capture.stop())!).readAsBytes();
      expect(wav.skip(44), [...a, ...b]);
      final ordered = orderRadioTranscript([
        ...transport.stable,
        ...capture.radioEvidence,
      ]);
      expect(
        ordered
            .where((turn) => !turn.isRadioReceptionProof)
            .map((turn) => turn.id),
        ['a', liveTx.id, 'b'],
      );
      final tx = ordered.singleWhere((turn) => turn.isRadioTransmitMarker);
      expect(tx.endOffset, const Duration(seconds: 5));
      expect(tx.recordingAudioOffset, const Duration(milliseconds: 128));
      expect(
        tx.recordingAudioOffset,
        transport.stable.last.recordingAudioOffset,
      );
    },
  );
}

Uint8List _tone(int hertz) {
  final pcm = ByteData(4096);
  for (var i = 0; i < pcm.lengthInBytes ~/ 2; i++) {
    pcm.setInt16(
      i * 2,
      (14000 * sin(2 * pi * i * hertz / 16000)).round(),
      Endian.little,
    );
  }
  return pcm.buffer.asUint8List();
}

class _Radio extends Vrn76Receiver {
  final audio = StreamController<Uint8List>.broadcast(sync: true);
  final statusEvents = StreamController<RadioDirection>.broadcast(sync: true);
  RadioDirection _direction = RadioDirection.receive;

  @override
  bool get isRadio => true;
  @override
  bool get connected => true;
  @override
  Stream<Uint8List> get pcm => audio.stream;
  @override
  Stream<RadioDirection> get directions => statusEvents.stream;
  @override
  RadioDirection get direction => _direction;

  void setDirection(RadioDirection value) {
    _direction = value;
    statusEvents.add(value);
  }

  @override
  void dispose() {
    unawaited(audio.close());
    unawaited(statusEvents.close());
    super.dispose();
  }
}

class _Speech implements SpeechTranscriptionProvider {
  final results = StreamController<TranscriptSegment>.broadcast(sync: true);
  final ready = Completer<void>();

  void say(String id, String text) => results.add(
    TranscriptSegment(
      id: id,
      speaker: TranscriptSpeaker.self,
      text: text,
      isFinal: true,
    ),
  );

  @override
  Stream<TranscriptSegment> get transcriptEvents => results.stream;
  @override
  Future<void> startSession() async => ready.complete();
  @override
  Future<void> sendAudioFrame(AudioFrame frame) async {}
  @override
  Future<void> stop() async {}
}
