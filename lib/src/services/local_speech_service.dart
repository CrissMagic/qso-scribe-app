import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/app_models.dart';
import 'transcript_timeline.dart';

class LocalSpeechService {
  const LocalSpeechService();

  static const channel = MethodChannel('qso_scribe/local_speech');

  bool get isAndroid => Platform.isAndroid;

  Future<Map<String, Object?>> modelStatus() async =>
      (await channel.invokeMapMethod<String, Object?>('status'))!;

  Future<bool> manageModel(String action) async =>
      (await channel.invokeMethod<bool>(action))!;

  Future<List<TranscriptSegment>> transcribe(String path) async {
    if (!isAndroid) throw PlatformException(code: 'local_asr_unsupported');
    final segments = (await channel.invokeListMethod<Map<Object?, Object?>>(
      'transcribe',
      path,
    ))!;
    return decodeLocalSpeechSegments(segments);
  }
}

List<TranscriptSegment> decodeLocalSpeechSegments(
  Iterable<Map<Object?, Object?>> segments,
) => normalizeRecordingTranscript([
  for (final segment in segments)
    TranscriptSegment(
      speaker: TranscriptSpeaker.unknown,
      text: segment['text'] as String,
      isFinal: true,
      startOffset: Duration(milliseconds: segment['startMs'] as int),
      endOffset: Duration(milliseconds: segment['endMs'] as int),
    ),
]);
