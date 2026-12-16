import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/token_usage_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/cloud_usage.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/cloud_meter.dart';
import 'package:qso_scribe_app/src/services/cloud_network.dart';
import 'package:qso_scribe_app/src/services/local_speech_service.dart';
import 'package:qso_scribe_app/src/services/qso_processing_service.dart';
import 'package:qso_scribe_app/src/services/qwen_realtime_speech_provider.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/cloud_usage_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'v14 history keeps tokens and calls with unknown duration and price',
    () async {
      final root = await Directory.systemTemp.createTemp('usage-v14');
      addTearDown(() => root.delete(recursive: true));
      final path = p.join(root.path, 'fixture.db');
      final legacy = await AppDatabase(databasePath: path).instance;
      for (final column in ['audio_ms', 'outcome', 'price_scope']) {
        await legacy.execute('ALTER TABLE token_usage DROP COLUMN $column');
      }
      await legacy.insert('token_usage', {
        'id': 'existing',
        'created_at': DateTime.utc(2026, 11, 4).toIso8601String(),
        'provider': 'openai',
        'model': 'whisper-1',
        'task_type': 'transcription',
        'total_tokens': 14,
      });
      await legacy.setVersion(14);
      await legacy.close();

      final db = AppDatabase(databasePath: path);
      final usage = TokenUsageRepository(db);
      final rows = await usage.listRecords();
      addTearDown(() async => (await db.instance).close());
      expect(rows.single.totalTokens, 14);
      expect(rows.single.outcome, isNull);
      expect(UsageTotals(rows).unknownDurations, 1);
      expect(UsageTotals(rows).unknownCosts, 1);
      expect(UsageTotals(rows).estimates, isEmpty);
    },
  );

  test(
    'calendar windows, unknown prices, separate currencies and persisted budget reminders',
    () async {
      final fixture = await _Fixture.create(const CloudNetwork());
      addTearDown(fixture.dispose);
      final app = fixture.app;
      final ledger = app.read(tokenUsageRepositoryProvider);
      final settings = app.read(settingsRepositoryProvider);
      final current = DateTime(2026, 12, 1);
      final previous = current.subtract(const Duration(milliseconds: 1));
      final january = DateTime(2027, 1, 1);
      Future<void> add(
        String provider,
        String model,
        DateTime date, {
        int? audioMs,
        String? scope = 'official',
      }) => ledger.insertRecord(
        provider: provider,
        model: model,
        taskType: 'backfill',
        usage: null,
        createdAt: date,
        audioMs: audioMs,
        priceScope: scope,
        outcome: CloudUsageOutcome.completed,
      );
      await add('openai', 'whisper-1', previous, audioMs: 60000);
      await add('openai', 'whisper-1', current, audioMs: 60000);
      await add('qwen', 'qwen3-asr-flash', current, audioMs: 10000);
      await add('openai', 'whisper-1', current, audioMs: 60000, scope: null);
      await add('openai', 'whisper-1', current);
      await add('openai', 'whisper-1', january, audioMs: 60000);
      final rows = await ledger.listRecords();
      final month = UsageTotals(UsagePeriod.thisMonth.select(rows, current));
      expect(UsagePeriod.lastMonth.select(rows, current), hasLength(1));
      expect(UsagePeriod.allTime.select(rows, current), hasLength(6));
      expect(month.audioMs, 130000);
      expect(month.unknownDurations, 1);
      expect(month.unknownCosts, 2);
      expect(month.estimates[UsageCurrency.usd], closeTo(0.006, 1e-12));
      expect(month.estimates[UsageCurrency.cny], closeTo(0.0022, 1e-12));
      expect(budgetReached(0.007, month.estimates[UsageCurrency.usd]), isFalse);
      expect(budgetReached(0.006, month.estimates[UsageCurrency.usd]), isTrue);

      fixture.now = current;
      await settings.saveMonthlyCloudBudgets({
        UsageCurrency.usd: 0.006,
        UsageCurrency.cny: 2,
      });
      await app.read(cloudBudgetsProvider.future);
      expect(await app.read(cloudBudgetRemindersProvider.future), [
        UsageCurrency.usd,
      ]);
      await settings.rememberCloudBudgetReminder(
        UsageCurrency.usd,
        budgetMonth(current),
      );
      await fixture.restart();
      await fixture.app.read(cloudBudgetsProvider.future);
      expect(
        await fixture.app.read(cloudBudgetRemindersProvider.future),
        isEmpty,
      );
      fixture.now = january;
      fixture.app.invalidate(cloudBudgetRemindersProvider);
      expect(await fixture.app.read(cloudBudgetRemindersProvider.future), [
        UsageCurrency.usd,
      ]);
    },
  );

  test(
    'offline, mobile and unknown are deferred; Wi-Fi resumes the same station row',
    () async {
      final network = _Network(CloudNetworkStatus.offline);
      final fixture = await _Fixture.create(network);
      addTearDown(network.close);
      addTearDown(fixture.dispose);
      await fixture.configureAsr();
      final entry = await fixture.queue();
      await fixture.app
          .read(settingsRepositoryProvider)
          .saveCloudBackfillWifiOnly(true);
      await fixture.drain();
      expect(fixture.requests, isEmpty);
      expect(await fixture.record(entry.id), RecordingStatus.queued);
      expect(await fixture.usage(), isEmpty);

      await fixture.restart();
      fixture.app.listen(stationQueueProvider, (_, _) {});
      for (final status in [
        CloudNetworkStatus.connected,
        CloudNetworkStatus.unknown,
      ]) {
        network.status = status;
        await fixture.drain();
        expect(fixture.requests, isEmpty);
        expect(await fixture.record(entry.id), RecordingStatus.queued);
        expect(await entry.file.readAsBytes(), entry.bytes);
      }
      network.switchTo(CloudNetworkStatus.wifi);
      await _until(() async => await fixture.record(entry.id) == null);
      expect(fixture.requests, ['/v1/audio/transcriptions']);
      expect((await fixture.usage()).single.taskType, 'backfill');
      expect((await fixture.usage()).single.audioMs, 1000);
      expect(
        (await fixture.app.read(qsoRepositoryProvider).listQsos()).single.id,
        entry.id,
      );
      expect(await entry.file.readAsBytes(), entry.bytes);
      await fixture.drain();
      expect(fixture.requests, hasLength(1));
    },
  );

  test(
    'closing authorization between ASR and structuring keeps a transcript checkpoint',
    () async {
      final network = _Network(CloudNetworkStatus.wifi);
      final fixture = await _Fixture.create(network);
      addTearDown(network.close);
      addTearDown(fixture.dispose);
      await fixture.configureAsr(structuring: true);
      final entry = await fixture.queue();
      fixture.onRequest = (request) async {
        if (request.url.path.endsWith('/transcriptions')) {
          await fixture.app
              .read(settingsRepositoryProvider)
              .saveCloudBackfillPaused(true);
        }
      };
      await fixture.drain();
      expect(fixture.requests, ['/v1/audio/transcriptions']);
      expect(await fixture.record(entry.id), RecordingStatus.queued);
      final draft = await fixture.app
          .read(qsoRepositoryProvider)
          .findQso(entry.id);
      expect(draft?.rawTranscript, 'Synthetic fixture K1FIX');
      await fixture.restart();
      await fixture.drain();
      expect(fixture.requests, hasLength(1));
      final db = await fixture.db.instance;
      await db.update('station_sessions', {'allow_cloud': 0});
      await fixture.app
          .read(settingsRepositoryProvider)
          .saveCloudBackfillPaused(false);
      await fixture.drain();
      expect(fixture.requests, hasLength(1));
      expect(await fixture.record(entry.id), RecordingStatus.queued);
      await db.update('station_sessions', {'allow_cloud': 1});
      await fixture.drain();
      expect(fixture.requests, [
        '/v1/audio/transcriptions',
        '/v1/chat/completions',
      ]);
      expect(await fixture.record(entry.id), isNull);
      expect(await entry.file.readAsBytes(), entry.bytes);
      expect(
        (await fixture.usage()).map((record) => record.taskType),
        unorderedEquals(['backfill', 'structuring']),
      );
    },
  );

  test(
    'one failed attempt and one manual retry are counted; uncertain uploads never auto-repeat after restart',
    () async {
      final fixture = await _Fixture.create(_Network(CloudNetworkStatus.wifi));
      addTearDown(fixture.dispose);
      await fixture.configureAsr();
      final entry = await fixture.queue();
      fixture.failAsr = true;
      await fixture.drain();
      expect(await fixture.record(entry.id), RecordingStatus.failed);
      expect(fixture.requests, hasLength(1));
      final failure = (await fixture.usage()).single;
      expect(failure.outcome, CloudUsageOutcome.failed);
      expect(UsageRate.forRecord(failure)?.estimate(failure), isNull);
      fixture.failAsr = false;
      final log = fixture.app.read(qsoLogProvider.notifier);
      final retry = log.processRecording(entry.id);
      expect(identical(retry, log.processRecording(entry.id)), isTrue);
      await retry;
      expect(fixture.requests, hasLength(2));
      expect(await fixture.usage(), hasLength(2));
      expect(await fixture.record(entry.id), isNull);

      final inFlight = await fixture.queue();
      final repository = fixture.app.read(qsoRepositoryProvider);
      final before = (await repository.findQso(inFlight.id))!;
      expect(
        await repository.replaceRecording(
          before,
          before.copyWith(recordingStatus: RecordingStatus.processingCloud),
        ),
        isTrue,
      );
      await fixture.restart();
      await fixture.drain();
      expect(await fixture.record(inFlight.id), RecordingStatus.failed);
      expect(await inFlight.file.readAsBytes(), inFlight.bytes);
      expect(fixture.requests, hasLength(2));
    },
  );

  test(
    'local mode leaves the cloud queue intact and can interrupt it between stages',
    () async {
      final network = _Network(CloudNetworkStatus.wifi);
      final fixture = await _Fixture.create(network);
      addTearDown(network.close);
      addTearDown(fixture.dispose);
      await fixture.configureAsr(structuring: true);
      final local = await fixture.queue(queued: false);
      final cloud = await fixture.queue();
      Future<void> select(TranscriptionMode mode) => fixture.app
          .read(appSettingsProvider.notifier)
          .setTranscriptionMode(mode);
      await select(TranscriptionMode.localAfterQso);
      await fixture.drain();
      expect(await fixture.record(cloud.id), RecordingStatus.queued);

      final localResult = await fixture.app
          .read(qsoLogProvider.notifier)
          .processRecording(local.id, local: true);
      expect(localResult?.locallyTranscribed, isTrue);
      expect(localResult?.id, local.id);
      expect(fixture.localSpeech.paths, [local.file.path]);
      expect(fixture.requests, isEmpty);
      expect(await fixture.usage(), isEmpty);

      fixture.onRequest = (request) async {
        if (request.url.path.endsWith('/transcriptions')) {
          await select(TranscriptionMode.localAfterQso);
        }
      };
      await select(TranscriptionMode.afterQso);
      await fixture.drain();
      expect(fixture.requests, ['/v1/audio/transcriptions']);
      expect(await fixture.record(cloud.id), RecordingStatus.queued);
      expect((await fixture.usage()).single.taskType, 'backfill');
      await fixture.restart();
      await fixture.drain();
      expect(fixture.requests, hasLength(1));

      await select(TranscriptionMode.afterQso);
      await fixture.drain();
      expect(fixture.requests, [
        '/v1/audio/transcriptions',
        '/v1/chat/completions',
      ]);
      expect(
        (await fixture.usage()).map((r) => r.taskType),
        unorderedEquals(['backfill', 'structuring']),
      );
      final rows = await fixture.app.read(qsoRepositoryProvider).listQsos();
      expect(rows.map((r) => r.id), unorderedEquals([local.id, cloud.id]));
      expect(rows.map((r) => r.stationSessionId).toSet(), hasLength(1));
      expect((await fixture.record(cloud.id)), isNull);
      expect(await local.file.readAsBytes(), local.bytes);
      expect(await cloud.file.readAsBytes(), cloud.bytes);
    },
  );

  test('duplicate real-time finish events update one socket attempt', () async {
    final fixture = await _Fixture.create(const CloudNetwork());
    addTearDown(fixture.dispose);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final calls = <String>[];
    server.listen((request) async {
      calls.add(request.uri.path);
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((data) {
        final message = jsonDecode(data as String) as Map;
        switch (message['type']) {
          case 'session.update':
            socket.add('{"type":"session.updated"}');
          case 'session.finish':
            socket.add('{"type":"session.finished"}');
            socket.add('{"type":"session.finished"}');
        }
      });
    });
    final speech = QwenRealtimeSpeechProvider(
      apiKey: 'synthetic-key',
      modelName: 'qwen3-asr-flash-realtime',
      webSocketUrl: 'ws://127.0.0.1:${server.port}/fixture',
      meter: CloudMeter(fixture.app.read(tokenUsageRepositoryProvider)),
    );
    await speech.startSession();
    await speech.sendAudioFrame(
      AudioFrame(
        bytes: List.filled(32000, 0),
        sampleRate: 16000,
        channels: 1,
        timestamp: DateTime.now(),
      ),
    );
    await speech.stop();
    await speech.stop();
    final row = (await fixture.usage()).single;
    expect(calls, ['/fixture']);
    expect(row.taskType, 'realtime');
    expect(row.audioMs, 1000);
    expect(row.outcome, CloudUsageOutcome.completed);
    expect(UsageRate.forRecord(row), isNull);
  });
}

