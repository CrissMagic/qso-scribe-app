import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/service_contracts.dart';
import 'package:qso_scribe_app/src/services/station_realtime_capture.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_control.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

void main() {
  testWidgets(
    'Chinese cockpit updates its equipment rows from subtitle events',
    (tester) async {
      _viewport(tester, const Size(844, 360));
      final started = DateTime.utc(2026);
      final recorder = RecordingSessionNotifier();
      final source = _CockpitSpeech();
      final live = _TestCapture(
        _draft(started).copyWith(
          sentRst: const QsoField(value: '57'),
          receivedRst: const QsoField(value: ''),
        ),
      );
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
          recordingSessionProvider.overrideWith(() => recorder),
          qsoCaptureProvider.overrideWith(() => live),
        ],
      );
      addTearDown(scope.dispose);
      recorder.buildForTest(scope, started);
      await tester.pumpWidget(
        _fixture(
          scope,
          const QsoCockpit(mode: TranscriptionMode.streaming),
          locale: const Locale('zh'),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      late final StationRealtimeCapture transport;
      transport = StationRealtimeCapture(
        resolve: () async => source,
        onChange: () => live.showLive(transport.visible),
        onStable: (_) {},
      );
      await tester.pump();
      source.sentence('我在深圳南山，用 FT-65', id: '1');
      await tester.pump();
      final rig = find.text('FT-65').hitTestable();
      expect(rig, findsOneWidget);
      final rigPosition = tester.getTopLeft(rig);
      expect(rigPosition.dx, greaterThan(550));
      expect(find.text('深圳南山'), findsOneWidget);

      source.sentence('天线是原装短天线，发射功率五瓦，给你五九', id: '2', isFinal: false);
      await tester.pump();
      expect(find.text('原装短天线').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(rig), rigPosition);
      expect(find.text('59').hitTestable(), findsOneWidget);
      expect(find.text('5 W').hitTestable(), findsOneWidget);
      expect(transport.stable, hasLength(1));

      source.sentence('天线是原装短天线，发射功率五瓦，给你五九', id: '2');
      source.sentence('更正，我用八重洲 FT-七零D', id: '3');
      source.sentence('现在改成两瓦了', id: 'power');
      source.sentence('同频插话，这里是 K1NEW，我用 IC-7300', id: '4');
      await tester.pump();
      expect(find.text('八重洲 FT-70D').hitTestable(), findsOneWidget);
      expect(find.text('IC-7300'), findsNothing);
      expect(find.text('59').hitTestable(), findsOneWidget);
      expect(find.text('2 W').hitTestable(), findsOneWidget);
      await tester.runAsync(transport.finish);
      live.freshSegment();
      await tester.pump();
      expect(find.text('八重洲 FT-70D'), findsNothing);
      expect(find.text('原装短天线'), findsNothing);
      expect(find.text('2 W'), findsNothing);
    },
  );

  testWidgets('radio cockpit shows the reason for a local realtime fallback', (
    tester,
  ) async {
    _viewport(tester, const Size(844, 360));
    final recorder = RecordingSessionNotifier();
    final live = _TestCapture(_draft(DateTime.utc(2026)));
    final radio = Vrn76Receiver(supported: true);
    addTearDown(radio.dispose);
    final scope = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
        recordingSessionProvider.overrideWith(() => recorder),
        qsoCaptureProvider.overrideWith(() => live),
        streamingConfiguredProvider.overrideWith((_) async => true),
        vrn76ReceiverProvider.overrideWithValue(radio),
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
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      _fixture(scope, const QsoCockpit(mode: TranscriptionMode.streaming)),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(QsoCockpit)));
    expect(find.text(l.vrn76RealtimePermissionNeeded), findsOneWidget);
    recorder.setSession(
      RecordingSessionState(
        isRecording: true,
        elapsed: const Duration(seconds: 1),
        mode: TranscriptionMode.localAfterQso,
        startedAt: DateTime.utc(2026),
      ),
    );
    live.localWarning('vrn76_realtime_permission_needed');
    await tester.pumpAndSettle();
    expect(find.text(l.stationLocal), findsOneWidget);
    expect(find.text(l.vrn76RealtimePermissionNeeded), findsOneWidget);
    expect(find.text(l.liveTranscript), findsNothing);
  });

  testWidgets(
    'diagnostics open before connecting and copy a narrow-screen summary',
    (tester) async {
      _viewport(tester, const Size(400, 340));
      const radioMethods = MethodChannel('qso_scribe/vrn76');
      final messenger = tester.binding.defaultBinaryMessenger;
      String? clipboard;
      messenger.setMockMethodCallHandler(radioMethods, (call) async {
        return switch (call.method) {
          'paired' => [
            {'id': 1, 'name': 'Private fixture device'},
          ],
          'inspect' => {
            'appVersion': '0.6.0-vrn76-test',
            'appBuild': 20,
            'androidVersion': '17',
            'androidSdk': 37,
            'permission': true,
            'hasBluetooth': true,
            'enabled': true,
            'pairedCount': 1,
            'address': 'FF:FF:FF:FF:FF:FF',
            'name': 'Private fixture device',
          },
          _ => null,
        };
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(radioMethods, null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });
      final radio = Vrn76Receiver(supported: true);
      addTearDown(radio.dispose);
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_DisplaySettings()),
          qsoCaptureProvider.overrideWith(
            () => _TestCapture(_draft(DateTime.utc(2026))),
          ),
          vrn76ReceiverProvider.overrideWithValue(radio),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(_fixture(scope, const QsoCockpit(), scale: 1.3));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(QsoCockpit)));
      await tester.tap(find.byTooltip(l.vrn76Title));
      await tester.pumpAndSettle();
      final diagnostics = find.text(l.vrn76DiagnosticTitle);
      await tester.ensureVisible(diagnostics);
      await tester.tap(diagnostics);
      await tester.pumpAndSettle();
      expect(find.text(l.vrn76DiagChooseDevice), findsOneWidget);
      await tester.tap(find.text(l.vrn76DiagPreview));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);
      expect(clipboard, isNull);
      await tester.tap(find.text(l.vrn76Diagnostic));
      await tester.pumpAndSettle();
      expect(clipboard, contains('app_build=20'));
      expect(clipboard, contains('audio_stage=idle'));
      expect(clipboard, contains('selected_paired=unknown'));
      expect(clipboard, isNot(contains('Private fixture device')));
      expect(clipboard, isNot(contains('FF:FF')));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final language in ['en', 'zh']) {
    testWidgets('VR-N76 cockpit and display switches in $language at 1.3×', (
      tester,
    ) async {
      _viewport(tester, const Size(844, 360));
      final started = DateTime.utc(2026, 12, 18);
      final recorder = RecordingSessionNotifier();
      final settings = _DisplaySettings();
      final radio = Vrn76Receiver(supported: true);
      addTearDown(radio.dispose);
      final statuses = StreamController<Vrn76Status>();
      addTearDown(statuses.close);
      Vrn76Status selected({
        bool interrupted = false,
        bool known = true,
        bool offline = false,
      }) => (
        selected: true,
        listening: false,
        allowRealtime: true,
        phase: offline ? Vrn76Phase.closed : Vrn76Phase.receiving,
        audioCode: null,
        controlCode: null,
        controlStage: Vrn76ControlStage.ready,
        frames: 16,
        rejected: 0,
        audioMs: 64,
        level: 0.3,
        interrupted: interrupted,
        tuning: offline
            ? null
            : (
                selected: const Vrn76Channel(145512500, 5, 'Local'),
                receiving: const Vrn76Channel(438512500, 8, 'Repeater'),
                template: known ? RadioTemplate.n76 : null,
                other: null,
                selectedSide: 'A',
                receivingSide: 'B',
                dualWatch: true,
                time: started,
              ),
        battery: (percent: 0, level: null),
        signal: 0,
      );
      final live = _TestCapture(
        _draft(started).copyWith(
          vrn76Audio: true,
          callsign: const QsoField(value: 'JA1ABC', reviewed: true),
          sentRst: const QsoField(value: '59', reviewed: true),
          receivedRst: const QsoField(value: '57', reviewed: true),
          qth: const QsoField(value: '深圳南山', reviewed: true),
          rig: const QsoField(value: 'FT-65', reviewed: true),
          antenna: const QsoField(value: '原装短天线', reviewed: true),
        ),
      );
      final scope = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          recordingSessionProvider.overrideWith(() => recorder),
          qsoCaptureProvider.overrideWith(() => live),
          vrn76ReceiverProvider.overrideWithValue(radio),
          vrn76StatusProvider.overrideWith((_) => statuses.stream),
        ],
      );
      addTearDown(scope.dispose);
      recorder.buildForTest(scope, started);
      await tester.pumpWidget(
        _fixture(
          scope,
          const QsoCockpit(),
          scale: 1.3,
          locale: Locale(language),
        ),
      );
      statuses.add(selected());
      scope
          .read(qsoSessionProvider.notifier)
          .record(
            _draft(started).copyWith(
              id: 'previous',
              callsign: const QsoField(value: 'K1OLD'),
            ),
          );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(QsoCockpit)));
      expect(find.textContaining('438.5125 MHz'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('0/15'), findsOneWidget);
      expect(find.text('FT-65').hitTestable(), findsOneWidget);
      expect(find.text('深圳南山').hitTestable(), findsOneWidget);
      for (final height in [360.0, 390.0]) {
        tester.view.physicalSize = Size(844, height);
        await tester.pumpAndSettle();
        for (final field in [
          find.text('${l10n.stationCompleted} 1'),
          find.text('${l10n.needsReview} 1', findRichText: true),
          find.text('${l10n.failed} 0', findRichText: true),
          find.text('0%'),
          find.text('0/15'),
          find.byIcon(Icons.schedule),
          find.text('59'),
          find.text('57'),
          find.text(l10n.endRecording),
        ]) {
          expect(
            field.hitTestable(at: const Alignment(0, .95)),
            findsOneWidget,
          );
          expect(
            field.hitTestable(at: const Alignment(0, -.95)),
            findsOneWidget,
          );
        }
      }
      expect(find.textContaining(l10n.cockpitUnknownSpeaker), findsNothing);
      expect(find.textContaining(l10n.cockpitStable), findsNothing);
      recorder.setSession(
        RecordingSessionState(
          isRecording: true,
          startedAt: started,
          elapsed: const Duration(seconds: 42),
          mode: TranscriptionMode.localAfterQso,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('FT-65'), findsNothing);
      expect(find.text(l10n.stationLocal), findsOneWidget);
      recorder.buildForTest(scope, started);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.cockpitRecent));
      await tester.pumpAndSettle();
      await tester.tap(find.text('K1OLD'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.cockpitArchive), findsOneWidget);
      Navigator.of(tester.element(find.text(l10n.cockpitArchive))).pop();
      await tester.pumpAndSettle();
      statuses.add(selected(interrupted: true));
      await tester.pumpAndSettle();
      expect(find.text(l10n.vrn76LinkGap), findsOneWidget);
      live.showLive(const [
        TranscriptSegment(
          id: 'station-a',
          speaker: TranscriptSpeaker.channelReceive,
          text: 'This is K1ABC',
          isFinal: true,
          recordingAudioOffset: Duration.zero,
        ),
        TranscriptSegment(
          id: 'station-b',
          speaker: TranscriptSpeaker.channelReceive,
          text: 'K1ABC this is N7NEW',
          isFinal: true,
          recordingAudioOffset: Duration(seconds: 2),
        ),
        TranscriptSegment(
          id: 'overlap',
          speaker: TranscriptSpeaker.radioUncertain,
          text: 'Overlapping voices',
          isFinal: true,
          recordingAudioOffset: Duration(seconds: 3),
        ),
        TranscriptSegment(
          id: 'local-tx',
          speaker: TranscriptSpeaker.localTransmit,
          text: '',
          isFinal: true,
          startOffset: Duration(seconds: 4),
          endOffset: Duration(seconds: 6),
          recordingAudioOffset: Duration(seconds: 1),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.textContaining(l10n.radioChannelReceive), findsWidgets);
      expect(find.textContaining('N7NEW'), findsWidgets);
      expect(find.textContaining(l10n.radioUncertainSpeaker), findsOneWidget);
      expect(find.textContaining(l10n.radioLocalTransmit), findsOneWidget);
      expect(find.textContaining(l10n.radioTransmitNoAudio), findsOneWidget);
      final latest = find.text('Overlapping voices');
      expect(
        tester.widget<Text>(latest).style,
        Theme.of(tester.element(latest)).textTheme.appItemTitle,
      );
      expect(latest.hitTestable(), findsOneWidget);
      live.history(3);
      await tester.pumpAndSettle();
      expect(find.text('Stable sentence 3').hitTestable(), findsOneWidget);
      expect(find.text('FT-65').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.cockpitDay));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('FT-65'))).brightness,
        Brightness.light,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip(l10n.cockpitExit));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(844, 2400);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Radio display'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(SwitchListTile, l10n.vrn76Frequency),
      );
      await tester.pumpAndSettle();
      expect(await settings.loadVrn76HiddenFields(), {'frequency'});
      Future<void> toggle(String label) async {
        await tester.tap(find.widgetWithText(SwitchListTile, label));
        await tester.pumpAndSettle();
      }

      Future<double> checkWidth({bool verify = false}) async {
        Navigator.of(tester.element(find.byType(Vrn76DisplayScreen))).pop();
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(844, 360);
        statuses.add(selected());
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('JA1ABC').hitTestable(), findsOneWidget);
        expect(find.text('438.5125 MHz').hitTestable(), findsOneWidget);
        expect(find.text('Stable sentence 3').hitTestable(), findsOneWidget);
        if (verify) {
          final template = find.text('N76 · ${l10n.radioSim}');
          if (settings.style.match) {
            expect(template, findsOneWidget);
            statuses.add(selected(known: false));
            await tester.pumpAndSettle();
            expect(find.text(l10n.radioGeneric), findsOneWidget);
            statuses.add(selected(offline: true, interrupted: true));
            await tester.pumpAndSettle();
            expect(find.text('438.5125 MHz'), findsNothing);
            expect(find.text('14.250 MHz'), findsOneWidget);
            expect(find.text(l10n.vrn76LinkGap), findsOneWidget);
            statuses.add(selected());
            await tester.pumpAndSettle();
            expect(template, findsOneWidget);
          } else {
            expect(find.text(l10n.radioGeneric), findsOneWidget);
          }
          expect(scope.read(recordingSessionProvider).isRecording, isTrue);
          expect(
            scope
                .read(qsoCaptureProvider)
                .requireValue
                .currentDraft
                .frequency
                .value,
            '14.250',
          );
        }
        final width = tester
            .getSize(
              find.ancestor(
                of: find.text(l10n.liveTranscript),
                matching: find.byType(Card),
              ),
            )
            .width;
        await tester.tap(find.byTooltip(l10n.cockpitExit));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(844, 2400);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Radio display'));
        await tester.pumpAndSettle();
        return width;
      }

      for (final label in [
        l10n.vrn76Frequency,
        l10n.vrn76Number,
        l10n.vrn76Name,
        l10n.vrn76Updated,
      ]) {
        await toggle(label);
      }
      final normalWidth = await checkWidth();
      await tester.tap(find.text(l10n.radioSim));
      await tester.pumpAndSettle();
      expect(settings.style, (simulated: true, match: false));
      await checkWidth(verify: true);
      await tester.tap(find.text(l10n.radioMatch));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.radioBoard));
      await tester.pumpAndSettle();
      expect(find.text(l10n.radioMatch), findsNothing);
      await tester.tap(find.text(l10n.radioSim));
      await tester.pumpAndSettle();
      expect(settings.style, (simulated: true, match: true));
      await checkWidth(verify: true);
      await toggle(l10n.vrn76Signal);
      final lessWidth = await checkWidth();
      expect(lessWidth, greaterThan(normalWidth));
      for (final label in [
        l10n.vrn76Battery,
        l10n.vrn76Side,
        l10n.rig,
        l10n.qth,
        l10n.antenna,
      ]) {
        await toggle(label);
      }
      expect(await checkWidth(), greaterThan(lessWidth));
      final tiles = tester.widgetList<SwitchListTile>(
        find.byType(SwitchListTile),
      );
      final labels = tiles
          .where((tile) => tile.value)
          .map((tile) => (tile.title as Text).data!)
          .toList();
      for (final label in labels) {
        await tester.tap(find.widgetWithText(SwitchListTile, label));
        await tester.pump();
      }
      final hidden = await settings.loadVrn76HiddenFields();
      expect(hidden, contains('txPower'));
      expect(hidden, hasLength(15));
      await tester.tap(
        find.byTooltip(
          MaterialLocalizations.of(
            tester.element(find.byType(Vrn76DisplayScreen)),
          ).backButtonTooltip,
        ),
      );
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(844, 360);
      statuses.add(selected());
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('438.5125 MHz'), findsNothing);
      expect(find.text('FT-65'), findsNothing);
      expect(find.byType(Card), findsOneWidget);
      expect(find.text(l10n.endRecording).hitTestable(), findsOneWidget);
      statuses.add(selected(interrupted: true));
      await tester.pumpAndSettle();
      expect(find.text(l10n.vrn76LinkGap).hitTestable(), findsOneWidget);
      expect(find.text('Stable sentence 3').hitTestable(), findsOneWidget);
    });
  }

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
      await tester.tap(find.byTooltip('Go to earliest'));
      await tester.pumpAndSettle();
      expect(find.text('Stable sentence 1').hitTestable(), findsOneWidget);
      live.history(21, partial: true);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest, 3 unread'), findsOneWidget);
      live.history(21);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest, 3 unread'), findsOneWidget);
      live.history(21);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest, 3 unread'), findsOneWidget);
      expect(find.text('Stable sentence 1').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Go to latest, 3 unread'));
      await tester.pumpAndSettle();
      expect(find.text('Stable sentence 21').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Go to earliest'));
      await tester.pumpAndSettle();
      live.history(125);
      await tester.pumpAndSettle();
      expect(find.text('99+'), findsOneWidget);
      expect(find.byTooltip('Go to latest, 104 unread'), findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(
          find.ancestor(
            of: find.text('Stable sentence 123'),
            matching: find.byType(ListTile),
          ),
        ),
        alignment: 1,
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest, 2 unread'), findsOneWidget);
      await tester.drag(
        find.text('Stable sentence 123'),
        const Offset(0, -450),
      );
      await tester.pumpAndSettle();
      expect(find.text('Following'), findsOneWidget);
      await tester.tap(find.byTooltip('Go to earliest'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest'), findsOneWidget);
      live.history(126);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Go to latest, 1 unread'), findsOneWidget);
      live.freshSegment();
      await tester.pumpAndSettle();
      expect(find.text('Stable sentence 126'), findsNothing);
      expect(find.byIcon(Icons.vertical_align_bottom), findsNothing);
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
  Locale? locale,
}) => UncontrolledProviderScope(
  container: scope,
  child: MaterialApp(
    locale: locale,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => Navigator.of(
                  context,
                ).push<void>(MaterialPageRoute(builder: (_) => cockpit)),
                child: const Text('Open'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const Vrn76DisplayScreen()),
                ),
                child: const Text('Radio display'),
              ),
            ],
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
  @override
  Future<({bool simulated, bool match})> loadRadioStyle() async => style;
  ({bool simulated, bool match}) style = (simulated: false, match: false);
  @override
  Future<void> saveRadioStyle(({bool simulated, bool match}) value) async {
    style = value;
  }

  bool daylight = false;
  final hidden = <String>{};

  @override
  Future<bool> loadCockpitDaylight() async => daylight;

  @override
  Future<void> saveCockpitDaylight(bool enabled) async => daylight = enabled;

  @override
  Future<Set<String>> loadVrn76HiddenFields() async => {...hidden};

  @override
  Future<void> setVrn76FieldVisible(String field, bool visible) async {
    if (visible) {
      hidden.remove(field);
    } else {
      hidden.add(field);
    }
  }
}

extension on RecordingSessionNotifier {
  void buildForTest(ProviderContainer scope, DateTime started) {
    scope.read(recordingSessionProvider);
    setSession(
      RecordingSessionState(
        isRecording: true,
        elapsed: const Duration(seconds: 42),
        mode: TranscriptionMode.streaming,
        startedAt: started,
      ),
    );
  }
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

  void showLive(List<TranscriptSegment> segments) => state = AsyncData(
    state.requireValue.copyWith(transcriptSegments: segments),
  );

  void connection(LiveRecognitionStatus status) =>
      state = AsyncData(state.requireValue.copyWith(recognitionStatus: status));

  void localWarning(String warning) => state = AsyncData(
    QsoCaptureState(
      currentDraft: draft,
      recognitionStatus: LiveRecognitionStatus.local,
      warningMessage: warning,
    ),
  );

  void freshSegment() => state = AsyncData(
    QsoCaptureState(
      currentDraft: draft.copyWith(id: 'new-segment'),
      recognitionStatus: LiveRecognitionStatus.live,
    ),
  );

  void history(int count, {bool partial = false}) => state = AsyncData(
    QsoCaptureState(
      currentDraft: draft,
      recognitionStatus: LiveRecognitionStatus.live,
      transcriptSegments: [
        for (var index = 1; index <= count; index++)
          TranscriptSegment(
            speaker: TranscriptSpeaker.other,
            id: 'sentence-$index',
            text: partial && index == count
                ? 'Partial text'
                : 'Stable sentence $index',
            isFinal: !partial || index != count,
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

class _CockpitSpeech implements SpeechTranscriptionProvider {
  final _events = StreamController<TranscriptSegment>.broadcast(sync: true);

  @override
  Stream<TranscriptSegment> get transcriptEvents => _events.stream;
  @override
  Future<void> startSession() async {}
  @override
  Future<void> sendAudioFrame(AudioFrame frame) async {}
  @override
  Future<void> stop() async {
    unawaited(_events.close());
  }

  void sentence(String text, {required String id, bool isFinal = true}) =>
      _events.add(
        TranscriptSegment(
          id: id,
          speaker: TranscriptSpeaker.other,
          text: text,
          isFinal: isFinal,
        ),
      );
}
