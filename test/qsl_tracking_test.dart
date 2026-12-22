import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/export_service.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qsl_tracking_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_qsl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _qslAdifFixture =
    '<CALL:9>ZZ0TEST/P <STATION_CALLSIGN:6>zz1lab '
    '<QSO_DATE:8>20261218 <TIME_ON:4>1615 <BAND:3>20m '
    '<FREQ:6>14.250 <MODE:3>USB <RST_SENT:2>59 <RST_RCVD:2>47 '
    '<QSL_SENT:1>Y <APP_FIXTURE_EXTRA:3>xyz <EOR>';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'upgrades v15 and keeps QSL directions through restart and backup restore',
    () async {
      final root = await Directory.systemTemp.createTemp('qsl-status-');
      addTearDown(() => root.delete(recursive: true));
      final path = p.join(root.path, 'old.sqlite');
      final initial = AppDatabase(databasePath: path);
      final qso = decodeAdif(utf8.encode(_qslAdifFixture)).single.qso!;
      final id = await QsoRepository(initial).saveQso(qso);
      final v15 = await initial.instance;
      const originalUpload = {
        'id': 'synthetic-upload',
        'logbook': 'qrz',
        'status': 'succeeded',
        'remote_id': 'fixture',
        'created_at': '2026-12-18T16:15:00Z',
        'updated_at': '2026-12-18T16:15:00Z',
      };
      await v15.insert('logbook_uploads', {...originalUpload, 'qso_id': id});
      await v15.execute('DROP TABLE qsl_tracking');
      await v15.execute('DROP TABLE contest_serials');
      await v15.setVersion(15);
      await v15.close();

      final upgraded = AppDatabase(databasePath: path);
      final logs = QsoRepository(upgraded);
      final statuses = QslTrackingRepository(upgraded);
      final upgradedDb = await upgraded.instance;
      expect(await upgradedDb.getVersion(), AppDatabase.databaseVersion);
      expect(await upgradedDb.query('contest_serials'), isEmpty);
      final original = (await logs.findQso(id))!;
      expect(original.adifDetails!.stationCallsign, 'ZZ1LAB');
      final row = (await upgradedDb.query('qso_logs')).single;
      final fields = jsonDecode(row['field_metadata'] as String) as Map;
      await upgradedDb.update('qso_logs', {
        'field_metadata': jsonEncode({...fields, 'fixtureExtension': 'keep'}),
      });
      final rowBefore = (await upgradedDb.query('qso_logs')).single;
      final uploadBefore = (await upgradedDb.query('logbook_uploads')).single;
      expect(await statuses.find(id), emptyQslTracking);
      final adifBefore = (await ExportService(
        logs,
      ).exportAdif(const ExportFilter())).content;
      const pending = (
        outgoing: QslOutgoing.sent,
        incoming: QslIncoming.pending,
      );
      const complete = (
        outgoing: QslOutgoing.sent,
        incoming: QslIncoming.received,
      );
      expect(
        await statuses.save(id, previous: emptyQslTracking, next: pending),
        isTrue,
      );
      expect(
        await statuses.save(id, previous: pending, next: complete),
        isTrue,
      );
      expect(
        await statuses.save(id, previous: pending, next: emptyQslTracking),
        isFalse,
      );
      expect(await statuses.find(id), complete);
      expect((await upgradedDb.query('qso_logs')).single, rowBefore);
      expect((await logs.findQso(id))!.updatedAt, original.updatedAt);
      expect((await logs.findQso(id))!.status, LogStatus.confirmed);
      expect(
        (await ExportService(logs).exportAdif(const ExportFilter())).content,
        adifBefore,
      );
      expect((await upgradedDb.query('logbook_uploads')).single, uploadBefore);
      await (await upgraded.instance).close();

      final reopened = AppDatabase(databasePath: path);
      addTearDown(() async => (await reopened.instance).close());
      final reopenedTracking = QslTrackingRepository(reopened);
      expect(await reopenedTracking.find(id), complete);
      final backup = File(p.join(root.path, 'fixture.qsobak'));
      await LocalBackupService(reopened, () async => root).write(backup);
      final restoreRoot = await Directory(
        p.join(root.path, 'restore'),
      ).create();
      final destination = AppDatabase(
        databasePath: p.join(restoreRoot.path, 'new.sqlite'),
      );
      addTearDown(() async => (await destination.instance).close());
      final restore = LocalBackupService(destination, () async => restoreRoot);
      final manifest = await restore.inspect(backup);
      expect(
        (await restore.restore(manifest, restoreSettings: false)).added,
        1,
      );
      final restored = QslTrackingRepository(destination);
      expect(await restored.find(id), complete);
      final restoredRow = (await (await destination.instance).query(
        'qso_logs',
      )).single;
      expect(restoredRow['field_metadata'], rowBefore['field_metadata']);
      expect(
        await restored.save(id, previous: complete, next: pending),
        isTrue,
      );
      expect(
        (await restore.restore(manifest, restoreSettings: false)).skipped,
        1,
      );
      expect(await restored.find(id), pending);
      expect(
        await restored.save(id, previous: pending, next: emptyQslTracking),
        isTrue,
      );
      expect(await restored.find(id), emptyQslTracking);
      final restoredDb = await destination.instance;
      await restoredDb.execute(
        'ALTER TABLE qsl_tracking ADD COLUMN extra TEXT',
      );
      await restoredDb.update('qsl_tracking', {'extra': 'preserve'});
      expect(
        await restored.save(id, previous: emptyQslTracking, next: pending),
        isTrue,
      );
      expect(
        await restored.save(id, previous: pending, next: emptyQslTracking),
        isTrue,
      );
      expect(
        (await restoredDb.query('qsl_tracking')).single['extra'],
        'preserve',
      );
      await (await destination.instance).delete(
        'qso_logs',
        where: 'id = ?',
        whereArgs: [id],
      );
      expect(
        await restored.save(id, previous: emptyQslTracking, next: pending),
        isFalse,
      );
      await (await reopened.instance).delete(
        'qso_logs',
        where: 'id = ?',
        whereArgs: [id],
      );
      expect(await reopenedTracking.find(id), emptyQslTracking);
    },
  );
}