Future<void> _until(Future<bool> Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) fail('Queue did not resume');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

class _Network extends CloudNetwork {
  _Network(this.status);

  CloudNetworkStatus status;
  final _changes = StreamController<void>.broadcast();

  @override
  Future<CloudNetworkStatus> current() async => status;

  @override
  Stream<void> get changes => _changes.stream;

  void switchTo(CloudNetworkStatus next) {
    status = next;
    _changes.add(null);
  }

  Future<void> close() => _changes.close();
}

class _Fixture {
  _Fixture(this.root, this.network);

  final Directory root;
  final CloudNetwork network;
  late AppDatabase db;
  late ProviderContainer app;
  final requests = <String>[];
  final localSpeech = _FixtureSpeech();
  DateTime now = DateTime(2026, 12, 1);
  bool failAsr = false;
  Future<void> Function(http.Request)? onRequest;

  static Future<_Fixture> create(CloudNetwork network) async {
    final root = await Directory.systemTemp.createTemp('usage-controls');
    final fixture = _Fixture(root, network);
    fixture._open();
    return fixture;
  }

  void _open() {
    db = AppDatabase(databasePath: p.join(root.path, 'fixture.db'));
    app = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        cloudNetworkProvider.overrideWithValue(network),
        localSpeechServiceProvider.overrideWithValue(localSpeech),
        recordingClockProvider.overrideWithValue(() => now),
        qsoProcessingServiceProvider.overrideWith(
          (ref) => QsoProcessingService(
            providerRepository: ref.read(providerRepositoryProvider),
            modelAssignmentRepository: ref.read(
              modelAssignmentRepositoryProvider,
            ),
            modelRepository: ref.read(modelRepositoryProvider),
            heuristicStructuringService: ref.read(
              qsoStructuringServiceProvider,
            ),
            tokenUsageRepository: ref.read(tokenUsageRepositoryProvider),
            meter: ref.read(cloudMeterProvider),
            loadSettings: () => ref.read(appSettingsProvider.future),
            httpClient: MockClient((request) async {
              requests.add(request.url.path);
              await onRequest?.call(request);
              if (request.url.path.endsWith('/transcriptions')) {
                return failAsr
                    ? http.Response('{}', 503)
                    : http.Response('{"text":"Synthetic fixture K1FIX"}', 200);
              }
              return http.Response(
                jsonEncode({
                  'choices': [
                    {
                      'message': {'content': '{"callsign":"K1FIX"}'},
                    },
                  ],
                  'usage': {
                    'prompt_tokens': 20,
                    'completion_tokens': 8,
                    'total_tokens': 28,
                  },
                }),
                200,
              );
            }),
          ),
        ),
      ],
    );
  }

  Future<void> configureAsr({bool structuring = false}) async {
    await app
        .read(providerRepositoryProvider)
        .saveProvider(
          id: 'fixture-provider',
          name: 'Fixture',
          type: 'openai',
          apiKey: 'synthetic-key',
        );
    for (final (task, name, capabilities) in [
      (
        ModelAssignmentTask.transcription,
        'whisper-1',
        {ModelCapability.speech},
      ),
      if (structuring)
        (
          ModelAssignmentTask.structuring,
          'gpt-4o-mini',
          {ModelCapability.structuring},
        ),
    ]) {
      await app
          .read(modelRepositoryProvider)
          .saveModel(
            providerId: 'fixture-provider',
            name: name,
            capabilities: capabilities,
          );
      await app
          .read(modelAssignmentRepositoryProvider)
          .saveAssignment(
            ModelAssignment(
              task: task,
              providerId: 'fixture-provider',
              modelId: 'fixture-provider:$name',
            ),
          );
    }
  }

  Future<({String id, File file, List<int> bytes})> queue({
    bool queued = true,
  }) async {
    final stations = app.read(stationRepositoryProvider);
    final active = (await stations.list())
        .where((session) => session.endedAt == null)
        .firstOrNull;
    final station =
        active ??
        await stations.start(const StationParameters(), allowCloud: true);
    final repository = app.read(qsoRepositoryProvider);
    final file = File(
      p.join(root.path, 'segment-${(await repository.listQsos()).length}.wav'),
    );
    final bytes = [
      ...wavHeader(dataLength: 32000, sampleRate: 16000, channels: 1),
      ...List<int>.filled(32000, 0),
    ];
    await file.writeAsBytes(bytes);
    final id = await repository.saveQso(
      QsoDraft(
        callsign: const QsoField(value: ''),
        dateTime: QsoField(value: now),
        band: const QsoField(value: ''),
        frequency: const QsoField(value: ''),
        mode: const QsoField(value: ''),
        sentRst: const QsoField(value: ''),
        receivedRst: const QsoField(value: ''),
        status: LogStatus.needsReview,
        audioPath: file.path,
        stationSessionId: station.id,
        recordedAt: now,
        recordingStatus: RecordingStatus.pending,
      ),
    );
    if (queued) {
      final before = (await repository.findQso(id))!;
      await repository.replaceRecording(
        before,
        before.copyWith(recordingStatus: RecordingStatus.queued),
      );
    }
    return (id: id, file: file, bytes: bytes);
  }

  Future<RecordingStatus?> record(String id) async =>
      (await app.read(qsoRepositoryProvider).findQso(id))!.recordingStatus;

  Future<List<TokenUsageRecord>> usage() =>
      app.read(tokenUsageRepositoryProvider).listRecords();

  Future<void> drain() => app.read(stationQueueProvider.notifier).drain();

  Future<void> restart() async {
    app.dispose();
    await (await db.instance).close();
    _open();
  }

  Future<void> dispose() async {
    app.dispose();
    await (await db.instance).close();
    await root.delete(recursive: true);
  }
}

class _FixtureSpeech extends LocalSpeechService {
  final paths = <String>[];

  @override
  Future<List<TranscriptSegment>> transcribe(String path) async {
    paths.add(path);
    return const [
      TranscriptSegment(
        speaker: TranscriptSpeaker.unknown,
        text: 'Local fixture',
        isFinal: true,
      ),
    ];
  }
}
