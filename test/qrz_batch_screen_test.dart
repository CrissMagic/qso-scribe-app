import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:qso_scribe_app/l10n/generated/app_localizations.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/logbook_upload_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qrz_upload.dart';
import 'package:qso_scribe_app/src/services/qrz_logbook_upload_service.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/qrz_batch_screen.dart';
import 'package:qso_scribe_app/src/ui/theme.dart';

void main() {
  for (final (language, brightness) in [
    ('en', Brightness.light),
    ('zh', Brightness.dark),
  ]) {
    testWidgets('QRZ preview and confirmation at 320 dp, $language', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final uploads = _Uploads();
      final logs = _Logs([
        _draft('1', 'N0FIX1/P/LONG', LogStatus.confirmed),
        _draft('2', 'N0FIX2/P', LogStatus.needsReview),
      ]);
      final provider = QrzLogbookUploadService(
        httpClient: MockClient(
          (_) async => fail('Changed QSO must not be sent'),
        ),
      );
      addTearDown(provider.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            qsoRepositoryProvider.overrideWithValue(logs),
            logbookUploadRepositoryProvider.overrideWithValue(uploads),
            settingsRepositoryProvider.overrideWithValue(_Settings()),
            qrzLogbookUploadServiceProvider.overrideWithValue(provider),
          ],
          child: MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildAppTheme(brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const QrzBatchScreen(ids: ['1', '2']),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(QrzBatchScreen));
      final l10n = AppLocalizations.of(context);
      final preview = find.widgetWithText(FilledButton, l10n.qrzBatchPreview);
      expect(tester.widget<FilledButton>(preview).onPressed, isNull);
      expect(find.text(l10n.confirmBeforeUpload), findsOneWidget);
      await tester.tap(find.text(l10n.qrzBatchSelectEligible));
      await tester.pumpAndSettle();
      expect(find.text(l10n.qrzBatchSelected(1)), findsOneWidget);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(find.text('N0FIX2/P'), findsNothing);
      await tester.tap(find.byType(ExpansionTile));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);
      expect(uploads.claims, isEmpty);

      await tester.tap(
        find.text(MaterialLocalizations.of(context).cancelButtonLabel),
      );
      await tester.pumpAndSettle();
      expect(uploads.claims, isEmpty);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, l10n.qrzBatchConfirm);
      await tester.tap(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(uploads.claims, ['1']);
      expect(find.text(l10n.qrzBatchChanged), findsOneWidget);
      expect(find.text(l10n.qrzBatchRetry), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Logs extends QsoRepository {
  _Logs(this.logs) : super(AppDatabase());

  final List<QsoDraft> logs;

  @override
  Future<List<QsoDraft>> listQsos([QsoQuery query = const QsoQuery()]) async =>
      logs;
}

class _Uploads extends LogbookUploadRepository {
  _Uploads() : super(AppDatabase());

  final claims = <String>[];

  @override
  Future<Map<String, LogbookUploadEntry>> listUploads(
    ExternalLogbook logbook,
  ) async => {};

  @override
  Future<({QrzUploadAttempt? attempt, QrzUploadCandidate candidate})> claimQrz(
    QrzUploadCandidate preview,
  ) async {
    claims.add(preview.qso.id!);
    return (
      attempt: null,
      candidate: QrzUploadCandidate(
        preview.qso,
        null,
        unavailable: QrzUploadBlock.changed,
      ),
    );
  }
}

class _Settings extends SettingsRepository {
  _Settings() : super(AppDatabase());

  @override
  Future<String> loadQrzApiKey() async => 'fixture-key';
}

QsoDraft _draft(String id, String callsign, LogStatus status) => QsoDraft(
  id: id,
  callsign: QsoField(value: callsign),
  dateTime: QsoField(value: DateTime.utc(2026, 12, 17, 9, 30)),
  band: const QsoField(value: '20m'),
  frequency: const QsoField(value: '14.250'),
  mode: const QsoField(value: 'SSB'),
  sentRst: const QsoField(value: '59'),
  receivedRst: const QsoField(value: '57'),
  status: status,
);
