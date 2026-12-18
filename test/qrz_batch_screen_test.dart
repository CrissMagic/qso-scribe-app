import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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
      final cancel = find.widgetWithText(
        OutlinedButton,
        MaterialLocalizations.of(context).cancelButtonLabel,
      );
      expect(tester.getSize(confirm).height, greaterThanOrEqualTo(56));
      expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
      if (language == 'en') {
        expect(tester.getTopLeft(cancel).dx, tester.getTopLeft(confirm).dx);
        expect(tester.getTopRight(cancel).dx, tester.getTopRight(confirm).dx);
        expect(
          tester.getCenter(cancel).dy,
          lessThan(tester.getCenter(confirm).dy),
        );
      }
      await tester.tap(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(uploads.claims, ['1']);
      expect(find.text(l10n.qrzBatchChanged), findsOneWidget);
      expect(find.text(l10n.qrzBatchRetry), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('retry preview sends only rejected QRZ rows after confirmation', (
    tester,
  ) async {
    final uploads = _BatchFixtureUploads();
    final logs = _Logs([
      _draft('1', 'N0FIX1', LogStatus.confirmed),
      _draft('2', 'N0FIX2', LogStatus.confirmed),
      _draft('3', 'N0FIX3', LogStatus.confirmed),
    ]);
    final requests = <String>[];
    final timedOut = Completer<http.Response>();
    final service = QrzLogbookUploadService(
      endpoint: Uri.parse('http://127.0.0.1/qrz-fixture'),
      timeout: const Duration(milliseconds: 250),
      httpClient: MockClient((request) async {
        expect(request.url.host, '127.0.0.1');
        final adif = request.bodyFields['ADIF']!;
        final callsign = RegExp(
          r'<CALL:6>(N0FIX[123])',
        ).firstMatch(adif)!.group(1)!;
        requests.add(callsign);
        if (callsign == 'N0FIX3') return timedOut.future;
        if (callsign == 'N0FIX2' && requests.length == 2) {
          return http.Response(
            'RESULT=FAIL&COUNT=0&REASON=Fixture rejection',
            200,
          );
        }
        return http.Response('RESULT=OK&COUNT=1&LOGID=103', 200);
      }),
    );
    addTearDown(service.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          qsoRepositoryProvider.overrideWithValue(logs),
          logbookUploadRepositoryProvider.overrideWithValue(uploads),
          settingsRepositoryProvider.overrideWithValue(_Settings()),
          qrzLogbookUploadServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildAppTheme(Brightness.light),
          home: const QrzBatchScreen(ids: ['1', '2', '3']),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(QrzBatchScreen)),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap(l10n.qrzBatchSelectEligible);
    await tap(l10n.qrzBatchPreview);
    expect(requests, isEmpty);
    await tap(l10n.qrzBatchConfirm);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(requests, ['N0FIX1', 'N0FIX2', 'N0FIX3']);
    expect(find.text(l10n.qrzUploadPendingUnknown), findsOneWidget);
    expect(find.text(l10n.qrzBatchFailed), findsOneWidget);

    await tap(l10n.qrzBatchRetry);
    expect(find.text('N0FIX2'), findsOneWidget);
    expect(find.text('N0FIX1'), findsNothing);
    expect(find.text('N0FIX3'), findsNothing);
    expect(requests, hasLength(3));
    await tap(l10n.qrzBatchConfirm);
    expect(requests, ['N0FIX1', 'N0FIX2', 'N0FIX3', 'N0FIX2']);
    timedOut.complete(http.Response('RESULT=OK&COUNT=1&LOGID=104', 200));
    await tester.pumpAndSettle();
    expect(uploads.entries['3']?.status, LogbookUploadStatus.pending);
    expect(find.text(l10n.qrzBatchRetry), findsNothing);
  });
}

class _BatchFixtureAttempt implements QrzUploadAttempt {
  const _BatchFixtureAttempt(this.qso, this.pending);

  @override
  final QsoDraft qso;
  @override
  final LogbookUploadEntry pending;
}

class _BatchFixtureUploads extends LogbookUploadRepository {
  _BatchFixtureUploads() : super(AppDatabase());

  final entries = <String, LogbookUploadEntry>{};

  @override
  Future<Map<String, LogbookUploadEntry>> listUploads(
    ExternalLogbook logbook,
  ) async => {...entries};

  @override
  Future<({QrzUploadAttempt? attempt, QrzUploadCandidate candidate})> claimQrz(
    QrzUploadCandidate preview,
  ) async {
    final qso = preview.qso;
    final current = entries[qso.id];
    final candidate = QrzUploadCandidate(qso, current);
    if (candidate.block != null) return (attempt: null, candidate: candidate);
    final pending = LogbookUploadEntry(
      id: '${qso.id}-fixture',
      qsoId: qso.id!,
      logbook: ExternalLogbook.qrz,
      status: LogbookUploadStatus.pending,
      updatedAt: DateTime.utc(2026, 12, 18),
    );
    entries[pending.qsoId] = pending;
    return (attempt: _BatchFixtureAttempt(qso, pending), candidate: candidate);
  }

  @override
  Future<LogbookUploadEntry?> finishQrz(
    QrzUploadAttempt attempt, {
    required bool accepted,
    String? remoteId,
  }) async {
    final pending = attempt.pending;
    final entry = LogbookUploadEntry(
      id: pending.id,
      qsoId: pending.qsoId,
      logbook: pending.logbook,
      status: accepted
          ? LogbookUploadStatus.succeeded
          : LogbookUploadStatus.failed,
      updatedAt: pending.updatedAt,
      remoteId: remoteId,
    );
    entries[entry.qsoId] = entry;
    return entry;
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
