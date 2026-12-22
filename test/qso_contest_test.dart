import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qsl_tracking_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/data/station_session_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/cabrillo.dart';
import 'package:qso_scribe_app/src/domain/qso_contest.dart';
import 'package:qso_scribe_app/src/domain/qso_qsl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const contest = WpxContest(
  year: 2026,
  callsign: 'N0TST',
  location: 'CO',
  power: ContestPower.low,
  assisted: false,
  categoryBand: '20m',
);
const parameters = StationParameters(frequency: '14.275', contest: contest);
final firstTime = DateTime.parse('2026-03-28T08:02:16+08:00');
final nextTime = firstTime.add(const Duration(minutes: 5));

QsoDraft contact(
  StationSession session, {
  required int sent,
  int received = 108,
  String call = 'ZZ1TST/P',
  String frequency = '14.275',
  String band = '',
  DateTime? time,
}) => session
    .newContact(time ?? firstTime, manual: true)
    .copyWith(
      callsign: QsoField(value: call, reviewed: true),
      frequency: QsoField(value: frequency, reviewed: true),
      band: QsoField(value: band, reviewed: true),
      sentRst: const QsoField(value: '57'),
      receivedRst: const QsoField(value: '59'),
      contestExchange: ContestExchange(sent: sent, received: received),
      status: LogStatus.confirmed,
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'Cabrillo round trip checks every column and retains duplicates and other bands',
    () async {
      final session = StationSession(
        id: 'sample',
        startedAt: firstTime,
        parameters: parameters,
        allowCloud: false,
      );
      final first = contact(session, sent: 1).copyWith(id: 'first');
      final sameBand = contact(
        session,
        sent: 2,
        received: 9,
        time: nextTime,
      ).copyWith(id: 'second');
      final otherBand = contact(
        session,
        sent: 3,
        received: 1241,
        frequency: '',
        band: '40m',
        time: nextTime,
      ).copyWith(id: 'third');
      final otherScene = StationSession(
        id: 'different-edition',
        startedAt: firstTime,
        parameters: parameters,
        allowCloud: false,
      );
      final outside = contact(otherScene, sent: 1).copyWith(id: 'outside');
      final records = [otherBand, sameBand, first];
      expect(wpxDuplicates(first, [...records, outside]), [sameBand]);
      expect(wpxDuplicateIds([...records, outside]), {'first', 'second'});
      final result = writeWpxCabrillo(session, records);
      final file = File('docs/fixtures/cq-wpx-ssb-2026-synthetic.log');
      // Git checkouts can normalize the sample line endings. The writer always emits CRLF.
      expect(result, '${(await file.readAsLines()).join('\r\n')}\r\n');
      final lines = ascii.decode(ascii.encode(result)).split('\r\n');
      expect(lines.first, 'START-OF-LOG: 3.0');
      expect(
        lines,
        containsAll([
          'CONTEST: CQ-WPX-SSB',
          'CATEGORY-OPERATOR: SINGLE-OP',
          'CATEGORY-ASSISTED: NON-ASSISTED',
          'CATEGORY-BAND: 20M',
          'CATEGORY-POWER: LOW',
          'CATEGORY-MODE: SSB',
          'CATEGORY-TRANSMITTER: ONE',
          'LOCATION: CO',
        ]),
      );
      expect(lines[lines.length - 2], 'END-OF-LOG:');
      final qsoLines = lines.where((line) => line.startsWith('QSO: ')).toList();
      List<String> columns(String row) => [
        for (final (start, end) in [
          (5, 10),
          (11, 13),
          (14, 24),
          (25, 29),
          (30, 43),
          (44, 47),
          (48, 54),
          (55, 68),
          (69, 72),
          (73, row.length),
        ])
          row.substring(start, end).trim(),
      ];
      expect(qsoLines.map(columns).toList(), [
        [
          '14275',
          'PH',
          '2026-03-28',
          '0002',
          'N0TST',
          '57',
          '001',
          'ZZ1TST/P',
          '59',
          '108',
        ],
        [
          '14275',
          'PH',
          '2026-03-28',
          '0007',
          'N0TST',
          '57',
          '002',
          'ZZ1TST/P',
          '59',
          '009',
        ],
        [
          '7000',
          'PH',
          '2026-03-28',
          '0007',
          'N0TST',
          '57',
          '003',
          'ZZ1TST/P',
          '59',
          '1241',
        ],
      ]);
      expect(qsoLines.every((row) => row.length < 81), isTrue);
      expect(
        () => writeWpxCabrillo(session, [first, outside]),
        throwsStateError,
      );
    },
  );

  test(
    'export blocks invalid UTC, exchange and radio data with field-level reasons',
    () {
      final session = StationSession(
        id: 'review',
        startedAt: firstTime,
        parameters: parameters,
        allowCloud: false,
      );
      final invalid =
          contact(
            session,
            sent: 4,
            frequency: '14.275',
            band: '40m',
            time: contest.endsAt,
          ).copyWith(
            receivedRst: const QsoField(value: '599'),
            mode: const QsoField(value: 'FM'),
            contestExchange: const ContestExchange(sent: 4),
            status: LogStatus.needsReview,
          );
      expect(wpxIssues(invalid, contest, checkReview: true), [
        CabrilloIssue.pendingReview,
        CabrilloIssue.dateTime,
        CabrilloIssue.frequency,
        CabrilloIssue.mode,
        CabrilloIssue.receivedReport,
        CabrilloIssue.receivedSerial,
      ]);
      expect(() => writeWpxCabrillo(session, [invalid]), throwsStateError);
      expect(parseContestSerial('000'), isNull);
      expect(parseContestSerial('001'), 1);
      expect(WpxContest.validLocation('GTA'), isTrue);
      expect(WpxContest.validLocation('XX'), isFalse);
    },
  );

  test(
    'serial assignments are transactional and survive deletion, restart and backup',
    () async {
      final root = await Directory.systemTemp.createTemp('qso-wpx');
      final origin = await Directory(p.join(root.path, 'origin')).create();
      final restore = await Directory(p.join(root.path, 'restore')).create();
      final path = p.join(origin.path, AppDatabase.databaseName);
      var source = AppDatabase(databasePath: path);
      final target = AppDatabase(
        databasePath: p.join(restore.path, AppDatabase.databaseName),
      );
      addTearDown(() async {
        await (await target.instance).close();
        await (await source.instance).close();
        await root.delete(recursive: true);
      });
      var repo = QsoRepository(source);
      var sessions = StationSessionRepository(source);
      final session = await sessions.start(parameters, allowCloud: true);
      expect(session.allowCloud, isFalse);
      expect(await repo.nextContestSerial(session.id), 1);
      expect(
        await repo.nextContestSerial(session.id),
        1,
      ); // Opening/cancelling a form.
      final drafts = await Future.wait([
        for (var i = 0; i < 2; i++)
          repo.saveQso(
            session
                .newContact(firstTime.add(Duration(minutes: i)))
                .copyWith(recordingStatus: RecordingStatus.capturing),
          ),
      ]);
      final first = (await repo.findQso(drafts.first))!;
      final second = (await repo.findQso(drafts.last))!;
      expect(first.contestExchange?.sent, 1);
      expect(second.contestExchange?.sent, 2);
      expect(second.contestExchange?.received, isNull);
      expect(second.receivedRst.value, isEmpty);
      expect(await repo.discardStationSegment(second), isTrue);
      expect(await repo.nextContestSerial(session.id), 3);

      final updated = first.copyWith(
        contestExchange: const ContestExchange(sent: 4, edited: true),
        clearRecordingStatus: true,
      );
      expect(await repo.replaceRecording(first, updated), isTrue);
      final snapshot = (await repo.findQso(first.id!))!;
      expect(await repo.replaceRecording(first, updated), isFalse);
      expect(snapshot.contestExchange?.sent, 4);
      expect(await repo.nextContestSerial(session.id), 5);
      await expectLater(
        repo.saveQso(contact(session, sent: 2)),
        throwsStateError,
      );
      final outcomes = await Future.wait([
        for (var i = 0; i < 2; i++)
          repo
              .saveQso(contact(session, sent: 5))
              .then(
                (id) => id,
                onError: (Object error) => error is StateError
                    ? error.message.toString()
                    : throw error,
              ),
      ]);
      expect(
        outcomes.where((item) => item == 'contest_serial_in_use'),
        hasLength(1),
      );
      await (await source.instance).close();
      source = AppDatabase(databasePath: path);
      repo = QsoRepository(source);
      sessions = StationSessionRepository(source);
      expect((await sessions.list()).single.id, session.id);
      expect(await repo.nextContestSerial(session.id), 6);
      final backup = File(p.join(root.path, 'contest.qsobak'));
      await LocalBackupService(source, () async => origin).write(backup);
      final importer = LocalBackupService(target, () async => restore);
      await importer.restore(
        await importer.inspect(backup),
        restoreSettings: false,
      );
      final restored = QsoRepository(target);
      expect(await restored.nextContestSerial(session.id), 6);
      expect((await restored.findQso(first.id!))!.contestExchange!.sent, 4);
      await expectLater(
        restored.saveQso(contact(session, sent: 1)),
        throwsStateError,
      );
      await expectLater(
        restored.saveQso(contact(session, sent: 2)),
        throwsStateError,
      );
      final nextSession = await StationSessionRepository(
        target,
      ).start(parameters, allowCloud: false);
      expect(await restored.nextContestSerial(nextSession.id), 1);
      expect(await restored.saveQso(contact(nextSession, sent: 1)), isNotEmpty);
    },
  );

  test(
    'upgrades v16 and keeps QSL status and the satellite extension',
    () async {
      final root = await Directory.systemTemp.createTemp('qso-v27');
      final path = p.join(root.path, AppDatabase.databaseName);
      final prior = AppDatabase(databasePath: path);
      final db = await prior.instance;
      await db.execute('DROP TABLE contest_serials');
      await db.setVersion(16);
      final ordinary = StationSession(
        id: 'ordinary',
        startedAt: firstTime,
        parameters: const StationParameters(),
        allowCloud: false,
      ).newContact(firstTime).copyWith(id: 'satellite');
      final repo = QsoRepository(prior);
      await repo.saveQso(ordinary);
      const tracking = (
        outgoing: QslOutgoing.sent,
        incoming: QslIncoming.pending,
      );
      expect(
        await QslTrackingRepository(
          prior,
        ).save('satellite', previous: emptyQslTracking, next: tracking),
        isTrue,
      );
      final row = (await db.query('qso_logs')).single;
      final metadata = jsonDecode(row['field_metadata'] as String) as Map;
      final satellite = {'name': 'SYNTH-SAT', 'uplink': '145.9'};
      metadata['satellite'] = satellite;
      await db.update('qso_logs', {'field_metadata': jsonEncode(metadata)});
      await db.close();
      final upgraded = AppDatabase(databasePath: path);
      addTearDown(() async {
        await (await upgraded.instance).close();
        await root.delete(recursive: true);
      });
      final upgradedRepo = QsoRepository(upgraded);
      expect(
        await (await upgraded.instance).getVersion(),
        AppDatabase.databaseVersion,
      );
      final saved = (await upgradedRepo.findQso('satellite'))!;
      expect(saved.contestExchange, isNull);
      await upgradedRepo.saveQso(
        saved.copyWith(notes: const QsoField(value: 'Synthetic')),
      );
      final current = (await (await upgraded.instance).query(
        'qso_logs',
      )).single;
      expect(
        (jsonDecode(current['field_metadata'] as String) as Map)['satellite'],
        satellite,
      );
      final station = await StationSessionRepository(
        upgraded,
      ).start(parameters, allowCloud: false);
      expect(await upgradedRepo.nextContestSerial(station.id), 1);
      expect(await QslTrackingRepository(upgraded).find('satellite'), tracking);
    },
  );
}
