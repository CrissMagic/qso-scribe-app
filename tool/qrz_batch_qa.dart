import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/settings_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qrz_logbook_upload_service.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:qso_scribe_app/src/ui/qso_scribe_app.dart';

// Run only on a disposable emulator. The normal app does not use this entrypoint.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationDocumentsDirectory();
  final database = AppDatabase(
    databasePath: p.join(directory.path, 'qrz-batch-qa.sqlite'),
  );
  final settings = SettingsRepository(database);
  final logs = QsoRepository(database);
  if ((await logs.listQsos()).isEmpty) {
    for (final (index, call) in [
      'N0QA1/P',
      'N0QA2/P',
      'N0QA3/P',
      'N0QA4/P',
    ].indexed) {
      await logs.saveQso(
        QsoDraft(
          id: 'qa-$index',
          callsign: QsoField(value: call),
          dateTime: QsoField(value: DateTime.utc(2026, 12, 17, 9, 30 - index)),
          band: const QsoField(value: '20m'),
          frequency: const QsoField(value: '14.250'),
          mode: const QsoField(value: 'SSB'),
          sentRst: const QsoField(value: '59'),
          receivedRst: const QsoField(value: '57'),
          status: index == 3 ? LogStatus.needsReview : LogStatus.confirmed,
        ),
      );
    }
  }
  await settings.saveSettings(
    const AppSettings.defaults().copyWith(checkUpdatesOnStartup: false),
  );
  await settings.saveSetupCompleted(true);
  await settings.saveQrzApiKey('fixture-key');
  final mock = MockClient((request) async {
    final adif = request.bodyFields['ADIF'] ?? '';
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (adif.contains('N0QA1/P')) {
      return http.Response('RESULT=OK&COUNT=1&LOGID=101', 200);
    }
    if (adif.contains('N0QA2/P')) {
      return http.Response(
        'RESULT=FAIL&COUNT=0&REASON=Synthetic rejection',
        200,
      );
    }
    return http.Response('Fixture gateway timeout', 504);
  });
  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        qrzLogbookUploadServiceProvider.overrideWith(
          (ref) => QrzLogbookUploadService(
            httpClient: mock,
            endpoint: Uri.parse('http://127.0.0.1/qrz-fixture'),
          ),
        ),
      ],
      child: const QsoScribeApp(),
    ),
  );
}
