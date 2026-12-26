import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/services/review_audio_clip.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';

void main() {
  late Directory root;
  late File input;
  late File output;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('qso-review-test-');
    input = File('${root.path}/input.wav');
    output = File('${root.path}/clip.wav');
  });

  tearDown(() => root.delete(recursive: true));

  test('seeks directly to a narrow window late in a long recording', () async {
    const frames = 16000 * 7200;
    final wav = await input.open(mode: FileMode.write);
    await wav.writeFrom(
      wavHeader(dataLength: frames * 2, sampleRate: 16000, channels: 1),
    );
    await wav.truncate(44 + frames * 2);
    final markers = List<int>.generate(64, (i) => i + 1);
    await wav.setPosition(44 + frames * 2 - markers.length);
    await wav.writeFrom(markers);
    await wav.close();
    final window = (
      const Duration(seconds: 7199, milliseconds: 999),
      const Duration(hours: 2),
    );
    expect(
      await writeReviewAudioClip(input, output, window, reduceNoise: false),
      isTrue,
    );
    expect((await output.readAsBytes()).skip(44), markers.skip(32));
    expect(await input.length(), 44 + frames * 2);
  });

  test(
    'both modes retain format and exact frames with a late partial block',
    () async {
      const rate = 192000;
      const frames = 192 * 44;
      final data = ByteData(frames * 4);
      for (var frame = 0; frame < frames; frame++) {
        data.setInt16(frame * 4, frame.isEven ? 32767 : -32768, Endian.little);
      }
      final bytes = [
        ...wavHeader(
          dataLength: data.lengthInBytes,
          sampleRate: rate,
          channels: 2,
        ),
        ...data.buffer.asUint8List(),
      ];
      await input.writeAsBytes(bytes);
      const window = (Duration(milliseconds: 1), Duration(milliseconds: 44));
      await writeReviewAudioClip(input, output, window, reduceNoise: false);
      final original = await output.readAsBytes();
      await writeReviewAudioClip(input, output, window, reduceNoise: true);
      final reduced = await output.readAsBytes();
      expect(reduced.take(44), original.take(44));
      expect(reduced.length, 44 + 43 * 192 * 4);
      expect(await input.readAsBytes(), bytes);
      expect(reduced, isNot(original));
      final samples = ByteData.sublistView(reduced);
      for (var offset = 44; offset < reduced.length; offset += 4) {
        expect(samples.getInt16(offset, Endian.little).abs(), lessThan(32767));
        expect(samples.getInt16(offset + 2, Endian.little), 0);
      }
    },
  );

  test(
    'rejects empty and invalid ranges and leaves cancelled work unpublished',
    () async {
      const frames = 16000;
      await input.writeAsBytes([
        ...wavHeader(dataLength: frames * 2, sampleRate: 16000, channels: 1),
        ...Uint8List(frames * 2),
      ]);
      await expectLater(
        writeReviewAudioClip(input, output, (
          Duration.zero,
          const Duration(milliseconds: 1001),
        ), reduceNoise: true),
        throwsFormatException,
      );
      await expectLater(
        writeReviewAudioClip(input, output, (
          Duration.zero,
          Duration.zero,
        ), reduceNoise: false),
        throwsArgumentError,
      );
      expect(await output.exists(), isFalse);
      var checks = 0;
      const window = (Duration.zero, Duration(seconds: 1));
      expect(
        await writeReviewAudioClip(
          input,
          output,
          window,
          reduceNoise: true,
          isCurrent: () => ++checks < 3,
        ),
        isFalse,
      );
      expect(await output.length(), lessThan(await input.length()));
      await writeReviewAudioClip(input, output, window, reduceNoise: true);
      expect((await output.readAsBytes()).skip(44), everyElement(0));
    },
  );
}
