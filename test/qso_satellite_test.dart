import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/adif_import.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/export_service.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qsl_tracking_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/station_session_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qrz_upload.dart';
import 'package:qso_scribe_app/src/domain/qso_activation.dart';
import 'package:qso_scribe_app/src/domain/qso_contest.dart';
import 'package:qso_scribe_app/src/domain/cabrillo.dart';
import 'package:qso_scribe_app/src/domain/qso_qsl.dart';
import 'package:qso_scribe_app/src/domain/qso_satellite.dart';
import 'package:qso_scribe_app/src/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _pass = SatelliteContact(
  name: 'TEST-SAT',
  uplink: SatelliteLink(frequency: '435.2500', mode: 'LSB'),
  downlink: SatelliteLink(frequency: '145.950', mode: 'USB'),
);
const _retuned = SatelliteContact(
  name: 'TEST-SAT',
  uplink: SatelliteLink(frequency: '435.250', mode: 'LSB'),
  downlink: SatelliteLink(frequency: '145.951', mode: 'CW'),
  edited: true,
);
const _ordinary = StationParameters(
  frequency: '14.250',
  mode: 'USB',
  location: 'OL72',
);
const _receiveOnly =
    '<CALL:6>N1TEST <QSO_DATE:8>20261218 <TIME_ON:4>1215 '
    '<PROP_MODE:3>SAT <SAT_NAME:8>TEST-SAT <SAT_MODE:3>U/V '
    '<FREQ_RX:7>145.950 <RST_SENT:2>59 <RST_RCVD:2>57 <EOR>';

