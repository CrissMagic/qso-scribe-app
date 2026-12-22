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

import 'qsl_card_test.dart' show qslAdifFixture;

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
      final qso = decodeAdif(utf8.encode(qslAdifFixture)).single.qso!;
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
      await v15.setVersion(15);
      await v15.close();

      final upgraded = AppDatabase(databasePath: path);
      final logs = QsoRepository(upgraded);
      final statuses = QslTrackingRepository(upgraded);
      expect(
        await (await upgraded.instance).getVersion(),
        AppDatabase.databaseVersion,
      );
      final original = (await logs.findQso(id))!;
      expect(original.adifDetails!.stationCallsign, 'ZZ1LAB');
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
      expect((await logs.findQso(id))!.updatedAt, original.updatedAt);
      expect((await logs.findQso(id))!.status, LogStatus.confirmed);
      expect(
        (await ExportService(logs).exportAdif(const ExportFilter())).content,
        adifBefore,
      );
      expect(
        (await (await upgraded.instance).query('logbook_uploads')).single,
        containsPair('status', 'succeeded'),
      );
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
