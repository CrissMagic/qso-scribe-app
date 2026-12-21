import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/model_assignment_repository.dart';
import 'package:qso_scribe_app/src/data/model_repository.dart';
import 'package:qso_scribe_app/src/data/provider_repository.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/provider_catalog.dart';
import 'package:qso_scribe_app/src/services/local_speech_service.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'task save rolls back on SQLite failure and binds existing keys to their endpoint',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final database = AppDatabase(databasePath: inMemoryDatabasePath);
      final db = await database.instance;
      addTearDown(db.close);
      expect(
        (await SettingsRepository(database).loadSettings()).transcriptionMode,
        TranscriptionMode.recordOnly,
      );
      final providers = ProviderRepository(database);
      final assignments = ModelAssignmentRepository(database);
      const assignment = ModelAssignment(
        task: ModelAssignmentTask.transcription,
        providerId: 'fixture',
        modelId: 'fixture:whisper-1',
      );
      Future<void> save({
        required String url,
        String? key,
        bool reuse = false,
      }) => providers.saveConfiguration(
        id: 'fixture',
        name: 'Fixture',
        provider: AiProvider.openai,
        baseUrl: url,
        apiKey: key,
        reuseKey: reuse,
        models: [
          (name: 'whisper-1', capabilities: {ModelCapability.speech}),
        ],
        assignment: assignment,
      );

      await db.execute("""
      CREATE TRIGGER fail_assignment BEFORE INSERT ON model_assignments
      BEGIN SELECT RAISE(ABORT, 'fixture failure'); END
    """);
      await expectLater(
        save(url: 'https://speech.example.invalid/v1', key: 'mock-key'),
        throwsA(isA<DatabaseException>()),
      );
      expect(await providers.listProviders(), isEmpty);
      expect(await ModelRepository(database).listModels(), isEmpty);
      await db.execute('DROP TRIGGER fail_assignment');
      await save(url: 'https://speech.example.invalid/v1', key: 'mock-key');
      await save(url: 'https://speech.example.invalid/v1', reuse: true);
      await expectLater(
        save(url: 'https://other.example.invalid/v1', reuse: true),
        throwsStateError,
      );
      expect(
        (await providers.findConnection('fixture'))?.baseUrl,
        'https://speech.example.invalid/v1',
      );
      expect((await providers.findConnection('fixture'))?.apiKey, 'mock-key');
      expect(
        (await assignments.listAssignments()).single.modelId,
        'fixture:whisper-1',
      );
    },
  );

  testWidgets(
    'missing cloud setup returns to the same recording tab and recovers from save failure',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _SetupFixture();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_SetupSettings.new),
            qsoCaptureProvider.overrideWith(_SetupCapture.new),
            providerRepositoryProvider.overrideWithValue(repository),
            providerProfilesProvider.overrideWith(
              (_) => repository.listProviders(),
            ),
            modelOptionsProvider.overrideWith((_) async => repository.models),
            modelAssignmentsProvider.overrideWith(
              () => _SetupAssignments(repository),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildAppTheme(Brightness.light),
            home: const RecordScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Audio stays on this device.'), findsOneWidget);

      await tester.tap(find.text('Cloud later'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set up transcription'));
      await tester.pumpAndSettle();
      final providerMenu = find.byType(DropdownButtonFormField<String>);
      final password = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.obscureText,
      );
      await tester.tap(providerMenu);
      await tester.pumpAndSettle();
      expect(find.textContaining('DeepSeek'), findsNothing);
      await tester.tap(find.text('Add OpenAI').last);
      await tester.pumpAndSettle();
      await tester.enterText(password, 'synthetic-openai');

      await tester.tap(providerMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Add Qwen').last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(password).controller!.text, isEmpty);

      await tester.tap(providerMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add OpenAI').last);
      await tester.pumpAndSettle();
      await tester.enterText(password, 'synthetic-openai');
      await tester.tap(find.text('Advanced settings'));
      await tester.pumpAndSettle();
      final url = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.keyboardType == TextInputType.url,
      );
      await tester.enterText(url, 'https://speech.example.invalid/v1');
      expect(tester.widget<TextField>(password).controller!.text, isEmpty);
      await tester.enterText(password, 'synthetic-custom');
      await tester.ensureVisible(find.text('Confirm and save'));
      await tester.tap(find.text('Confirm and save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save setup. Check your inputs and try again.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(password).controller!.text,
        'synthetic-custom',
      );
      await tester.ensureVisible(find.text('Confirm and save'));
      await tester.tap(find.text('Confirm and save'));
      await tester.pumpAndSettle();
      expect(find.text('OpenAI · Configured · Unverified'), findsOneWidget);
      expect(find.text('Start cloud recording'), findsOneWidget);
      expect(repository.assignment?.task, ModelAssignmentTask.transcription);
      expect(repository.assignment?.modelId, endsWith(':whisper-1'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'configured live captions still require Bluetooth upload consent',
    (tester) async {
      final repository = _SetupFixture()
        ..assignment = const ModelAssignment(
          task: ModelAssignmentTask.transcriptionStreaming,
          providerId: 'caption-fixture',
          modelId: 'caption-fixture:realtime',
        )
        ..profile = const ProviderProfile(
          id: 'caption-fixture',
          name: 'Caption fixture',
          type: 'qwen',
          hasApiKey: true,
        )
        ..models = const [
          AiModelOption(
            id: 'caption-fixture:realtime',
            providerId: 'caption-fixture',
            providerName: 'Caption fixture',
            name: 'realtime',
            capabilities: {ModelCapability.streaming},
          ),
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transcriptionModeProvider.overrideWithValue(
              TranscriptionMode.streaming,
            ),
            qsoCaptureProvider.overrideWith(_SetupCapture.new),
            streamingConfiguredProvider.overrideWith((_) async => true),
            providerProfilesProvider.overrideWith(
              (_) => repository.listProviders(),
            ),
            modelOptionsProvider.overrideWith((_) async => repository.models),
            modelAssignmentsProvider.overrideWith(
              () => _SetupAssignments(repository),
            ),
            vrn76StatusProvider.overrideWith(
              (_) => Stream.value((
                selected: true,
                listening: false,
                allowRealtime: false,
                phase: Vrn76Phase.waiting,
                audioCode: null,
                controlCode: null,
                controlStage: Vrn76ControlStage.idle,
                frames: 0,
                rejected: 0,
                audioMs: 0,
                level: 0,
                interrupted: false,
                tuning: null,
                battery: null,
                signal: null,
              )),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildAppTheme(Brightness.light),
            home: const RecordScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Caption fixture · Configured · Unverified'),
        findsOneWidget,
      );
      expect(find.text('Upload needs your permission'), findsOneWidget);
      expect(find.text('Bluetooth connected'), findsOneWidget);
      expect(find.text('Authorize live captions'), findsOneWidget);
      expect(find.text('Start live captions'), findsNothing);
    },
  );

  for (final (width, locale, brightness, scale) in [
    (390.0, 'en', Brightness.light, 1.0),
    (390.0, 'zh', Brightness.dark, 1.3),
    (320.0, 'en', Brightness.light, 1.3),
    (320.0, 'zh', Brightness.dark, 1.3),
  ]) {
    testWidgets('recording tasks fit at $width dp in $locale at $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, width == 390 ? 844 : 720);
      tester.view.padding = const FakeViewPadding(bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _SetupFixture()
        ..assignment = const ModelAssignment(
          task: ModelAssignmentTask.transcription,
          providerId: 'speech-fixture',
          modelId: 'speech-fixture:whisper-1',
        )
        ..profile = const ProviderProfile(
          id: 'speech-fixture',
          name: 'Field speech',
          type: 'openai',
          hasApiKey: true,
        )
        ..models = const [
          AiModelOption(
            id: 'speech-fixture:whisper-1',
            providerId: 'speech-fixture',
            providerName: 'Field speech',
            name: 'whisper-1',
            capabilities: {ModelCapability.speech},
          ),
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_SetupSettings.new),
            localSpeechServiceProvider.overrideWithValue(_InstalledSpeech()),
            streamingConfiguredProvider.overrideWith((_) async => false),
            providerProfilesProvider.overrideWith(
              (_) => repository.listProviders(),
            ),
            modelOptionsProvider.overrideWith((_) async => repository.models),
            modelAssignmentsProvider.overrideWith(
              () => _SetupAssignments(repository),
            ),
          ],
          child: MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildAppTheme(brightness),
            home: const FirstRunSetupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final element = tester.element(find.byType(FirstRunSetupScreen));
      final l = AppLocalizations.of(element);
      expect(
        find.widgetWithText(FilledButton, l.setupGoToRecord),
        findsOneWidget,
      );
      await tester.tap(find.text(l.recordingSetup));
      await tester.pumpAndSettle();
      for (final task in [
        l.recordOnly,
        l.deviceTranscription,
        l.cloudTranscription,
        l.liveCaptions,
      ]) {
        final label = find.text(task);
        if (width == 320 && locale == 'en') {
          await tester.ensureVisible(label);
          await tester.pumpAndSettle();
        }
        expect(
          label.hitTestable(),
          findsOneWidget,
          reason: '$task at ${tester.getRect(label)}',
        );
      }
      await tester.ensureVisible(find.text(l.recordOnly));
      await tester.pumpAndSettle();
      expect(find.text(l.setupCurrentShort), findsOneWidget);
      expect(find.text(l.setupDeviceInstalledIdle), findsOneWidget);
      final cloudRow = find
          .ancestor(
            of: find.text(l.cloudTranscription),
            matching: find.byType(InkWell),
          )
          .first;
      final use = find.descendant(
        of: cloudRow,
        matching: find.text(l.setupUseShort),
      );
      await tester.ensureVisible(use);
      await tester.pumpAndSettle();
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: cloudRow, matching: find.text(l.setupCurrentShort)),
        findsOneWidget,
      );
      expect(find.text(l.setupUnchecked), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _InstalledSpeech extends LocalSpeechService {
  @override
  bool get isAndroid => true;

  @override
  Future<Map<String, Object?>> modelStatus() async => {
    'installed': true,
    'supported': true,
  };
}

class _SetupSettings extends AppSettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings.defaults().copyWith(
    transcriptionMode: TranscriptionMode.recordOnly,
  );

  @override
  Future<void> updateSettings(AppSettings settings) async {
    state = AsyncData(settings);
  }
}

class _SetupCapture extends QsoCaptureNotifier {
  @override
  Future<QsoCaptureState> build() async => QsoCaptureState(
    currentDraft: QsoDraft(
      callsign: const QsoField(value: ''),
      dateTime: const QsoField<DateTime?>(value: null),
      band: const QsoField(value: ''),
      frequency: const QsoField(value: ''),
      mode: const QsoField(value: ''),
      sentRst: const QsoField(value: ''),
      receivedRst: const QsoField(value: ''),
      status: LogStatus.draft,
    ),
  );
}

class _SetupAssignments extends ModelAssignmentsNotifier {
  _SetupAssignments(this.fixture);
  final _SetupFixture fixture;

  @override
  Future<List<ModelAssignment>> build() async => [?fixture.assignment];
}

class _SetupFixture extends ProviderRepository {
  _SetupFixture() : super(AppDatabase());
  int attempts = 0;
  ModelAssignment? assignment;
  ProviderProfile? profile;
  List<AiModelOption> models = [];

  @override
  Future<List<ProviderProfile>> listProviders() async => [?profile];

  @override
  Future<void> saveConfiguration({
    required String id,
    required String name,
    required AiProvider provider,
    required String baseUrl,
    required String? apiKey,
    required bool reuseKey,
    required Iterable<({String name, Set<ModelCapability> capabilities})>
    models,
    ModelAssignment? assignment,
  }) async {
    if (++attempts == 1) throw StateError('fixture save failure');
    this.assignment = assignment;
    profile = ProviderProfile(
      id: id,
      name: name,
      type: provider.name,
      hasApiKey: apiKey != null,
      baseUrl: baseUrl,
    );
    this.models = [
      for (final model in models)
        AiModelOption(
          id: '$id:${model.name}',
          providerId: id,
          providerName: name,
          name: model.name,
          capabilities: model.capabilities,
        ),
    ];
  }
}
