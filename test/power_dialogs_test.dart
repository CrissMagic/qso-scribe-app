import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/vrn76/vrn76_receiver.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/state/station_session_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _legacyPowerOptions = [
  '0.5W',
  '00,500w',
  '5',
  '10 W',
  '200mW',
  '1 kW',
  'LOW / field',
];
const _legacyRig = StationEquipment(
  name: 'VR-N76',
  powerOptions: _legacyPowerOptions,
);

void main() {
  test('equipment strings survive SQLite close and reopen', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory = await Directory.systemTemp.createTemp(
      'qso-power-options',
    );
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/equipment.db';
    const primary = StationEquipment(
      name: 'VR-N76',
      powerOptions: ['5W', '10', 'LOW / field', '7w\ncustom', '0.5 W'],
    );
    const secondary = StationEquipment(name: 'FT-65', powerOptions: ['5W']);
    final database = AppDatabase(databasePath: path);
    await SettingsRepository(database).saveEquipment([primary, secondary]);
    await (await database.instance).close();
    final reopened = AppDatabase(databasePath: path);
    addTearDown(() async => (await reopened.instance).close());
    final equipment = await SettingsRepository(reopened).loadEquipment();
    expect(equipment.map((rig) => rig.name), [primary.name, secondary.name]);
    expect(equipment.first.powerOptions, primary.powerOptions);
    expect(equipment.last.powerOptions, secondary.powerOptions);
  });

  testWidgets(
    'legacy power labels are consistent and equivalent rows stay separate',
    (tester) async {
      final settings = _EquipmentSettings()..saved = const [_legacyRig];
      await tester.pumpWidget(
        _app(const StationEquipmentScreen(), settings: settings),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          '0.5\u00a0W, 0.5\u00a0W, 5\u00a0W, 10\u00a0W, 200mW, 1 kW, LOW / field',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.byTooltip('Edit equipment'));
      expect(find.text('0.5 W'), findsNWidgets(2));
      for (final label in ['5 W', '10 W', '200mW', '1 kW', 'LOW / field']) {
        expect(find.text(label), findsOneWidget);
      }
      await _tap(tester, find.byTooltip('Edit power 0.5 W').last);
      final field = tester.widget<TextField>(find.byType(TextField).last);
      expect(field.controller?.text, '0.5');
      expect(field.decoration?.suffixText, 'W');
      await _tap(tester, find.text('Apply edit'));
      await _tap(tester, find.text('Confirm and save'));
      expect(settings.saved.single.powerOptions, _legacyPowerOptions);
    },
  );

  testWidgets(
    'review power preset menu keeps raw values and distinct duplicates',
    (tester) async {
      final settings = _EquipmentSettings()..saved = const [_legacyRig];
      final repository = _PowerQsoRepository();
      final draft = (await _Capture().build()).currentDraft.copyWith(
        callsign: const QsoField(value: 'N0AUDIT'),
        dateTime: QsoField(value: DateTime.utc(2026, 12, 18)),
        band: const QsoField(value: '2m'),
        frequency: const QsoField(value: '145.500'),
        mode: const QsoField(value: 'FM'),
        sentRst: const QsoField(value: '59'),
        receivedRst: const QsoField(value: '59'),
        power: const QsoField(value: 'Old reading 7W'),
      );
      await tester.pumpWidget(
        _app(
          QsoReviewScreen(draft: draft),
          settings: settings,
          repository: repository,
        ),
      );
      await tester.pumpAndSettle();
      final powerField = find.widgetWithText(TextFormField, 'Power');
      await tester.scrollUntilVisible(
        powerField,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      TextEditingController powerController() =>
          tester.widget<TextFormField>(powerField).controller!;
      expect(powerController().text, 'Old reading 7W');

      await _tap(
        tester,
        find.byType(DropdownButtonFormField<StationEquipment?>),
      );
      await _tap(tester, find.text(_legacyRig.name).last);
      expect(powerController().text, '0.5 W');
      final popup = find.descendant(
        of: powerField,
        matching: find.byType(PopupMenuButton<String>),
      );
      await _tap(tester, popup);
      final items = tester.widgetList<PopupMenuItem<String>>(
        find.byType(PopupMenuItem<String>),
      );
      expect(items.map((item) => item.value), _legacyPowerOptions);
      expect(items.map((item) => (item.child! as Text).data), [
        '0.5 W',
        '0.5 W',
        '5 W',
        '10 W',
        '200mW',
        '1 kW',
        'LOW / field',
      ]);
      await _tap(tester, find.text('0.5 W').last);
      expect(powerController().text, '0.5 W');
      await _tap(tester, find.text('Confirm and save'));
      expect(repository.saved?.power?.value, '00,500w');
      expect(settings.saved.single.powerOptions, _legacyPowerOptions);
    },
  );

  testWidgets('power editor saves decimals and retains legacy values by rig', (
    tester,
  ) async {
    final settings = _EquipmentSettings();
    await tester.pumpWidget(
      _app(const StationEquipmentScreen(), settings: settings),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Edit equipment').first);
    final power = find.byType(TextField).last;
    final field = tester.widget<TextField>(power);
    expect(
      field.keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );
    expect(field.textInputAction, TextInputAction.done);
    expect(field.decoration?.suffixText, 'W');

    final addPower = find.widgetWithText(OutlinedButton, 'Add power');
    for (final invalid in ['', '0', '-2', '2 W', '5e2', 'NaN', '2.5.5']) {
      await tester.enterText(power, invalid);
      await _tap(tester, addPower);
      expect(
        find.text('Enter a power greater than 0, such as 0.5.'),
        findsOneWidget,
      );
    }
    for (final duplicate in ['05.00', '10,0']) {
      await tester.enterText(power, duplicate);
      await _tap(tester, addPower);
      expect(find.text('This power is already listed.'), findsOneWidget);
    }
    await tester.enterText(power, '0.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('0.5 W'), findsOneWidget);
    await tester.enterText(power, '000.500');
    await _tap(tester, addPower);
    expect(find.text('This power is already listed.'), findsOneWidget);

    await tester.enterText(power, '');
    await _tap(tester, find.byTooltip('Edit power LOW / field'));
    await tester.enterText(power, '3');
    await _tap(tester, find.text('Cancel edit'));
    expect(find.text('LOW / field'), findsOneWidget);
    await _tap(tester, find.byTooltip('Edit power 0.5 W'));
    await tester.enterText(power, '0.75');
    await _tap(tester, find.text('Apply edit'));
    await _tap(tester, find.byTooltip('Remove power 0.75 W'));
    await tester.enterText(power, '2,50');
    await _tap(tester, find.text('Confirm and save'));
    expect(settings.saved.first.powerOptions, [
      '5',
      '10 W',
      'LOW / field',
      '2.5 W',
    ]);
    expect(settings.saved.last.powerOptions, ['5W']);

    await _tap(tester, find.byTooltip('Edit equipment').first);
    await tester.enterText(power, '3');
    await _tap(tester, find.byTooltip('Back'));
    expect(settings.saved.first.powerOptions, [
      '5',
      '10 W',
      'LOW / field',
      '2.5 W',
    ]);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _app(const StationEquipmentScreen(), settings: settings),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Edit equipment').first);
    expect(find.text('2.5 W'), findsOneWidget);
    expect(find.text('LOW / field'), findsOneWidget);
  });

  testWidgets(
    'saving keeps pending invalid input and a failed write retryable',
    (tester) async {
      final settings = _EquipmentSettings()..failWrite = true;
      await tester.pumpWidget(
        _app(const StationEquipmentScreen(), settings: settings),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Edit equipment').first);
      final power = find.byType(TextField).last;
      final save = find.text('Confirm and save');
      await tester.enterText(power, '2 W');
      await _tap(tester, save);
      expect(
        find.text('Enter a power greater than 0, such as 0.5.'),
        findsOneWidget,
      );
      expect(settings.writes, 0);
      await tester.enterText(power, '2');
      await _tap(tester, save);
      expect(settings.writes, 1);
      expect(find.text('2 W'), findsOneWidget);
      expect(settings.saved.first.powerOptions, ['5', '10 W', 'LOW / field']);
      settings.failWrite = false;
      await _tap(tester, save);
      expect(settings.saved.first.powerOptions, [
        '5',
        '10 W',
        'LOW / field',
        '2 W',
      ]);
      expect(find.byType(EquipmentFormScreen), findsNothing);
    },
  );

  for (final (width, height, language, brightness) in [
    (320.0, 720.0, 'en', Brightness.light),
    (390.0, 844.0, 'zh', Brightness.dark),
    (844.0, 390.0, 'en', Brightness.dark),
    (320.0, 720.0, 'zh', Brightness.light),
  ]) {
    testWidgets(
      'paired Bluetooth actions fit at $width × $height in $language',
      (tester) async {
        _viewport(tester, Size(width, height));
        final radio = _Radio();
        final capture = _Capture();
        addTearDown(radio.dispose);
        await tester.pumpWidget(
          _app(
            const RecordScreen(),
            radio: radio,
            capture: capture,
            language: language,
            brightness: brightness,
            scale: width == 844 ? 0.85 : 1.3,
          ),
        );
        await tester.pumpAndSettle();
        await _tap(tester, find.byIcon(Icons.bluetooth));
        final dialog = find.byType(AlertDialog);
        final context = tester.element(dialog);
        final strings = AppLocalizations.of(context);
        final close = find.byTooltip(
          MaterialLocalizations.of(context).closeButtonLabel,
        );
        expect(tester.getSize(close).shortestSide, greaterThanOrEqualTo(48));
        expect(find.text(strings.vrn76NoDevices), findsNothing);
        expect(find.text(strings.vrn76LoadingDevices), findsNothing);
        expect(find.text(_Radio.longName).hitTestable(), findsOneWidget);
        final connectOnly = find.widgetWithText(
          OutlinedButton,
          strings.vrn76ConnectOnly,
        );
        final connectAndRecord = find.widgetWithText(
          FilledButton,
          strings.vrn76ConnectRecord,
        );
        expect(connectOnly.hitTestable(), findsOneWidget);
        expect(connectAndRecord.hitTestable(), findsOneWidget);
        expect(tester.getSize(connectOnly).height, greaterThanOrEqualTo(48));
        expect(
          tester.getSize(connectAndRecord).height,
          greaterThanOrEqualTo(48),
        );
        if (width == 320 && language == 'en') {
          expect(
            tester.getTopLeft(connectOnly).dy,
            lessThan(tester.getTopLeft(connectAndRecord).dy),
          );
          expect(
            tester.getTopLeft(connectOnly).dx,
            tester.getTopLeft(connectAndRecord).dx,
          );
          expect(
            tester.getTopRight(connectOnly).dx,
            tester.getTopRight(connectAndRecord).dx,
          );
          final only = tester.element(connectOnly);
          final record = tester.element(connectAndRecord);
          for (var tab = 0; tab < 8 && !_hasFocusedDescendant(only); tab++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
          }
          expect(_hasFocusedDescendant(only), isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(_hasFocusedDescendant(record), isTrue);
        } else {
          expect(
            tester.getCenter(connectOnly).dy,
            tester.getCenter(connectAndRecord).dy,
          );
          expect(
            tester.getTopRight(connectOnly).dx,
            lessThan(tester.getTopLeft(connectAndRecord).dx),
          );
        }
        await _tap(tester, close);
        expect(dialog, findsNothing);
        expect(radio.connections, 0);
        await _tap(tester, find.byIcon(Icons.bluetooth));
        await _tap(tester, connectOnly);
        expect(radio.connections, 1);
        expect(capture.starts, 0);
        expect(dialog, findsOneWidget);
        await _tap(
          tester,
          find.descendant(
            of: dialog,
            matching: find.widgetWithText(FilledButton, strings.startRecording),
          ),
        );
        expect(capture.starts, 1);
        expect(dialog, findsNothing);
      },
    );
  }

  testWidgets(
    'Bluetooth pairing guidance and permission retry are conditional',
    (tester) async {
      final radio = _Radio()..denied = true;
      final capture = _Capture();
      addTearDown(radio.dispose);
      await tester.pumpWidget(
        _app(const RecordScreen(), radio: radio, capture: capture),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.byIcon(Icons.bluetooth));
      final strings = AppLocalizations.of(
        tester.element(find.byType(AlertDialog)),
      );
      expect(find.text(strings.vrn76Denied), findsOneWidget);
      expect(find.text(strings.vrn76NoDevices), findsNothing);
      radio
        ..denied = false
        ..devices = [];
      await _tap(tester, find.text(strings.retry));
      expect(find.text(strings.vrn76NoDevices), findsOneWidget);
      final primary = find.widgetWithText(
        FilledButton,
        strings.vrn76ConnectRecord,
      );
      expect(tester.widget<FilledButton>(primary).onPressed, isNull);
      radio.devices = [
        (id: 1, name: _Radio.longName),
        (id: 2, name: 'Second fixture'),
      ];
      await _tap(tester, find.text(strings.retry));
      expect(find.text(strings.vrn76NoDevices), findsNothing);
      expect(tester.widget<FilledButton>(primary).onPressed, isNull);
      await _tap(tester, find.byIcon(Icons.arrow_drop_down));
      await _tap(tester, find.text('Second fixture').hitTestable());
      await _tap(tester, primary);
      expect(radio.lastDevice, 2);
      expect(capture.starts, 1);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets(
    'text import actions remain reachable with a landscape keyboard',
    (tester) async {
      _viewport(tester, const Size(700, 360));
      await tester.pumpWidget(_app(const ImportScreen(), scale: 1.3));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Paste or import text'));
      final dialog = find.byType(AlertDialog);
      final input = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(input, 'Synthetic QSO transcript');
      tester.view.viewInsets = const FakeViewPadding(bottom: 235);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final submit = find.descendant(
        of: dialog,
        matching: find.widgetWithText(FilledButton, 'Import'),
      );
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      final cancel = find.descendant(
        of: dialog,
        matching: find.widgetWithText(TextButton, 'Cancel'),
      );
      await _tap(tester, cancel);
      expect(dialog, findsNothing);
      tester.view.resetViewInsets();
      await _tap(tester, find.text('Paste or import text'));
      expect(find.text('Synthetic QSO transcript'), findsOneWidget);
    },
  );
}

bool _hasFocusedDescendant(Element target) {
  var focused = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((element) {
    focused = element == target;
    return !focused;
  });
  return focused;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _viewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Widget _app(
  Widget home, {
  _EquipmentSettings? settings,
  QsoRepository? repository,
  Vrn76Receiver? radio,
  _Capture? capture,
  double scale = 1,
  String language = 'en',
  Brightness brightness = Brightness.light,
}) => ProviderScope(
  overrides: [
    if (settings != null)
      settingsRepositoryProvider.overrideWithValue(settings),
    if (repository != null) qsoRepositoryProvider.overrideWithValue(repository),
    if (radio != null) vrn76ReceiverProvider.overrideWithValue(radio),
    if (capture != null) qsoCaptureProvider.overrideWith(() => capture),
    transcriptionModeProvider.overrideWithValue(TranscriptionMode.streaming),
    stationKeepAwakeProvider.overrideWith((_) async => false),
    importJobsProvider.overrideWith(_ImportJobs.new),
  ],
  child: MaterialApp(
    theme: buildAppTheme(brightness),
    locale: Locale(language),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: home,
  ),
);

class _PowerQsoRepository extends QsoRepository {
  _PowerQsoRepository() : super(AppDatabase());

  QsoDraft? saved;

  @override
  Future<String> saveQso(QsoDraft qso) async {
    saved = qso;
    return 'power-fixture';
  }

  @override
  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async =>
      [?saved];
}

class _EquipmentSettings extends SettingsRepository {
  _EquipmentSettings() : super(AppDatabase());

  bool failWrite = false;
  int writes = 0;
  List<StationEquipment> saved = const [
    StationEquipment(
      name: 'VR-N76',
      powerOptions: ['5', '10 W', 'LOW / field'],
    ),
    StationEquipment(name: 'FT-65', powerOptions: ['5W']),
  ];

  @override
  Future<AppSettings> loadSettings() async => const AppSettings.defaults();

  @override
  Future<List<StationEquipment>> loadEquipment() async => saved;

  @override
  Future<void> saveEquipment(List<StationEquipment> equipment) async {
    writes++;
    if (failWrite) throw StateError('test write failure');
    saved = equipment;
  }
}

class _Radio extends Vrn76Receiver {
  _Radio() : super(supported: true, events: const Stream.empty());

  static const longName =
      'VR-N76 North Ridge Repeater Survey and Event Support';
  List<Vrn76Device> devices = [(id: 1, name: longName)];
  bool denied = false;
  int connections = 0;
  int? lastDevice;

  @override
  bool get connected => connections > 0;

  @override
  Future<List<Vrn76Device>> pairedDevices() async {
    if (denied) throw PlatformException(code: 'permission_denied');
    return devices;
  }

  @override
  Future<bool> connect(int device) async {
    connections++;
    lastDevice = device;
    return true;
  }
}

class _Capture extends QsoCaptureNotifier {
  int starts = 0;

  @override
  Future<QsoCaptureState> build() async => const QsoCaptureState(
    currentDraft: QsoDraft(
      callsign: QsoField(value: ''),
      dateTime: QsoField(value: null),
      band: QsoField(value: ''),
      frequency: QsoField(value: ''),
      mode: QsoField(value: ''),
      sentRst: QsoField(value: ''),
      receivedRst: QsoField(value: ''),
      status: LogStatus.draft,
    ),
  );

  @override
  Future<bool> startRecordingQso({
    required TranscriptionMode mode,
    bool localOnly = false,
  }) async {
    starts++;
    return true;
  }
}

class _ImportJobs extends ImportJobsNotifier {
  @override
  Future<List<ImportJob>> build() async => const [];
}
