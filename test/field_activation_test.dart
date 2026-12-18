import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/export_service.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/station_session_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_activation.dart';
import 'package:qso_scribe_app/src/domain/qso_map.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'validates reference syntax offline and keeps the written park order',
    () {
      const pota = FieldProgram.pota;
      const sota = FieldProgram.sota;
      expect(pota.normalizeReference(' us-0005 , 8p-0004 '), 'US-0005,8P-0004');
      for (final match in [
        '',
        'K-4562@US-CA',
        'VE-10000',
        ' 8p-0004,US-0005 ',
      ]) {
        expect(pota.acceptsReference(match), isTrue, reason: match);
      }
      for (final invalid in [
        '1234',
        'US-5',
        'US-0005,',
        'US-0005@US',
        'G/LD-003',
      ]) {
        expect(pota.acceptsReference(invalid), isFalse, reason: invalid);
      }
      for (final match in ['', ' w2/we-003 ', 'W0C/FR-222', 'G/LD-003']) {
        expect(sota.acceptsReference(match), isTrue, reason: match);
      }
      for (final invalid in [
        'G/LD-03',
        'GLLD-003',
        'G/LD-003,G/LD-004',
        'US-0005',
      ]) {
        expect(sota.acceptsReference(invalid), isFalse, reason: invalid);
      }
    },
  );

  test(
    'activity session survives restart, corrections, ADIF and backup',
    () async {
      final directory = await Directory.systemTemp.createTemp('qso-fields-');
      final restoredDir = await Directory(
        p.join(directory.path, 'restored'),
      ).create();
      final sourcePath = p.join(directory.path, 'qso.sqlite');
      final db = AppDatabase(databasePath: sourcePath);
      final importedDb = AppDatabase(
        databasePath: p.join(directory.path, 'import.sqlite'),
      );
      final restoredDb = AppDatabase(
        databasePath: p.join(restoredDir.path, 'qso.sqlite'),
      );
      late final AppDatabase restartedDb;
      var restarted = false;
      addTearDown(() async {
        await (await importedDb.instance).close();
        await (await restoredDb.instance).close();
        await (await (restarted ? restartedDb : db).instance).close();
        await directory.delete(recursive: true);
      });

      final at = DateTime.utc(2026, 12, 14, 9);
      final sessions = StationSessionRepository(db, clock: () => at);
      final source = QsoRepository(db);
      const radio = StationParameters(
        frequency: '14.250',
        mode: 'USB',
        location: 'OL72',
      );
      final park = await sessions.start(
        radio.withActivation(
          const StationActivation(
            FieldProgram.pota,
            reference: 'US-0005@US-SD',
            number: 'P-01',
            callsign: 'N1TEST/P',
          ),
        ),
        allowCloud: false,
      );
      expect(park.parameters.apply(radio).activation?.number, 'P-01');
      final first = _qso(park, at);
      final contact = first.mapDetails.withFieldActivity(
        pota: first.mapDetails.pota,
        sota: null,
        contactPota: 'CA-0008',
        contactSota: null,
        activationNumber: 'P-01',
      );
      final firstId = await source.saveQso(first.copyWith(mapDetails: contact));
      final otherPark = contact.withFieldActivity(
        pota: contact.pota,
        sota: null,
        contactPota: 'CA-0010',
        contactSota: null,
        activationNumber: 'P-01',
      );
      await source.saveQso(first.copyWith(mapDetails: otherPark));
      final next = _qso(park, at.add(const Duration(minutes: 1)));
      expect(next.mapDetails.contactPota, isNull);
      expect(next.mapDetails.pota, 'US-0005@US-SD');
      await source.saveQso(next.copyWith(status: LogStatus.exported));

      await sessions.end(park.id);
      final summit = await sessions.start(
        radio.withActivation(
          const StationActivation(FieldProgram.sota, number: 'S-01'),
        ),
        allowCloud: false,
      );
      final hunter = _qso(summit, at.add(const Duration(minutes: 2)));
      expect(hunter.mapDetails.pota, isNull);
      expect(hunter.mapDetails.sota, isNull);
      await source.saveQso(
        hunter.copyWith(
          mapDetails: hunter.mapDetails.withFieldActivity(
            pota: null,
            sota: null,
            contactPota: null,
            contactSota: 'G/LD-003',
            activationNumber: 'S-01',
          ),
        ),
      );
      final both = _qso(summit, at.add(const Duration(minutes: 3)));
      await source.saveQso(
        both.copyWith(
          mapDetails: both.mapDetails.withFieldActivity(
            pota: null,
            sota: 'G/NP-001',
            contactPota: null,
            contactSota: 'G/LD-004',
            activationNumber: 'S-01',
          ),
        ),
      );
      await (await db.instance).close();
      restartedDb = AppDatabase(databasePath: sourcePath);
      restarted = true;
      final reopened = QsoRepository(restartedDb);
      final current = (await StationSessionRepository(
        restartedDb,
      ).list()).singleWhere((session) => session.endedAt == null);
      expect(current.id, summit.id);
      expect(current.parameters.activation?.number, 'S-01');
      expect(
        (await reopened.findQso(firstId))!.mapDetails.contactPota,
        'CA-0008',
      );
      expect((await reopened.stationRecordings(park.id)), hasLength(3));
      expect((await reopened.stationRecordings(summit.id)), hasLength(2));

      final export = await ExportService(
        reopened,
      ).exportAdif(const ExportFilter());
      final scoped = await ExportService(reopened).exportAdif(
        ExportFilter(
          status: LogStatus.confirmed,
          stationSessionId: park.id,
          includeExported: true,
        ),
      );
      expect(scoped.qsoIds, hasLength(3));
      expect(scoped.content, isNot(contains('SOTA_REF')));
      expect(export.content, contains('<MY_SIG_INFO:7>US-0005'));
      expect(export.content, contains('<MY_STATE:2>SD'));
      expect(export.content, contains('<SIG_INFO:7>CA-0008'));
      expect(export.content, contains('<MY_SOTA_REF:8>G/NP-001'));
      expect(export.content, contains('<SOTA_REF:8>G/LD-003'));
      expect(export.content, contains('<MODE:3>SSB <SUBMODE:3>USB'));
      expect(export.content, contains('<BAND:3>20m'));
      expect(export.content, contains('<STATION_CALLSIGN:8>N1TEST/P'));
      expect(
        toAdifRecord(first.copyWith(mapDetails: contact)),
        toAdifRecord(first),
      );
      final records = decodeAdif(utf8.encode(export.content));
      expect(records.map((record) => record.problem), everyElement(isNull));
      expect(
        (await reopened.previewAdif(records)).rows.map((row) => row.canImport),
        everyElement(isFalse),
      );
      final imported = QsoRepository(importedDb);
      final preview = await imported.previewAdif(records);
      expect(preview.rows.map((row) => row.canImport), everyElement(isTrue));
      expect(
        await imported.importAdif(
          preview,
          records.map((record) => record.number).toSet(),
        ),
        5,
      );
      expect(
        (await imported.previewAdif(records)).rows.map((row) => row.canImport),
        everyElement(isFalse),
      );
      expect(
        (await imported.listQsos()).map((record) => record.stationSessionId),
        everyElement(isNull),
      );

      final map = MapLogbook(await reopened.listQsos());
      expect(
        map.summarize(const MapFilter(activity: 'POTA')).logs,
        hasLength(3),
      );
      expect(
        map.summarize(const MapFilter(activity: 'SOTA')).logs,
        hasLength(2),
      );
      expect(
        map
            .summarize(
              MapFilter(
                activity: 'SOTA',
                period: MapPeriod.session,
                sessionId: park.id,
              ),
            )
            .logs,
        isEmpty,
      );
      final archive = File(p.join(directory.path, 'activity.qsobak'));
      await LocalBackupService(
        restartedDb,
        () async => directory,
      ).write(archive);
      final restore = LocalBackupService(restoredDb, () async => restoredDir);
      await restore.restore(
        await restore.inspect(archive),
        restoreSettings: false,
      );
      final restoredSessions = await StationSessionRepository(
        restoredDb,
      ).list();
      expect(restoredSessions, hasLength(2));
      expect(
        restoredSessions.every((session) => session.endedAt != null),
        isTrue,
      );
      final restored = QsoRepository(restoredDb);
      final original = (await reopened.findQso(firstId))!;
      expect(
        (await restored.findQso(firstId))!.mapDetails.toJson(),
        original.mapDetails.toJson(),
      );
      expect((await restored.findQso(firstId))!.status, LogStatus.confirmed);
      expect(
        (await restored.previewAdif(records)).rows.map((row) => row.canImport),
        everyElement(isFalse),
      );
    },
  );

  test('imports legacy POTA aliases and gives dedicated fields precedence', () {
    const record =
        '<CALL:6>N2TEST <QSO_DATE:8>20261214 <TIME_ON:6>090000 '
        '<BAND:3>20m <MODE:3>SSB <RST_SENT:2>59 <RST_RCVD:2>57 ';
    final parsed = decodeAdif(
      utf8.encode(
        '$record<MY_SIG:4>POTA <MY_SIG_INFO:7>US-0005 '
        '<SIG:4>POTA <SIG_INFO:7>CA-0008 <EOR>\n'
        '$record<MY_POTA_REF:7>US-0005 <POTA_REF:7>CA-0010 '
        '<SIG:4>POTA <SIG_INFO:7>CA-0008 <EOR>\n'
        '$record<SIG:4>WWFF <SIG_INFO:8>KFF-0008 <EOR>\n'
        '$record<MY_SIG_INFO:7>US-0005 <EOR>',
      ),
    );
    expect(parsed[0].qso!.mapDetails.pota, 'US-0005');
    expect(parsed[0].qso!.mapDetails.contactPota, 'CA-0008');
    expect(parsed[1].qso!.mapDetails.contactPota, 'CA-0010');
    expect(parsed[2].qso!.mapDetails.hasPota, isFalse);
    expect(parsed[3].qso!.mapDetails.pota, 'US-0005');
  });

  test('writes digital activity modes with their ADIF parent modes', () {
    final at = DateTime.utc(2026, 12, 14);
    final session = StationSession(
      id: 'digital-fixture',
      startedAt: at,
      parameters: const StationParameters(
        frequency: '14.074',
        activation: StationActivation(FieldProgram.pota, reference: 'US-0005'),
      ),
      allowCloud: false,
    );
    for (final (local, standard, submode) in [
      ('FT4', 'MFSK', 'FT4'),
      ('MFSK16', 'MFSK', 'MFSK16'),
      ('PSK31', 'PSK', 'PSK31'),
      ('DV', 'DIGITALVOICE', null),
      ('FT8', 'FT8', null),
    ]) {
      final log = _qso(session, at).copyWith(mode: QsoField(value: local));
      final decoded = decodeAdif(
        utf8.encode(toAdifRecord(log, includeMapDetails: true)),
      ).single.qso!;
      expect(decoded.mode.value, standard);
      expect(decoded.adifDetails?.submode, submode);
      expect(adifFingerprint(decoded), adifFingerprint(log));
    }
  });
}

QsoDraft _qso(StationSession station, DateTime at) => station
    .newContact(at, manual: true)
    .copyWith(
      callsign: const QsoField(value: 'N2TEST/P', reviewed: true),
      sentRst: const QsoField(value: '59', reviewed: true),
      receivedRst: const QsoField(value: '57', reviewed: true),
      status: LogStatus.confirmed,
    );
