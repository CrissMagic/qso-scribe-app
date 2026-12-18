import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_geography.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

import 'fixtures/qso_map.dart';

void main() {
  testWidgets(
    'log entry opens map, expands the region and opens the exact log',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, const LogsScreen());
      await _tap(tester, find.byTooltip('QSO map'));
      expect(find.text('World · 11 stations'), findsOneWidget);
      expect(find.text('18,038 km'), findsOneWidget);
      expect(find.text('New +5'), findsOneWidget);
      // London's painted position lies inside the neighboring hit target.
      await tester.tapAt(
        tester.getCenter(find.bySemanticsLabel('G4DEMO, open 1 log')),
      );
      await tester.pumpAndSettle();
      expect(find.text('G4DEMO'), findsOneWidget);
      await _tap(tester, find.text('Done'));
      await _tap(tester, find.bySemanticsLabel('Open region for 5 stations'));
      semantics.dispose();
      expect(find.text('Region · East Asia · 5 / 11 stations'), findsOneWidget);
      // The caption also gives an accessible list for crowded map markers.
      await _tap(tester, find.text('Region · East Asia · 5 / 11 stations'));
      await _tap(tester, find.widgetWithText(ListTile, 'JA1DEMO'));
      expect(find.text('Matching logs · 2'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(ListTile, 'Dec 12, 2026 09:42 · 15m SSB'),
      );
      final review = tester.widget<QsoReviewScreen>(
        find.byType(QsoReviewScreen),
      );
      expect(review.draft.id, 'C02');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'combined controls update statistics and clear no-results state',
    (tester) async {
      await _show(tester, QsoMapScreen(onBack: () {}));
      await _tap(tester, find.text('Filter'));
      for (final option in ['POTA', '20m', 'FT8', 'IC-705']) {
        await _tap(tester, find.widgetWithText(ChoiceChip, option));
      }
      await _tap(tester, find.text('View 2 QSOs'));
      expect(find.text('World · 2 stations'), findsOneWidget);
      await _tap(tester, find.text('Filter'));
      await _tap(tester, find.widgetWithText(ChoiceChip, 'SOTA'));
      await _tap(tester, find.text('View 0 QSOs'));
      expect(find.text('No matching contacts'), findsOneWidget);
      await _tap(tester, find.text('Clear filters'));
      expect(find.textContaining('22 QSOs'), findsOneWidget);
    },
  );

  testWidgets('report preview and explicit share use identical redacted text', (
    tester,
  ) async {
    final sends = <Object?>[];
    const channel = MethodChannel('qso_scribe/map_report');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'share');
      sends.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _show(tester, QsoMapScreen(onBack: () {}));
    await _tap(tester, find.byTooltip('Report preview'));
    String preview() => tester
        .widget<SelectableText>(
          find.byKey(const ValueKey('qso-report-preview')),
        )
        .data!;
    expect(
      preview(),
      contains('13 QSOs · 5 first contacts · 11 grids · 5 new'),
    );
    expect(preview(), contains('09:00–12:00'));
    expect(preview(), contains('JA1DEMO'));
    expect(preview(), contains('OL72'));
    expect(preview(), isNot(contains('114.0579')));
    expect(preview(), isNot(contains('139.6917')));
    expect(sends, isEmpty);

    await _tap(tester, find.widgetWithText(SwitchListTile, 'Hide callsigns'));
    expect(preview(), isNot(contains('DEMO')));
    await _tap(tester, find.text('Share'));
    expect(sends.single, preview());

    await _tap(
      tester,
      find.widgetWithText(SwitchListTile, 'Hide precise coordinates'),
    );
    expect(preview(), contains('22.5431, 114.0579'));
    expect(preview(), isNot(contains('55.5, 37.0')));
    expect(preview(), isNot(contains('DEMO')));
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Monthly report'));
    expect(preview(), contains('13 QSOs'));
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Annual report'));
    expect(preview(), contains('22 QSOs'));
    expect(sends, hasLength(1));
  });

  for (final width in [320.0, 360.0, 390.0]) {
    testWidgets('dark 1.3× map and filter render at ${width.toInt()} dp', (
      tester,
    ) async {
      await _show(
        tester,
        QsoMapScreen(onBack: () {}),
        width: width,
        scale: 1.3,
        dark: true,
      );
      expect(find.text('World · 11 stations'), findsOneWidget);
      await _tap(tester, find.byTooltip('Filter'));
      expect(find.text('View 13 QSOs').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [360.0, 390.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'map labels clear markers and legend at ${width.toInt()} dp, large, dark=$dark',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await _show(
            tester,
            QsoMapScreen(onBack: () {}),
            width: width,
            scale: 1.3,
            dark: dark,
          );
          final cluster = find.bySemanticsLabel('Open region for 5 stations');
          final clusterGlyph = Rect.fromCenter(
            center: tester.getCenter(cluster),
            width: 29,
            height: 29,
          );
          final east = tester.getRect(find.text('East Asia'));
          expect(east.bottom, lessThan(clusterGlyph.top - 3));
          await tester.tap(cluster);
          await tester.pumpAndSettle();
          expect(
            find.text('Region · East Asia · 5 / 11 stations'),
            findsOneWidget,
          );

          await _tap(tester, find.text('Grid'));
          final manila = find.bySemanticsLabel('DU3DEMO, open 1 log');
          final taipei = find.bySemanticsLabel('BV2DEMO, open 1 log');
          _expectLabelSpacing(
            tester,
            ['OL72', 'PL05', 'PK04', 'Station'],
            [
              for (final marker in [manila, taipei])
                Rect.fromCenter(
                  center: tester.getCenter(marker),
                  width: 24,
                  height: 24,
                ),
              tester.getRect(
                find.textContaining('Grid estimate', findRichText: true),
              ),
            ],
          );
          await _tap(tester, manila);
          expect(find.text('DU3DEMO'), findsOneWidget);
          expect(find.text('Matching logs · 1'), findsOneWidget);
          semantics.dispose();
        },
      );
    }
  }

  testWidgets(
    'grid label near the viewport edge clears the caption after filtering',
    (tester) async {
      final logs = mapFixture();
      final sample = logs.first;
      const edge = GeoPoint(29.97, 108.01);
      await _show(
        tester,
        QsoMapScreen(onBack: () {}),
        width: 360,
        scale: 1.3,
        logs: [
          ...logs,
          sample.copyWith(
            id: 'edge',
            callsign: const QsoField(value: 'K9EDGE'),
            mapDetails: QsoMapDetails(
              activity: 'POTA',
              origin: sample.mapDetails.origin,
              contact: const QsoMapLocation(
                coordinates: edge,
                source: QsoLocationSource.log,
              ),
            ),
          ),
        ],
      );
      await _tap(tester, find.text('Grid'));
      _expectLabelSpacing(
        tester,
        [edge.grid, 'OL72', 'PL05', 'PK04'],
        [tester.getRect(find.text('Grid · 3 / 12 stations'))],
      );
      await _tap(tester, find.byTooltip('Filter'));
      await _tap(tester, find.widgetWithText(ChoiceChip, 'POTA'));
      await _tap(tester, find.widgetWithText(ChoiceChip, '20m'));
      await _tap(tester, find.text('View 5 QSOs'));
      expect(find.text('PK04'), findsNothing);
      _expectLabelSpacing(
        tester,
        [edge.grid, 'OL72', 'PL05'],
        [tester.getRect(find.text('Grid · 2 / 5 stations'))],
      );
    },
  );

  testWidgets('empty and missing-location states have different actions', (
    tester,
  ) async {
    await _show(tester, QsoMapScreen(onBack: () {}), logs: []);
    expect(find.text('No contacts yet'), findsOneWidget);
    expect(find.text('Import logs'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, QsoMapScreen(onBack: () {}), logs: [mapFixture()[12]]);
    await _tap(tester, find.text('View missing locations'));
    await _tap(tester, find.widgetWithText(ListTile, 'VR2DEMO'));
    expect(find.text('Matching logs · 1'), findsOneWidget);
    expect(find.text('18,038 km'), findsNothing);
  });

  testWidgets(
    'review validates a locator and updates the same log in the map',
    (tester) async {
      await _show(
        tester,
        QsoMapScreen(onBack: () {}),
        logs: [mapFixture()[12]],
      );
      await _tap(tester, find.text('View missing locations'));
      await _tap(tester, find.widgetWithText(ListTile, 'VR2DEMO'));
      await _tap(
        tester,
        find.widgetWithText(ListTile, 'Dec 12, 2026 21:26 · 40m SSB'),
      );
      final details = find.text('Map log details');
      await tester.scrollUntilVisible(
        details,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, details);
      final location = find.widgetWithText(TextFormField, 'Contact location');
      await tester.enterText(location, 'invalid');
      await _tap(tester, find.text('Done'));
      expect(
        find.text('Enter a valid grid or latitude, longitude.'),
        findsOneWidget,
      );
      await tester.enterText(location, 'ol72');
      await _tap(tester, find.text('Done'));
      await _tap(tester, find.text('Confirm and save'));
      expect(find.text('World · 1 station'), findsOneWidget);
      expect(find.text('View missing locations'), findsNothing);
    },
  );
}

void _expectLabelSpacing(
  WidgetTester tester,
  List<String> labels,
  List<Rect> obstacles,
) {
  final map = tester.getRect(find.byKey(const ValueKey('qso-map-labels')));
  for (final label in labels) {
    final bounds = tester.getRect(find.text(label)).inflate(1);
    expect(
      map.contains(bounds.topLeft) && map.contains(bounds.bottomRight),
      isTrue,
      reason: '$label at $bounds in $map',
    );
    expect(obstacles.any(bounds.overlaps), isFalse, reason: label);
    obstacles.add(bounds);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _show(
  WidgetTester tester,
  Widget root, {
  double width = 390,
  double scale = 1,
  bool dark = false,
  List<QsoDraft>? logs,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        qsoLogProvider.overrideWith(() => _MapLogs(logs ?? mapFixture())),
        appSettingsProvider.overrideWith(_MapSettings.new),
        stationEquipmentProvider.overrideWith(_MapEquipment.new),
        qrzUploadProvider.overrideWith((ref, id) async => null),
        stationSessionsProvider.overrideWith(
          (ref) async => [
            StationSession(
              id: 'fixture-session',
              startedAt: DateTime(2026, 12, 12, 9),
              parameters: const StationParameters(name: 'Wutong field session'),
              allowCloud: false,
            ),
          ],
        ),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildAppTheme(dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: root,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _MapSettings extends AppSettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings.defaults();
}

class _MapEquipment extends StationEquipmentNotifier {
  @override
  Future<List<StationEquipment>> build() async => [];
}

class _MapLogs extends QsoLogNotifier {
  _MapLogs(this.logs);
  final List<QsoDraft> logs;

  @override
  Future<List<QsoDraft>> build() async => logs;

  @override
  Future<String> save(QsoDraft qso) async {
    state = AsyncData([
      for (final existing in state.requireValue)
        existing.id == qso.id ? qso : existing,
    ]);
    return qso.id!;
  }
}