List<AdifRecord> _decode(String value) => decodeAdif(utf8.encode(value));

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('receive-only ADIF never supplies transmit fields or a mode', () {
    final qso = _decode(_receiveOnly).single.qso!;
    expect(qso.hasRequiredFields, isTrue);
    expect(qso.frequency.value, isEmpty);
    expect(qso.band.value, isEmpty);
    expect(qso.mode.value, isEmpty);
    expect(qso.satellite?.downlink.effectiveBand, '2m');
    expect(qso.satellite?.downlink.mode, isEmpty);
    expect(qso.satellite?.bandCode, 'U/V');
    expect(qrzFieldBlock(qso), QrzUploadBlock.missingFields);
    final exported = toAdifRecord(qso);
    expect(exported, contains('<FREQ_RX:6>145.95'));
    expect(exported, isNot(contains('<FREQ:')));
    expect(exported, isNot(contains('<MODE:')));
    expect(
      adifFingerprint(_decode(exported).single.qso!),
      adifFingerprint(qso),
    );
  });

  test('external satellite flags and malformed receive data stay isolated', () {
    final legacy = _receiveOnly.replaceFirst('<PROP_MODE:3>SAT ', '');
    expect(_decode(legacy).single.qso!.satellite?.name, 'TEST-SAT');
    final conflicting = _receiveOnly.replaceFirst(
      '<FREQ_RX:7>',
      '<BAND_RX:4>70cm <FREQ_RX:7>',
    );
    final malformed = _receiveOnly.replaceFirst('145.950', '999E+99');
    final batch = _decode('$conflicting\n$malformed\n$_receiveOnly');
    expect(batch[0].problem, AdifProblem.bandFrequencyMismatch);
    expect(batch[1].problem, AdifProblem.invalidFrequency);
    expect(batch[2].qso?.satellite?.name, 'TEST-SAT');
    final terrestrial = _receiveOnly
        .replaceFirst('<PROP_MODE:3>SAT', '<PROP_MODE:3>TRP')
        .replaceFirst('<FREQ_RX:7>', '<FREQ:6>14.250 <MODE:2>FM <FREQ_RX:7>');
    expect(_decode(terrestrial).single.qso!.satellite, isNull);
  });

  test(
    'session defaults, local edits, restart, backup and export are isolated',
    () async {
      final root = await Directory.systemTemp.createTemp('qso-satellite-');
      final restoredDir = await Directory(
        p.join(root.path, 'restored'),
      ).create();
      final path = p.join(root.path, 'source.sqlite');
      var db = AppDatabase(databasePath: path);
      final restoredDb = AppDatabase(
        databasePath: p.join(restoredDir.path, 'restored.sqlite'),
      );
      addTearDown(() async {
        await (await db.instance).close();
        await (await restoredDb.instance).close();
        await root.delete(recursive: true);
      });
      final time = DateTime.utc(2026, 12, 18, 12);
      final sessions = StationSessionRepository(db, clock: () => time);
      final logs = QsoRepository(db);
      final session = await sessions.start(
        _ordinary.withScenario(satellite: _pass),
        allowCloud: false,
      );
      final first = _confirmed(session, time);
      expect(first.frequency.value, '435.2500');
      expect(first.band.value, '70cm');
      final withManualEdit = first.copyWith(satellite: _retuned);
      final evidence = mergeStructuredFields(
        withManualEdit,
        first.copyWith(
          clearSatellite: true,
          frequency: const QsoField(value: '145.999'),
          mode: const QsoField(value: 'FM'),
        ),
      );
      expect(evidence.frequency.value, '435.250');
      expect(evidence.satellite?.downlink.frequency, '145.951');
      expect(evidence.hasOperatorEdits, isTrue);
      final id = await logs.saveQso(evidence);
      final second = session.newContact(time, manual: true);
      expect(second.callsign.value, isEmpty);
      expect(second.satellite?.downlink.frequency, '145.950');
      expect(second.mapDetails.fieldProgram, isNull);
      final nextPreset = session.parameters.withScenario(satellite: _retuned);
      await sessions.updateParameters(session.id, nextPreset);
      await (await db.instance).close();

      db = AppDatabase(databasePath: path);
      final reopened = QsoRepository(db);
      final reopenedSessions = StationSessionRepository(db, clock: () => time);
      final resumed = (await reopenedSessions.list()).single;
      expect(resumed.parameters.satellite?.downlink.mode, 'CW');
      final saved = (await reopened.findQso(id))!;
      expect(saved.stationSessionId, resumed.id);
      expect(saved.satellite?.uplink.frequency, '435.250');
      expect(qrzFieldBlock(saved), isNull);
      await reopenedSessions.end(resumed.id);
      final pota = await reopenedSessions.start(
        resumed.parameters.withActivation(
          const StationActivation(FieldProgram.pota, reference: 'US-0005'),
        ),
        allowCloud: false,
      );
      final parkContact = _confirmed(pota, time);
      expect(parkContact.satellite, isNull);
      expect(parkContact.frequency.value, '14.250');
      expect(parkContact.mapDetails.pota, 'US-0005');
      await reopened.saveQso(parkContact);
      await reopenedSessions.end(pota.id);
      final sota = await reopenedSessions.start(
        pota.parameters.withActivation(
          const StationActivation(FieldProgram.sota, reference: 'G/LD-003'),
        ),
        allowCloud: false,
      );
      final summitContact = _confirmed(sota, time);
      expect(summitContact.mapDetails.sota, 'G/LD-003');
      expect(summitContact.mapDetails.pota, isNull);
      expect(summitContact.satellite, isNull);
      await reopened.saveQso(summitContact);
      await reopenedSessions.end(sota.id);
      final contest = await reopenedSessions.start(
        sota.parameters.withScenario(
          contest: const WpxContest(
            year: 2026,
            callsign: 'N9TEST',
            location: 'DX',
            power: ContestPower.low,
            assisted: false,
            categoryBand: '20m',
          ),
        ),
        allowCloud: true,
      );
      expect(contest.allowCloud, isFalse);
      final exchange = _confirmed(
        contest,
        DateTime.utc(2026, 3, 28),
      ).copyWith(contestExchange: const ContestExchange(sent: 1, received: 7));
      expect(exchange.satellite, isNull);
      expect(exchange.mapDetails.sota, isNull);
      expect(exchange.frequency.value, '14.250');
      expect(exchange.mode.value, 'SSB');
      final contestId = await reopened.saveQso(exchange);
      expect(await reopened.nextContestSerial(contest.id), 2);
      final contestRecord = (await reopened.findQso(contestId))!;
      final cabrillo = writeWpxCabrillo(contest, [contestRecord]);
      expect(cabrillo, contains('QSO: 14250 PH'));
      await reopenedSessions.end(contest.id);
      final general = await reopenedSessions.start(
        contest.parameters.withScenario(),
        allowCloud: false,
      );
      final generalContact = general.newContact(time);
      expect(generalContact.satellite, isNull);
      expect(generalContact.contestExchange, isNull);
      expect(generalContact.mapDetails.fieldProgram, isNull);
      expect(generalContact.mode.value, 'USB');

      final service = ExportService(reopened);
      final adif = await service.exportAdif(
        ExportFilter(stationSessionId: resumed.id),
      );
      const satelliteQsl = (
        outgoing: QslOutgoing.sent,
        incoming: QslIncoming.received,
      );
      const contestQsl = (
        outgoing: QslOutgoing.pending,
        incoming: QslIncoming.unmarked,
      );
      final tracking = QslTrackingRepository(db);
      expect(
        await tracking.save(id, previous: emptyQslTracking, next: satelliteQsl),
        isTrue,
      );
      expect(
        await tracking.save(
          contestId,
          previous: emptyQslTracking,
          next: contestQsl,
        ),
        isTrue,
      );
      expect(await reopened.nextContestSerial(contest.id), 2);
      expect(qrzFieldBlock((await reopened.findQso(id))!), isNull);
      expect(
        (await service.exportAdif(
          ExportFilter(stationSessionId: resumed.id),
        )).content,
        adif.content,
      );
      expect(adif.qsoIds, [id]);
      expect(
        adif.content,
        contains('<BAND:4>70cm <FREQ:7>435.250 <MODE:3>SSB <SUBMODE:3>LSB'),
      );
      expect(
        adif.content,
        contains(
          '<BAND_RX:2>2m <FREQ_RX:7>145.951 <APP_QSOSCRIBE_MODE_RX:2>CW',
        ),
      );
      final records = _decode(adif.content);
      expect(records.single.qso!.satellite?.downlink.mode, 'CW');
      expect(
        (await reopened.previewAdif(records)).rows.single.canImport,
        isFalse,
      );
      final variants = _decode(adif.content.replaceFirst('145.951', '145.952'));
      expect(
        compareAdifRecords(variants, [saved]).rows.single.canImport,
        isTrue,
      );
      final csv = await service.exportCsv(const ExportFilter());
      expect(csv.content, contains('UplinkFrequencyMHz,UplinkMode'));
      expect(csv.content, contains('DownlinkFrequencyMHz,DownlinkMode'));
      expect(
        csv.content,
        contains('"70cm","435.250","LSB","","2m","145.951","CW"'),
      );

      final archive = File(p.join(root.path, 'satellite.qsobak'));
      await LocalBackupService(db, () async => root).write(archive);
      final backup = LocalBackupService(restoredDb, () async => restoredDir);
      await backup.restore(
        await backup.inspect(archive),
        restoreSettings: false,
      );
      final restored = QsoRepository(restoredDb);
      final restoredTracking = QslTrackingRepository(restoredDb);
      expect(await restoredTracking.find(id), satelliteQsl);
      expect(await restoredTracking.find(contestId), contestQsl);
      expect((await restored.findQso(id))?.satellite?.downlink.mode, 'CW');
      expect((await restored.findQso(id))?.stationSessionId, resumed.id);
      expect((await restored.findQso(contestId))?.contestExchange?.received, 7);
      expect(
        writeWpxCabrillo(contest, [(await restored.findQso(contestId))!]),
        cabrillo,
      );
      expect(await restored.nextContestSerial(contest.id), 2);
      expect(
        (await restored.previewAdif(records)).rows.single.canImport,
        isFalse,
      );
      final received = _decode(_receiveOnly);
      final preview = await restored.previewAdif(received);
      expect(await restored.importAdif(preview, {1}), 1);
      final receiveOnlyLog = (await restored.listQsos()).singleWhere(
        (qso) => qso.satellite != null && qso.frequency.value.isEmpty,
      );
      expect(qrzFieldBlock(receiveOnlyLog), QrzUploadBlock.missingFields);
      expect(
        await restoredTracking.save(
          receiveOnlyLog.id!,
          previous: emptyQslTracking,
          next: satelliteQsl,
        ),
        isTrue,
      );
      expect(
        (await restored.previewAdif(received)).rows.single.canImport,
        isFalse,
      );
    },
  );
}

QsoDraft _confirmed(StationSession session, DateTime time) {
  return session
      .newContact(time, manual: true)
      .copyWith(
        callsign: const QsoField(value: 'N1TEST', reviewed: true),
        sentRst: const QsoField(value: '59', reviewed: true),
        receivedRst: const QsoField(value: '57', reviewed: true),
        status: LogStatus.confirmed,
      );
}
