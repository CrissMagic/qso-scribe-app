import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_activation.dart';
import 'package:qso_scribe_app/src/domain/qso_satellite.dart';
import 'package:qso_scribe_app/src/services/local_audio_playback_service.dart';
import 'package:qso_scribe_app/src/services/review_audio_clip.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

void main() {
  for (final locale in [const Locale('zh'), const Locale('en')]) {
    testWidgets('callsign review, playback and draft selection in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 780);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final playback = _ReviewPlayback();
      final repository = _CapturingQsoRepository();
      final draft = _unfinishedDraft('review-1', LogStatus.needsReview)
          .copyWith(
            callsign: const QsoField(value: '', confidence: 0.5),
            audioPath: 'fixture.wav',
            transcriptSegments: const [
              TranscriptSegment(
                speaker: TranscriptSpeaker.other,
                text: 'This is K2BCE',
                isFinal: true,
                startOffset: Duration.zero,
                endOffset: Duration(seconds: 1),
              ),
              TranscriptSegment(
                speaker: TranscriptSpeaker.other,
                text: 'This is K2BCD',
                isFinal: true,
                startOffset: Duration(seconds: 2),
                endOffset: Duration(seconds: 3),
              ),
              TranscriptSegment(
                speaker: TranscriptSpeaker.other,
                text: 'This is Kilo Two Bravo Charlie Delta',
                isFinal: true,
                startOffset: Duration(seconds: 4),
                endOffset: Duration(seconds: 5),
              ),
            ],
          );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
            stationEquipmentProvider.overrideWith(
              _EmptyStationEquipmentNotifier.new,
            ),
            qsoRepositoryProvider.overrideWithValue(repository),
            audioPlaybackServiceProvider.overrideWithValue(playback),
          ],
          child: MaterialApp(
            locale: locale,
            theme: buildAppTheme(
              Brightness.dark,
            ).copyWith(splashFactory: InkRipple.splashFactory),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: QsoReviewScreen(draft: draft),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(QsoReviewScreen)),
      );
      final evidence = find.text(l10n.callsignReviewTitle);
      await tester.scrollUntilVisible(
        evidence,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(evidence);
      await tester.pumpAndSettle();

      expect(find.text(l10n.callsignReviewCurrent(2)), findsOneWidget);
      expect(repository.historyRequests, ['K2BCD', 'K2BCE']);
      final lastContact = find.textContaining(
        l10n.callsignReviewLocalHistory('2025').split('2025').first,
      );
      await tester.scrollUntilVisible(lastContact, 120);
      final historyCard = find.ancestor(
        of: lastContact,
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: historyCard, matching: find.text('K2BCE')),
        findsOneWidget,
      );
      expect(repository.saved, isNull);

      final time = find.text('4.0–5.0s');
      await tester.scrollUntilVisible(time, -120);
      final card = find.ancestor(of: time, matching: find.byType(Card));
      Finder inCard(String label) =>
          find.descendant(of: card, matching: find.text(label)).last;
      final play = inCard(l10n.reviewPlayOriginal);
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(playback.window, (
        'fixture.wav',
        const Duration(seconds: 4),
        const Duration(seconds: 5),
      ));
      expect(playback.reduced, isFalse);
      expect(inCard(l10n.reviewStopOriginal), findsOneWidget);

      final reduce = inCard(l10n.reviewPlayReduced);
      await tester.ensureVisible(reduce);
      await tester.tap(reduce);
      await tester.pumpAndSettle();
      expect(playback.reduced, isTrue);
      expect(playback.window, (
        'fixture.wav',
        const Duration(seconds: 4),
        const Duration(seconds: 5),
      ));
      expect(inCard(l10n.reviewStopReduced), findsOneWidget);

      final use = find.text(l10n.callsignReviewUse('K2BCD'));
      await tester.ensureVisible(use);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(playback.stopped, 1);
      expect(repository.saved, isNull);
      expect(find.widgetWithText(TextFormField, 'K2BCD'), findsOneWidget);
      expect(evidence, findsNothing);
      await tester.tap(find.text(l10n.keepPendingReview));
      await tester.pumpAndSettle();
      expect(repository.saved?.status, LogStatus.needsReview);
      expect(repository.saved?.callsign.value, 'K2BCD');
      expect(repository.saved?.callsign.userEdited, isTrue);
      expect(
        repository.saved?.callsign.sourceText,
        contains('Kilo Two Bravo Charlie Delta'),
      );
      expect(repository.saved?.frequency.value, draft.frequency.value);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'satellite review edits RX separately and retries a failed save',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _CapturingQsoRepository()..failNextSave = true;
      final time = DateTime.utc(2026, 12, 18, 12);
      final station = StationSession(
        id: 'satellite-session',
        startedAt: time,
        allowCloud: false,
        parameters: const StationParameters(
          satellite: SatelliteContact(
            name: 'TEST-SAT',
            uplink: SatelliteLink(frequency: '435.25', mode: 'LSB'),
            downlink: SatelliteLink(frequency: '145.95', mode: 'USB'),
          ),
        ),
      );
      final draft = station
          .newContact(time, manual: true)
          .copyWith(
            callsign: const QsoField(value: 'N1TEST', reviewed: true),
            sentRst: const QsoField(value: '59', reviewed: true),
            receivedRst: const QsoField(value: '57', reviewed: true),
          );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
            stationEquipmentProvider.overrideWith(
              _EmptyStationEquipmentNotifier.new,
            ),
            qsoRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(Brightness.dark),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: QsoReviewScreen(draft: draft),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final satelliteButton = find.widgetWithText(
        OutlinedButton,
        'Satellite QSO',
      );
      await tester.drag(find.byType(ListView), const Offset(0, -275));
      await tester.pumpAndSettle();
      await tester.tap(satelliteButton);
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(AlertDialog)),
      );
      final downlink = find.widgetWithText(TextFormField, l10n.frequency).last;
      await tester.ensureVisible(downlink);
      await tester.enterText(downlink, '-1');
      await tester.pumpAndSettle();
      final dialogSave = find.widgetWithText(FilledButton, l10n.save);
      await tester.ensureVisible(dialogSave);
      await tester.tap(dialogSave);
      await tester.pumpAndSettle();
      expect(find.text(l10n.adifInvalidFrequency), findsOneWidget);
      await tester.ensureVisible(downlink);
      await tester.enterText(downlink, '');
      await tester.pumpAndSettle();
      await tester.ensureVisible(dialogSave);
      await tester.tap(dialogSave);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      final confirm = find.widgetWithText(FilledButton, 'Confirm and save');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repository.saved, isNull);
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repository.saved?.frequency.value, '435.25');
      expect(repository.saved?.satellite?.downlink.frequency, isEmpty);
      expect(repository.saved?.satellite?.downlink.mode, 'USB');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('field references validate and cancel independently at 320 dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _CapturingQsoRepository();
    final station = StationSession(
      id: 'synthetic-station',
      startedAt: DateTime.utc(2026, 12, 14),
      allowCloud: false,
      parameters: const StationParameters(
        activation: StationActivation(
          FieldProgram.pota,
          reference: 'US-0005',
          number: 'A-01',
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.dark),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => QsoReviewScreen(
                      draft: station.newContact(
                        station.startedAt,
                        manual: true,
                      ),
                    ),
                  ),
                ),
                child: const Text('Fixture'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Fixture'));
    await tester.pumpAndSettle();
    final contact = find.widgetWithText(
      TextFormField,
      'Contact’s POTA reference',
    );
    await tester.ensureVisible(contact);
    await tester.enterText(contact, 'wrong');
    await tester.pumpAndSettle();
    expect(find.text('Enter a POTA reference like US-0005.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Keep pending review'),
          )
          .onPressed,
      isNull,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1300));
    await tester.pumpAndSettle();
    expect(contact, findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('wrong'), findsOneWidget);
    await tester.enterText(contact, ' ca-0008 ');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit activity details'));
    await tester.pumpAndSettle();
    final own = find.widgetWithText(TextFormField, 'My POTA reference');
    await tester.enterText(own, 'US-1234');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep pending review'));
    await tester.pumpAndSettle();
    expect(repository.saved!.mapDetails.pota, 'US-0005');
    expect(repository.saved!.mapDetails.contactPota, 'CA-0008');
    expect(repository.saved!.mapDetails.activationNumber, 'A-01');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'first run permits manual QSO and retains validation in a narrow dark form',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _CapturingQsoRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
            stationEquipmentProvider.overrideWith(
              _EmptyStationEquipmentNotifier.new,
            ),
            qsoRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(Brightness.dark),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const FirstRunSetupScreen(),
          ),
        ),
      );
      final before = DateTime.now();
      await tester.tap(find.text('Enter QSO manually'));
      await tester.pumpAndSettle();
      expect(find.byType(QsoReviewScreen), findsOneWidget);
      final callsign = find.widgetWithText(TextFormField, 'Callsign *');
      await tester.enterText(callsign, 'invalid!');
      await tester.pumpAndSettle();
      expect(
        find.text('Use letters and digits, with / for portable callsigns.'),
        findsOneWidget,
      );
      expect(find.text('Confirm and save'), findsNothing);
      await tester.enterText(callsign, 'K1ABC/P');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Save your edits before leaving?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('K1ABC/P'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Keep pending review'));
      await tester.pumpAndSettle();
      final saved = repository.saved!;
      expect(saved.callsign.value, 'K1ABC/P');
      expect(saved.manualEntry, isTrue);
      expect(saved.dateTime.value!.isBefore(before), isFalse);
      expect(saved.status, LogStatus.needsReview);
      expect(find.byType(FirstRunSetupScreen), findsOneWidget);
      await tester.tap(find.text('Enter QSO manually'));
      await tester.pumpAndSettle();
      await tester.enterText(callsign, 'W1AW');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(repository.saved?.status, LogStatus.draft);
      expect(repository.saved?.callsign.value, 'W1AW');
    },
  );

  testWidgets('review saves the stated unfinished status and retries errors', (
    tester,
  ) async {
    final repository = _CapturingQsoRepository()..failNextSave = true;
    final logs = [
      _unfinishedDraft('pending', LogStatus.needsReview),
      _unfinishedDraft('draft', LogStatus.draft),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
          qrzUploadProvider.overrideWith((ref, id) async => null),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  for (final log in logs)
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<LogStatus>(
                          builder: (_) => QsoReviewScreen(draft: log),
                        ),
                      ),
                      child: Text(log.id!),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('pending'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm and save'), findsNothing);
    final keep = find.text('Keep pending review');
    await tester.tap(keep);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save this QSO. Try saving again.'),
      findsOneWidget,
    );
    expect(repository.saved, isNull);
    expect(find.byType(QsoReviewScreen), findsOneWidget);
    await tester.tap(keep);
    await tester.pumpAndSettle();
    expect(find.byType(QsoReviewScreen), findsNothing);
    expect(repository.saved?.status, LogStatus.needsReview);
    expect(repository.saved?.callsign.reviewed, isFalse);

    await tester.tap(find.text('draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(repository.saved?.status, LogStatus.draft);
  });

  testWidgets(
    'dark review field borders and keyboard reachability meet the minimums',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
            stationEquipmentProvider.overrideWith(
              _EmptyStationEquipmentNotifier.new,
            ),
            qrzUploadProvider.overrideWith((ref, id) async => null),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(Brightness.dark),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: QsoReviewScreen(
              draft: _unfinishedDraft('pending', LogStatus.needsReview),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final callsign = find.byType(TextFormField).first;
      final theme = Theme.of(tester.element(callsign));
      final overlay = theme.colorScheme.secondaryContainer;
      expect(
        theme.inputDecorationTheme.enabledBorder?.borderSide.color,
        darkReviewFieldOutline,
      );
      for (final border in [
        theme.inputDecorationTheme.enabledBorder!,
        theme.inputDecorationTheme.focusedBorder!,
        theme.inputDecorationTheme.errorBorder!,
        theme.inputDecorationTheme.focusedErrorBorder!,
      ]) {
        final foreground = border.borderSide.color.computeLuminance();
        final background = overlay.computeLuminance();
        expect(
          (foreground + 0.05) / (background + 0.05),
          greaterThanOrEqualTo(3),
        );
      }

      await tester.showKeyboard(callsign);
      tester.view.viewInsets = const FakeViewPadding(bottom: 315);
      await tester.pumpAndSettle();
      final keep = find.text('Keep pending review').hitTestable();
      expect(keep, findsOneWidget);
      expect(tester.getRect(keep).bottom, lessThan(740 - 315));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('FMO review confirms a callsign and saves without RF fields', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _CapturingQsoRepository();
    const missing = QsoField(value: '');
    final draft = QsoDraft(
      callsign: const QsoField(
        value: 'K1ABC',
        confidence: 0.74,
        sourceText: 'Kilo One Alpha Bravo Charlie',
      ),
      dateTime: QsoField(value: DateTime(2026, 7, 17, 9, 30)),
      band: missing,
      frequency: missing,
      mode: missing,
      sentRst: missing,
      receivedRst: missing,
      fmoRelayUid: 'relay-42',
      fmoRelayName: 'Test relay',
      status: LogStatus.needsReview,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: QsoReviewScreen(draft: draft),
        ),
      ),
    );
    await tester.pump();

    final confirm = find.widgetWithText(FilledButton, 'Confirm and save');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(find.text('Test relay'), findsOneWidget);
    await tester.tap(find.text('Confirm correct'));
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(repository.saved?.status, LogStatus.confirmed);
    expect(repository.saved?.fmoRelayUid, 'relay-42');
    expect(repository.saved?.frequency.value, isEmpty);
  });

  testWidgets('低置信度字段显示来源并可显式确认', (tester) async {
    final repository = _CapturingQsoRepository();
    final draft = QsoDraft(
      callsign: const QsoField(
        value: 'K1ABC',
        confidence: 0.6,
        sourceText: 'Kilo One Alpha Bravo Charlie',
      ),
      dateTime: QsoField(value: DateTime(2026, 7, 17, 9, 30)),
      band: const QsoField(value: '20m'),
      frequency: const QsoField(value: '14.250'),
      mode: const QsoField(value: 'SSB'),
      sentRst: const QsoField(value: '59'),
      receivedRst: const QsoField(value: '57'),
      status: LogStatus.needsReview,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: QsoReviewScreen(draft: draft),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Review required'), findsOneWidget);
    expect(
      find.text('Source excerpt: Kilo One Alpha Bravo Charlie'),
      findsOneWidget,
    );

    await tester.tap(find.text('Confirm correct'));
    await tester.pump();

    expect(find.text('Review required'), findsNothing);
    expect(find.textContaining('Source excerpt:'), findsNothing);

    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();

    expect(repository.saved?.callsign.reviewed, isTrue);
    expect(repository.saved?.status, LogStatus.confirmed);
    expect(repository.saved?.callsign.userEdited, isFalse);
    expect(repository.saved?.callsign.confidence, 0.6);
    expect(
      repository.saved?.callsign.sourceText,
      'Kilo One Alpha Bravo Charlie',
    );
    expect(repository.saved?.band.userEdited, isFalse);
  });

  testWidgets('人工编辑字段保留原置信度与来源并写入编辑状态', (tester) async {
    final repository = _CapturingQsoRepository();
    final draft = QsoDraft(
      callsign: const QsoField(
        value: 'K1ABC',
        confidence: 0.6,
        sourceText: 'Kilo One Alpha Bravo Charlie',
      ),
      dateTime: QsoField(value: DateTime(2026, 7, 17, 9, 30)),
      band: const QsoField(value: '20m'),
      frequency: const QsoField(value: '14.250'),
      mode: const QsoField(value: 'SSB'),
      sentRst: const QsoField(value: '59'),
      receivedRst: const QsoField(value: '57'),
      status: LogStatus.needsReview,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: QsoReviewScreen(draft: draft),
        ),
      ),
    );
    await tester.pump();

    final callsign = find.byType(TextFormField).first;
    await tester.showKeyboard(callsign);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'N',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    final editable = find.descendant(
      of: callsign,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'N0CALL',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();

    expect(repository.saved?.callsign.value, 'N0CALL');
    expect(repository.saved?.callsign.userEdited, isTrue);
    expect(repository.saved?.callsign.reviewed, isTrue);
    expect(repository.saved?.callsign.confidence, 0.6);
    expect(
      repository.saved?.callsign.sourceText,
      'Kilo One Alpha Bravo Charlie',
    );
  });

  testWidgets('QRZ requires field review to be explicitly saved', (
    tester,
  ) async {
    final draft = QsoDraft(
      id: 'qso-test',
      callsign: const QsoField(value: 'K1ABC', confidence: 0.6),
      dateTime: QsoField(value: DateTime(2026, 7, 17, 9, 30)),
      band: const QsoField(value: '20m'),
      frequency: const QsoField(value: '14.250'),
      mode: const QsoField(value: 'SSB'),
      sentRst: const QsoField(value: '59'),
      receivedRst: const QsoField(value: '57'),
      status: LogStatus.confirmed,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qrzUploadProvider.overrideWith((ref, id) async => null),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: QsoReviewScreen(draft: draft),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final uploadButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Upload'),
    );
    expect(uploadButton.onPressed, isNull);
    expect(
      find.text(
        'Unreviewed fields remain; this QSO cannot be saved as confirmed',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Confirm correct'));
    await tester.tap(find.text('Confirm correct'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await tester.pumpAndSettle();

    final uploadAfterReview = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Upload'),
    );
    expect(uploadAfterReview.onPressed, isNull);
    expect(
      find.text('Save and confirm the edits before uploading.'),
      findsOneWidget,
    );
  });

  testWidgets('持久化转写默认折叠并按时间轴气泡展示', (tester) async {
    final repository = _CapturingQsoRepository();
    final draft = QsoDraft(
      callsign: const QsoField(value: 'K1ABC'),
      dateTime: QsoField(value: DateTime(2026, 7, 22, 10)),
      band: const QsoField(value: '20m'),
      frequency: const QsoField(value: '14.250'),
      mode: const QsoField(value: 'SSB'),
      sentRst: const QsoField(value: '59'),
      receivedRst: const QsoField(value: '57'),
      status: LogStatus.needsReview,
      audioPath: '/app/audio/qso.wav',
      rawTranscript: 'plain full transcript',
      transcriptSegments: const [
        TranscriptSegment(
          speaker: TranscriptSpeaker.other,
          text: 'K1ABC five nine',
          isFinal: true,
          startOffset: Duration.zero,
          endOffset: Duration(seconds: 1),
        ),
        TranscriptSegment(
          speaker: TranscriptSpeaker.self,
          text: 'BA1SELF roger',
          isFinal: true,
          startOffset: Duration(seconds: 1),
          endOffset: Duration(milliseconds: 2500),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(_TestAppSettingsNotifier.new),
          stationEquipmentProvider.overrideWith(
            _EmptyStationEquipmentNotifier.new,
          ),
          qsoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: QsoReviewScreen(draft: draft),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('retained-transcript-expansion')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
    await tester.pumpAndSettle();

    expect(find.text('K1ABC five nine'), findsNothing);
    await tester.tap(find.text('Raw transcript'));
    await tester.pumpAndSettle();

    expect(find.text('K1ABC five nine'), findsOneWidget);
    expect(find.text('BA1SELF roger'), findsOneWidget);
    expect(find.text('0.0–1.0s'), findsOneWidget);
    expect(find.text('1.0–2.5s'), findsOneWidget);

    await tester.ensureVisible(find.text('Confirm and save'));
    await tester.tap(find.text('Confirm and save'));
    await tester.pumpAndSettle();
    expect(repository.saved?.transcriptSegments, hasLength(2));
  });
}

class _TestAppSettingsNotifier extends AppSettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings.defaults();
}

class _EmptyStationEquipmentNotifier extends StationEquipmentNotifier {
  @override
  Future<List<StationEquipment>> build() async => const [];
}

class _CapturingQsoRepository extends QsoRepository {
  _CapturingQsoRepository() : super(AppDatabase());

  QsoDraft? saved;
  bool failNextSave = false;
  final historyRequests = <String>[];

  @override
  Future<DateTime?> latestCallsignContact(
    String callsign, {
    required DateTime before,
    String? excludeId,
    String? excludeAudioPath,
  }) async {
    historyRequests.add(callsign);
    return callsign == 'K2BCE' ? DateTime(2025, 1, 10) : null;
  }

  @override
  Future<List<QsoDraft>> interruptedCandidates() async => const [];

  @override
  Future<String> saveQso(QsoDraft qso) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('AUDIT_SAVE_FAILURE');
    }
    saved = qso.copyWith(id: qso.id ?? 'qso-test');
    return saved!.id!;
  }

  @override
  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async =>
      [?saved];
}

class _ReviewPlayback extends LocalAudioPlaybackService {
  (String, Duration?, Duration?)? window;
  bool? reduced;
  var stopped = 0;
  Completer<void>? _pending;

  @override
  Future<void> playReviewClip(
    String path,
    ReviewAudioWindow range, {
    required bool reduceNoise,
    required void Function() onReady,
  }) {
    _pending?.complete();
    window = (path, range.$1, range.$2);
    reduced = reduceNoise;
    onReady();
    return (_pending = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    stopped++;
    _pending?.complete();
    _pending = null;
  }
}

QsoDraft _unfinishedDraft(String id, LogStatus status) => QsoDraft(
  id: id,
  callsign: const QsoField(value: 'N0AUDIT', confidence: 0.6),
  dateTime: QsoField(value: DateTime(2026, 7, 22, 10)),
  band: const QsoField(value: '20m'),
  frequency: const QsoField(value: '14.250'),
  mode: const QsoField(value: 'SSB'),
  sentRst: const QsoField(value: '59'),
  receivedRst: const QsoField(value: ''),
  status: status,
);
