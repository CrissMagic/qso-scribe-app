import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/screens.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  testWidgets('closing QSL status does not refocus the log search', (
    tester,
  ) async {
    await _show(
      tester,
      const LogsScreen(),
      _LogsRepository(),
      database: AppDatabase(database: _EmptyTrackingDatabase()),
    );
    await tester.enterText(find.byType(TextField), 'N0AUDIT');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final search = tester.widget<EditableText>(find.byType(EditableText));
    expect(search.focusNode.hasFocus, isTrue);
    await _tap(tester, find.widgetWithText(TextButton, 'QSL status'));
    await _tap(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(search.focusNode.hasFocus, isFalse);
    expect(search.controller.text, 'N0AUDIT');
    expect(find.widgetWithText(TextButton, 'QSL status'), findsOneWidget);
  });

  testWidgets(
    'log filters stay visible and removable after switching dimensions',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _show(tester, const LogsScreen(), _LogsRepository(), scale: 0.85);

      final filter = find.byTooltip('Filter');
      expect(tester.getSize(filter).shortestSide, greaterThanOrEqualTo(48));
      await _tap(tester, filter);
      await _tap(tester, find.widgetWithText(FilterChip, '20m'));
      await _tap(tester, filter);
      await _tap(tester, find.widgetWithText(FilterChip, 'SSB'));
      expect(find.text('Band · 20m'), findsOneWidget);
      expect(find.text('Mode · SSB'), findsOneWidget);
      expect(find.textContaining('Mode · 1 QSO'), findsOneWidget);
      expect(find.text('N0OTHER'), findsNothing);

      final removeBand = find.bySemanticsLabel('Remove filter: Band · 20m');
      expect(tester.getSize(removeBand).height, greaterThanOrEqualTo(48));
      await _tap(tester, removeBand);
      expect(find.text('Mode · SSB'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Remove filter: Mode · SSB'));
      expect(find.text('N0OTHER'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'N0AUDIT');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      final clear = find.byTooltip('Clear search');
      expect(clear, findsOneWidget);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      final nodes = <SemanticsNode>[];
      void visit(SemanticsNode node) {
        nodes.add(node);
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(
        tester
            .binding
            .renderViews
            .single
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      final logNodes = nodes.where(
        (node) => node.label.contains('N0AUDIT/PORTABLE'),
      );
      expect(logNodes, hasLength(1));
      expect(
        logNodes.single.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(logNodes.single.label, contains('Needs review'));
      await _tap(tester, clear);
      expect(find.text('N0OTHER'), findsOneWidget);
      semantics.dispose();
    },
  );

  for (final locale in ['en', 'zh']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '320 dp at 1.3x renders full $locale status labels in $brightness',
        (tester) async {
          await _show(
            tester,
            const LogsScreen(),
            _LogsRepository(),
            locale: locale,
            brightness: brightness,
            width: 320,
            scale: 1.3,
          );
          final labels = locale == 'en'
              ? ['Needs review', 'Confirmed']
              : ['待确认', '已确认'];
          for (final label in labels) {
            final text = find.descendant(
              of: find.byType(Chip),
              matching: find.text(label),
            );
            final paragraph = tester.renderObject<RenderParagraph>(text);
            expect(
              paragraph.size.width,
              greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicWidth(double.infinity) - 0.01,
              ),
            );
            expect(paragraph.didExceedMaxLines, isFalse);
          }
          expect(find.text('N0AUDIT/PORTABLE/DEMONSTRATION'), findsOneWidget);
          final qsl = find.widgetWithText(
            TextButton,
            locale == 'en' ? 'QSL status' : 'QSL 收发状态',
          );
          expect(tester.getSize(qsl.first).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('load failure is localized and retry restores $locale logs', (
      tester,
    ) async {
      final repo = _LogsRepository()..failLoad = true;
      await _show(tester, const LogsScreen(), repo, locale: locale);
      expect(
        find.text(locale == 'en' ? 'Could not load QSO logs.' : '无法加载 QSO 日志。'),
        findsOneWidget,
      );
      expect(find.textContaining('AUDIT_INTERNAL'), findsNothing);
      repo.failLoad = false;
      await _tap(tester, find.text(locale == 'en' ? 'Retry' : '重试'));
      expect(find.text('N0OTHER'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'N0');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(
        find.byTooltip(locale == 'en' ? 'Clear search' : '清除搜索'),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'text import distinguishes legacy, failure, cancellation and actual save',
    (tester) async {
      final jobs = _ImportJobs();
      final repo = _LogsRepository(jobs: jobs);
      await _show(tester, const ImportScreen(), repo, jobs: jobs, width: 390);
      expect(find.text('No QSO was saved'), findsOneWidget);
      expect(find.text('Saved to Logs'), findsNothing);
      await _tap(tester, find.text('Paste or import text'));
      final dialog = find.byType(AlertDialog);
      final submit = find.descendant(
        of: dialog,
        matching: find.widgetWithText(FilledButton, 'Import'),
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'synthetic text');
      await tester.pump();
      jobs.failPrepare = true;
      await _tap(tester, submit);
      expect(
        find.text('Could not prepare the import. Try importing again.'),
        findsOneWidget,
      );
      expect(find.textContaining('AUDIT_INTERNAL'), findsNothing);
      expect(find.byType(QsoReviewScreen), findsNothing);

      await _tap(tester, find.text('Paste or import text'));
      expect(find.text('synthetic text'), findsOneWidget);
      await _tap(tester, submit);
      expect(
        find.text('Draft ready for review. Save it to add it to Logs.'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Cancelled. No QSO was saved.'), findsWidgets);
      expect(jobs.entries.first.status, ImportJobStatus.cancelled);
      expect(jobs.entries.first.generatedQsoId, isNull);
      expect(repo.saved, isNull);

      await _tap(tester, find.text('Paste or import text'));
      await tester.enterText(find.byType(TextField), 'second synthetic import');
      await tester.pump();
      await _tap(tester, submit);
      await _tap(tester, find.text('Keep pending review'));
      expect(find.byType(QsoReviewScreen), findsNothing);
      expect(find.text('Saved to Logs'), findsOneWidget);
      expect(jobs.entries.first.generatedQsoId, repo.saved?.id);
      expect(repo.saved?.status, LogStatus.needsReview);
    },
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _show(
  WidgetTester tester,
  Widget screen,
  _LogsRepository repository, {
  String locale = 'en',
  Brightness brightness = Brightness.light,
  double width = 390,
  double scale = 1,
  AppDatabase? database,
  _ImportJobs? jobs,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (database != null) appDatabaseProvider.overrideWithValue(database),
        qsoRepositoryProvider.overrideWithValue(repository),
        appSettingsProvider.overrideWith(_Settings.new),
        stationEquipmentProvider.overrideWith(_Equipment.new),
        if (jobs != null) importJobsProvider.overrideWith(() => jobs),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: buildAppTheme(brightness),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _EmptyTrackingDatabase implements Database {
  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LogsRepository extends QsoRepository {
  _LogsRepository({this.jobs}) : super(AppDatabase());

  final _ImportJobs? jobs;
  bool failLoad = false;
  QsoDraft? saved;

  @override
  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async {
    if (failLoad) throw StateError('AUDIT_INTERNAL');
    return [
      _qso(
        'N0AUDIT/PORTABLE/DEMONSTRATION',
        '20m',
        'SSB',
        LogStatus.needsReview,
      ).copyWith(id: 'needs-review-fixture'),
      _qso(
        'N0OTHER',
        '40m',
        'FM',
        LogStatus.confirmed,
      ).copyWith(id: 'confirmed-fixture'),
      ?saved,
    ];
  }

  @override
  Future<String> saveImportedQso(QsoDraft qso, String importJobId) async {
    saved = qso.copyWith(id: 'saved-import');
    jobs!.setJobStatus(
      importJobId,
      ImportJobStatus.completed,
      qsoId: saved!.id,
    );
    return saved!.id!;
  }
}

class _ImportJobs extends ImportJobsNotifier {
  final entries = [_job('legacy', ImportJobStatus.completed)];
  bool failPrepare = false;

  @override
  Future<List<ImportJob>> build() async => entries.toList();

  @override
  Future<ImportDraft> prepareTextImport(String rawText) async {
    if (failPrepare) {
      failPrepare = false;
      throw StateError('AUDIT_INTERNAL');
    }
    final id = 'job-${entries.length}';
    entries.insert(0, _job(id, ImportJobStatus.reviewing));
    state = AsyncData(entries.toList());
    return ImportDraft(
      jobId: id,
      draft: _qso('N0IMPORT', '20m', 'SSB', LogStatus.needsReview),
    );
  }

  void setJobStatus(String id, ImportJobStatus status, {String? qsoId}) {
    entries[entries.indexWhere((entry) => entry.id == id)] = _job(
      id,
      status,
      qsoId: qsoId,
    );
    state = AsyncData(entries.toList());
  }

  @override
  Future<void> cancelReview(String importJobId) async =>
      setJobStatus(importJobId, ImportJobStatus.cancelled);
}

ImportJob _job(String id, ImportJobStatus status, {String? qsoId}) => ImportJob(
  id: id,
  sourceType: ImportSourceType.text,
  createdAt: DateTime(2026, 7, 22),
  updatedAt: DateTime(2026, 7, 22),
  status: status,
  generatedQsoId: qsoId,
);

QsoDraft _qso(String callsign, String band, String mode, LogStatus status) =>
    QsoDraft(
      callsign: QsoField(
        value: callsign,
        confidence: status == LogStatus.needsReview ? 0.6 : 1,
      ),
      dateTime: QsoField(value: DateTime(2026, 12, 31, 23, 59)),
      band: QsoField(value: band),
      frequency: const QsoField(value: ''),
      mode: QsoField(value: mode),
      sentRst: const QsoField(value: '59'),
      receivedRst: const QsoField(value: '57'),
      status: status,
    );

class _Settings extends AppSettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings.defaults();
}

class _Equipment extends StationEquipmentNotifier {
  @override
  Future<List<StationEquipment>> build() async => const [];
}
