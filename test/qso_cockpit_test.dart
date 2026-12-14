import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

void main() {
  testWidgets(
    'night default, daylight memory, system back and resizing preserve capture',
    (tester) async {
      final calls = <bool>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const display = MethodChannel('qso_scribe/display');
      messenger.setMockMethodCallHandler(display, (call) async {
        if (call.method == 'cockpit') calls.add(call.arguments as bool);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(display, null));
      _viewport(tester, const Size(844, 390));
      final started = DateTime.utc(2026);
      final recorder = RecordingSessionNotifier();
      final live = _TestCapture(_draft(started));
      var stopped = 0;
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
          recordingSessionProvider.overrideWith(() => recorder),
          qsoCaptureProvider.overrideWith(() => live),
        ],
      );
      addTearDown(scope.dispose);
      scope.read(recordingSessionProvider);
      recorder.setSession(
        RecordingSessionState(
          isRecording: true,
          elapsed: const Duration(seconds: 42),
          mode: TranscriptionMode.streaming,
          startedAt: started,
        ),
      );
      await tester.pumpWidget(
        _fixture(
          scope,
          QsoCockpit(
            onStop: () async => stopped++,
            mode: TranscriptionMode.streaming,
          ),
        ),
      );
      final launch = find.text('Open');
      await tester.tap(launch);
      await tester.pumpAndSettle();
      final title = find.text('Full-screen QSO');
      expect(Theme.of(tester.element(title)).brightness, Brightness.dark);
      expect(
        tester.getTopLeft(find.byTooltip('Exit full screen')).dx,
        greaterThanOrEqualTo(72),
      );
      expect(
        tester.getBottomRight(find.byTooltip('Switch to daylight')).dx,
        lessThanOrEqualTo(844 - 72),
      );
      expect(find.text('00:42'), findsWidgets);
      expect(find.text('JA1ABC'), findsOneWidget);
      expect(find.textContaining('Recognizing…'), findsOneWidget);
      expect(find.textContaining('00:01'), findsOneWidget);

      live.finalizeSentence();
      await tester.pump();
      expect(find.textContaining('Recognizing…'), findsNothing);
      expect(find.textContaining('00:01'), findsOneWidget);
      expect(find.text('JA1ABC final report'), findsOneWidget);
      live.history(18);
      await tester.pumpAndSettle();
      final transcriptScroll = find.ancestor(
        of: find.text('Stable sentence 18'),
        matching: find.byType(Scrollable),
      );
      await tester.drag(transcriptScroll, const Offset(0, 138));
      await tester.pumpAndSettle();
      expect(find.text('Go to latest'), findsOneWidget);
      live.connection(LiveRecognitionStatus.unavailable);
      await tester.pumpAndSettle();
      expect(find.text('Following'), findsNothing);
      expect(find.text('Go to latest'), findsNothing);
      expect(
        find.text(
          'Live transcription is unavailable. Check the model and network.',
        ),
        findsOneWidget,
      );
      live.connection(LiveRecognitionStatus.live);
      await tester.pumpAndSettle();
      expect(find.text('Go to latest'), findsOneWidget);
      live.history(19);
      await tester.pumpAndSettle();
      expect(find.text('Go to latest'), findsOneWidget);
      await tester.tap(find.text('Go to latest'));
      await tester.pumpAndSettle();
      expect(find.text('Following'), findsOneWidget);
      expect(find.text('Stable sentence 19').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Switch to daylight'));
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(title)).brightness, Brightness.light);
      tester.view.physicalSize = const Size(844, 360);
      await tester.pumpAndSettle();
      expect(find.text('Microphone input level'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(launch, findsOneWidget);
      expect(calls, [true, false]);
      expect(stopped, 0);
      expect(scope.read(recordingSessionProvider).startedAt, started);
      await tester.tap(launch);
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(title)).brightness, Brightness.light);
      expect(find.text('00:42'), findsWidgets);
      await tester.tap(find.text('End recording'));
      await tester.pumpAndSettle();
      expect(stopped, 1);
      await tester.tap(find.byTooltip('Exit full screen'));
      await tester.pumpAndSettle();
      expect(calls, [true, false, true, false]);
      expect(stopped, 1);
    },
  );

  testWidgets(
    'waiting, starting, local, after recording and finishing never offer live follow',
    (tester) async {
      _viewport(tester, const Size(844, 390));
      final startedAt = DateTime.utc(2026);
      final recorder = RecordingSessionNotifier();
      final live = _TestCapture(_draft(startedAt));
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
          recordingSessionProvider.overrideWith(() => recorder),
          qsoCaptureProvider.overrideWith(() => live),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(_fixture(scope, const QsoCockpit()));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      void expectNoFollow() {
        expect(find.text('Following'), findsNothing);
        expect(find.text('Go to latest'), findsNothing);
      }

      expect(find.text('Waiting to record'), findsWidgets);
      expectNoFollow();
      recorder.prepareStart(TranscriptionMode.afterQso);
      await tester.pump();
      expect(find.text('Starting recording…'), findsWidgets);
      expect(find.text('Recording ended. Processing…'), findsNothing);
      expectNoFollow();

      final recording = RecordingSessionState(
        isRecording: true,
        elapsed: const Duration(seconds: 1),
        mode: TranscriptionMode.afterQso,
        startedAt: startedAt,
      );
      recorder.setSession(recording);
      await tester.pump();
      expect(find.text('Transcribe after recording'), findsOneWidget);
      expectNoFollow();
      live.connection(LiveRecognitionStatus.local);
      await tester.pump();
      expect(find.text('Local recording only'), findsOneWidget);
      expectNoFollow();

      live.connection(LiveRecognitionStatus.connecting);
      final streaming = recording.copyWith(mode: TranscriptionMode.streaming);
      recorder.setSession(streaming);
      await tester.pump();
      expect(find.text('Connecting for live transcription…'), findsOneWidget);
      expectNoFollow();

      recorder.setSession(streaming.copyWith(isProcessing: true));
      await tester.pump();
      expect(find.text('Recording ended. Processing…'), findsWidgets);
      expect(find.text('Connecting for live transcription…'), findsNothing);
      expectNoFollow();
      await tester.tap(find.byTooltip('Exit full screen'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'short station cockpit keeps both clocks, full counts and separate end confirmation',
    (tester) async {
      _viewport(tester, const Size(844, 360));
      final started = DateTime.utc(2026);
      final segmentStart = started.add(const Duration(seconds: 42));
      var now = started;
      final station = StationSession(
        id: 'session',
        startedAt: started,
        parameters: const StationParameters(
          name:
              'A very long portable operating preset with a detailed location',
          frequency: '14.250',
          mode: 'USB',
        ),
        allowCloud: false,
      );
      final records = List.generate(
        10,
        (index) => _draft(started).copyWith(
          id: 'row-$index',
          callsign: QsoField(value: 'K1ABC$index'),
          recordingStatus: index == 0
              ? RecordingStatus.failed
              : RecordingStatus.pending,
        ),
      );
      final recorder = RecordingSessionNotifier();
      final controller = _ControlledStation();
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
          recordingClockProvider.overrideWithValue(() => now),
          recordingSessionProvider.overrideWith(() => recorder),
          stationSessionsProvider.overrideWith((ref) async => [station]),
          stationRecordsProvider.overrideWith((ref, id) async => records),
          stationCaptureProvider.overrideWith(() => controller),
        ],
      );
      addTearDown(scope.dispose);
      scope.read(recordingSessionProvider);
      recorder.setSession(
        RecordingSessionState(
          isRecording: true,
          elapsed: Duration.zero,
          mode: TranscriptionMode.afterQso,
          startedAt: started,
        ),
      );
      await tester.pumpWidget(
        _fixture(scope, const QsoCockpit(stationMode: true), scale: 1.3),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      now = segmentStart;
      recorder.continueAt(segmentStart);
      final stationLive = scope.read(stationLiveProvider.notifier);
      stationLive.publish((
        segmentNumber: 11,
        capture: QsoCaptureState(
          currentDraft: _draft(segmentStart).copyWith(id: 'active'),
        ),
      ));
      await tester.pump();
      expect(find.text('00:00'), findsOneWidget);
      now = started.add(const Duration(seconds: 50));
      await tester.pump(const Duration(seconds: 8));
      expect(
        find.text('00:08'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((item) => item.data)
            .join(' | '),
      );
      expect(find.text('Session time 00:50'), findsOneWidget);
      expect(find.text('Completed segments 10'), findsOneWidget);
      expect(find.text('Segment 11'), findsOneWidget);
      expect(find.text('Failed 1', findRichText: true), findsOneWidget);
      expect(find.text('K1ABC9'), findsOneWidget);
      expect(find.text('K1ABC0'), findsNothing);
      final meter = find.text('Microphone input level');
      expect(
        tester.getBottomRight(meter).dy,
        lessThan(tester.getTopLeft(find.text('Next station')).dy),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('End session'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(controller.ended, 0);
      await tester.tap(find.byTooltip('Exit full screen'));
      await tester.pumpAndSettle();
      expect(controller.ended, 0);
      expect(scope.read(recordingSessionProvider).startedAt, segmentStart);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Session time 00:50'), findsOneWidget);
      expect(find.text('Segment 11'), findsOneWidget);
      recorder.setSession(
        scope.read(recordingSessionProvider).copyWith(isRecording: false),
      );
      stationLive.publish(null);
      await tester.pump();
      expect(find.text('Segment 11'), findsNothing);
      expect(find.text('Next segment 11'), findsOneWidget);
      expect(find.text('Resume recording'), findsOneWidget);
      expect(find.text('Following'), findsNothing);
      await tester.tap(find.text('End session'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'End session'));
      await tester.pumpAndSettle();
      expect(controller.ended, 1);
      await tester.tap(find.byTooltip('Exit full screen'));
      await tester.pumpAndSettle();
      recorder.prepareStart(TranscriptionMode.afterQso);
    },
  );
}

void _viewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _fixture(
  ProviderContainer scope,
  QsoCockpit cockpit, {
  double scale = 1,
}) => UncontrolledProviderScope(
  container: scope,
  child: MaterialApp(
    theme: buildAppTheme(Brightness.light),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => cockpit)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ),
);

QsoDraft _draft(DateTime time) => QsoDraft(
  callsign: const QsoField(value: 'JA1ABC'),
  dateTime: QsoField(value: time),
  band: const QsoField(value: '20m'),
  frequency: const QsoField(value: '14.250'),
  mode: const QsoField(value: 'USB'),
  sentRst: const QsoField(value: '59'),
  receivedRst: const QsoField(value: '57'),
  status: LogStatus.needsReview,
);

class _DisplaySettings extends SettingsRepository {
  _DisplaySettings() : super(AppDatabase());
  bool daylight = false;

  @override
  Future<bool> loadCockpitDaylight() async => daylight;

  @override
  Future<void> saveCockpitDaylight(bool enabled) async => daylight = enabled;
}

class _ControlledStation extends StationCapture {
  int ended = 0;

  @override
  Future<void> end(StationSession station) async => ended++;
}

class _TestCapture extends QsoCaptureNotifier {
  _TestCapture(this.draft);
  final QsoDraft draft;

  @override
  Future<QsoCaptureState> build() async => _state(false);

  void finalizeSentence() => state = AsyncData(_state(true));

  void connection(LiveRecognitionStatus status) =>
      state = AsyncData(state.requireValue.copyWith(recognitionStatus: status));

  void history(int count) => state = AsyncData(
    QsoCaptureState(
      currentDraft: draft,
      recognitionStatus: LiveRecognitionStatus.live,
      transcriptSegments: [
        for (var index = 1; index <= count; index++)
          TranscriptSegment(
            speaker: TranscriptSpeaker.other,
            text: 'Stable sentence $index',
            isFinal: true,
          ),
      ],
    ),
  );

  QsoCaptureState _state(bool stable) => QsoCaptureState(
    currentDraft: draft,
    recognitionStatus: LiveRecognitionStatus.live,
    transcriptSegments: [
      TranscriptSegment(
        speaker: TranscriptSpeaker.other,
        text: stable ? 'JA1ABC final report' : 'JA1ABC partial',
        isFinal: stable,
        speechStartOffset: const Duration(seconds: 1),
      ),
    ],
  );
}
