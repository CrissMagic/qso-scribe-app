import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/cloud_network.dart';
import 'package:qso_scribe_app/src/services/local_audio_playback_service.dart';
import 'package:qso_scribe_app/src/services/qso_artifact_service.dart';
import 'package:qso_scribe_app/src/services/qso_intake_service.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

const _example = '刚才和 BG4ABC，14.270 MHz，USB，我给五九，收五七';

void main() {
  testWidgets(
    'Chinese offline text → review → edit → save → search and reopen',
    (tester) async {
      final repository = _Repository();
      await _show(tester, repository, locale: 'zh');
      await _tap(tester, find.text('一句话补记'));
      await tester.enterText(find.byType(TextField), '今天去公园，预算五九元。');
      await _tap(tester, find.text('复核补记'));
      expect(find.textContaining('未识别到明确的通联'), findsOneWidget);
      expect(repository.draft, isNull);

      await tester.enterText(find.byType(TextField), _example);
      await _tap(tester, find.text('复核补记'));
      expect(find.widgetWithText(TextFormField, 'BG4ABC'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '14.270'), findsOneWidget);
      expect(find.text('USB'), findsWidgets);
      expect(find.widgetWithText(TextFormField, '59'), findsOneWidget);
      final received = find.widgetWithText(TextFormField, '57');
      await tester.ensureVisible(received);
      await tester.enterText(received, '58');
      await _tap(tester, find.byIcon(Icons.event));
      await _tap(tester, find.text('12'));
      await _tap(tester, find.widgetWithText(TextButton, '确定'));
      await _tap(tester, find.widgetWithText(TextButton, '确定'));
      expect(repository.draft, isNull);
      await _tap(tester, find.text('确认并保存'));

      final saved = repository.draft!;
      expect(saved.status, LogStatus.confirmed);
      expect(saved.dateTime.value!.day, 12);
      expect(saved.dateTime.userEdited, isTrue);
      expect(saved.receivedRst.value, '58');
      expect(saved.receivedRst.userEdited, isTrue);
      expect(saved.rawTranscript, isNull);
      expect(saved.audioPath, isNull);

      await tester.enterText(find.byType(TextField), 'BG4ABC');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('BG4ABC').last);
      expect(find.widgetWithText(TextFormField, '58'), findsOneWidget);
    },
  );

  testWidgets(
    'saved recording uses existing processing and keeps the same log on recap',
    (tester) async {
      final time = DateTime(2026, 12, 14, 19, 10);
      const wav = '/fixture/a.wav';
      final pending = QsoDraft(
        id: 'original-recording',
        callsign: const QsoField(value: 'N0TEMP'),
        dateTime: QsoField(value: time),
        band: const QsoField(value: ''),
        frequency: const QsoField(value: ''),
        mode: const QsoField(value: ''),
        sentRst: const QsoField(value: ''),
        receivedRst: const QsoField(value: '56', userEdited: true),
        status: LogStatus.needsReview,
        recordingStatus: RecordingStatus.pending,
        audioPath: wav,
      );
      final repository = _Repository()..draft = pending;
      var transcriptions = 0;
      final intake = QsoIntakeService(
        createDraftFromText: (_, {dateTime, audioPath}) async =>
            throw StateError('No structuring request expected'),
        createDraftFromAudio: ({required audioPath, qsoStartedAt}) async {
          expect(audioPath, wav);
          expect(qsoStartedAt, time);
          transcriptions++;
          return pending.copyWith(
            rawTranscript: _example,
            clearRecordingStatus: true,
          );
        },
        loadSettings: () async => const AppSettings.defaults(),
        artifactService: QsoArtifactService(),
      );
      await _show(tester, repository, intake: intake);
      await _tap(tester, find.text('N0TEMP'));
      final process = find.widgetWithText(OutlinedButton, 'Process recording');
      await _tap(tester, process);
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Process recording'),
      );
      expect(transcriptions, 1);
      await _tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Use transcript for recap'),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        _example,
      );
      await _tap(tester, find.text('Review recap'));
      expect(find.widgetWithText(TextFormField, '56'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '59'), findsOneWidget);
      await _tap(tester, find.text('Confirm and save'));
      expect(find.byType(QsoReviewScreen), findsNothing);
      final saved = repository.draft!;
      expect(repository.saves, ['original-recording']);
      expect(saved.status, LogStatus.confirmed);
      expect(saved.audioPath, wav);
      expect(saved.dateTime.value, time);
      expect(saved.callsign.value, 'BG4ABC');
      expect(saved.mode.value, 'USB');
      expect(saved.rawTranscript, _example);
      expect(transcriptions, 1);
    },
  );

  testWidgets('radio transcript is retained outside the operator recap', (
    tester,
  ) async {
    const heard = 'This is K1ABC, I worked W2NEW, I sent 59, I received 57.';
    final repository = _Repository()
      ..draft = QsoDraft(
        id: 'radio-recap',
        callsign: const QsoField(value: ''),
        dateTime: QsoField(value: DateTime(2026, 12, 14, 19, 10)),
        band: const QsoField(value: ''),
        frequency: const QsoField(value: '14.270'),
        mode: const QsoField(value: 'USB'),
        sentRst: const QsoField(value: ''),
        receivedRst: const QsoField(value: ''),
        status: LogStatus.needsReview,
        vrn76Audio: true,
        rawTranscript: heard,
        transcriptSegments: const [
          TranscriptSegment(
            speaker: TranscriptSpeaker.channelReceive,
            text: heard,
            isFinal: true,
          ),
        ],
      );
    await _show(tester, repository);
    await _tap(tester, find.textContaining('14.270').first);
    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Use transcript for recap'),
    );
    final input = find.byType(TextField);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(find.text(heard), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Review recap'),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(input, _example);
    await _tap(tester, find.text('Review recap'));
    expect(find.widgetWithText(TextFormField, 'BG4ABC'), findsOneWidget);
    await _tap(tester, find.text('Confirm and save'));
    expect(repository.draft!.callsign.value, 'BG4ABC');
    expect(repository.draft!.rawTranscript, heard);
  });

  testWidgets('a queued segment cannot start recap from a checkpoint', (
    tester,
  ) async {
    final repository = _Repository()
      ..draft = const QsoDraft(
        id: 'queued-segment',
        callsign: QsoField(value: 'BG4ABC'),
        dateTime: QsoField(value: null),
        band: QsoField(value: ''),
        frequency: QsoField(value: '14.270'),
        mode: QsoField(value: 'USB'),
        sentRst: QsoField(value: ''),
        receivedRst: QsoField(value: ''),
        status: LogStatus.needsReview,
        recordingStatus: RecordingStatus.queued,
        stationSessionId: 'station-session',
        audioPath: '/fixture/queued.wav',
        rawTranscript: _example,
      );
    await _show(tester, repository);
    await _tap(tester, find.text('BG4ABC'));
    expect(find.byType(QsoReviewScreen), findsOneWidget);
    expect(find.text('Use transcript for recap'), findsNothing);
    expect(repository.saves, isEmpty);
  });
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.pump();
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.4);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _show(
  WidgetTester tester,
  _Repository repository, {
  String locale = 'en',
  QsoIntakeService? intake,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        qsoRepositoryProvider.overrideWithValue(repository),
        recordingRecoveryProvider.overrideWith((ref) async => 0),
        cloudNetworkProvider.overrideWithValue(const _ReachableNetwork()),
        settingsRepositoryProvider.overrideWithValue(_CloudSettings()),
        appSettingsProvider.overrideWith(_Settings.new),
        audioPlaybackServiceProvider.overrideWithValue(_Playback()),
        stationEquipmentProvider.overrideWith(_Equipment.new),
        qrzUploadProvider.overrideWith((ref, id) async => null),
        qsoIntakeServiceProvider.overrideWith(
          (_) =>
              intake ??
              (throw StateError(
                'Text recap must work without intake services',
              )),
        ),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LogsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Repository extends QsoRepository {
  _Repository() : super(AppDatabase());

  QsoDraft? draft;
  final saves = <String>[];

  @override
  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async =>
      [?draft];

  @override
  Future<String> saveQso(QsoDraft qso) async {
    final id = qso.id ?? 'text-recap';
    saves.add(id);
    draft = qso.copyWith(id: id);
    return id;
  }

  @override
  Future<QsoDraft?> findQso(String id) async => draft?.id == id ? draft : null;

  @override
  Future<bool> replaceRecording(QsoDraft before, QsoDraft after) async {
    if (draft?.id != before.id) return false;
    draft = after;
    return true;
  }
}

class _ReachableNetwork extends CloudNetwork {
  const _ReachableNetwork();

  @override
  Future<CloudNetworkStatus> current() async => CloudNetworkStatus.wifi;
}

class _CloudSettings extends SettingsRepository {
  _CloudSettings() : super(AppDatabase());

  @override
  Future<({bool wifiOnly, bool paused})> loadCloudBackfillPolicy() async =>
      (wifiOnly: false, paused: false);
}

class _Settings extends AppSettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings.defaults();
}

class _Playback extends LocalAudioPlaybackService {
  @override
  Future<void> stop() async {}
}

class _Equipment extends StationEquipmentNotifier {
  @override
  Future<List<StationEquipment>> build() async => const [];
}
