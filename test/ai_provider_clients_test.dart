import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qso_scribe_app/src/domain/provider_catalog.dart';
import 'package:qso_scribe_app/src/services/ai_provider_clients.dart';

void main() {
  test(
    'connection probe sends a synthetic prompt and retains only the HTTP code on failure',
    () async {
      final transport = MockClient.streaming((request, body) async {
        expect(request.followRedirects, isFalse);
        expect(request.headers['Authorization'], 'Bearer fixture-key');
        expect(request.url.path, '/v1/chat/completions');
        expect(jsonDecode(utf8.decode(await body.toBytes())), {
          'model': 'fixture-model',
          'max_tokens': 1,
          'messages': [
            {'role': 'user', 'content': 'ping'},
          ],
        });
        return http.StreamedResponse(
          Stream.value(utf8.encode('private server response')),
          401,
        );
      });
      addTearDown(transport.close);
      await expectLater(
        ProviderStructuringClient(transport).probe(
          descriptor: descriptorFor(AiProvider.openai),
          baseUrl: 'https://example.test/v1',
          apiKey: 'fixture-key',
          modelName: 'fixture-model',
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'safe message',
            'connection_test_failed:401',
          ),
        ),
      );
    },
  );

  test('仅支持热词的 ASR 接收去重后的会话呼号', () async {
    final dir = await Directory.systemTemp.createTemp('qso-asr-client-test-');
    addTearDown(() => dir.delete(recursive: true));
    final audio = File('${dir.path}${Platform.pathSeparator}sample.wav');
    await audio.writeAsBytes(const [0, 1, 2, 3]);

    final requests = <http.MultipartRequest>[];
    final httpClient = MockClient.streaming((request, bodyStream) async {
      requests.add(request as http.MultipartRequest);
      await bodyStream.toBytes();
      return http.StreamedResponse(
        Stream.value(utf8.encode('{"text":"CQ test"}')),
        200,
      );
    });
    addTearDown(httpClient.close);
    final client = ProviderAsrClient(httpClient);

    await client.transcribe(
      descriptor: descriptorFor(AiProvider.zhipu),
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      modelName: 'glm-asr-2512',
      audioPath: audio.path,
      contextualHotWords: const ['BA1SELF', 'qth', 'F/BA1SELF/P'],
    );
    await client.transcribe(
      descriptor: descriptorFor(AiProvider.openai),
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      modelName: 'whisper-1',
      audioPath: audio.path,
      contextualHotWords: const ['BA1SELF'],
    );

    final zhipuHotWords = requests.first.fields['hot_words']!;
    expect(zhipuHotWords, contains('BA1SELF:20'));
    expect(zhipuHotWords, contains('F/BA1SELF/P:20'));
    expect(RegExp(r'(?:^|,)QTH:').allMatches(zhipuHotWords), hasLength(1));
    expect(requests.last.fields, isNot(contains('hot_words')));
  });
}
