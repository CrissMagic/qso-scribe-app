import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_geography.dart';
import 'package:qso_scribe_app/src/domain/qso_map.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/qso_map.dart';

void main() {
  test(
    'Maidenhead, distance, dateline and antipodes use recorded positions',
    () {
      const origin = GeoPoint(22.5431, 114.0579);
      expect(origin.grid, 'OL72');
      expect(const GeoPoint(35.6895, 139.6917).grid, 'PM95');
      final locator = QsoMapLocation.parse(' ko85 ')!;
      expect(locator.estimated, isTrue);
      expect(locator.point.latitude, 55.5);
      expect(locator.point.longitude, 37);
      expect(greatCircleKm(origin, locator.point).round(), 7154);
      for (final value in [
        '東京',
        'KO',
        'AA99ZZ',
        'NaN,3',
        '90.1,0',
        '0,180.1',
        '43',
      ]) {
        expect(QsoMapLocation.parse(value), isNull, reason: value);
      }
      expect(normalizeGrid(' pm95aa00 '), 'PM95AA00');
      expect(gridCenter('PM95AA00').grid, 'PM95');
      expect(const GeoPoint(90, 180).grid, 'AR09');
      expect(const GeoPoint(90, -180).grid, 'AR09');

      const from = GeoPoint(45, 179);
      const to = GeoPoint(45, -179);
      expect(greatCircleKm(from, to), closeTo(157.25, .02));
      final points = greatCirclePoints(from, to);
      expect(points.first, same(from));
      expect(points.last, same(to));
      for (var i = 1; i < points.length; i++) {
        expect(
          wrapLongitude(points[i].longitude - points[i - 1].longitude).abs(),
          lessThanOrEqualTo(2),
        );
      }
      const opposite = GeoPoint(-45, -1);
      expect(
        greatCircleKm(from, opposite),
        closeTo(math.pi * earthRadiusKm, .001),
      );
      final halfway = greatCirclePoints(from, opposite)[45];
      expect(
        greatCircleKm(from, halfway),
        closeTo(math.pi * earthRadiusKm / 2, .01),
      );
      expect(greatCircleKm(from, from), 0);
    },
  );

  test(
    'the approved session counts, global firsts and composed filters match',
    () {
      final book = MapLogbook(mapFixture());
      final summary = book.summarize(
        MapFilter(period: MapPeriod.session, sessionId: book.latestSession),
      );
      expect(book.contacts, hasLength(22));
      expect(summary.logs, hasLength(13));
      expect(summary.located, hasLength(11));
      expect(summary.unknown.single.call, 'VR2DEMO');
      expect(
        summary.stations.singleWhere((s) => s.call == 'JA1DEMO').logs,
        hasLength(2),
      );
      expect(summary.firstCalls.map((log) => log.call), [
        'JA1DEMO',
        'HL2DEMO',
        'DU3DEMO',
        'G4DEMO',
        'PU5DEMO',
      ]);
      expect(summary.grids, hasLength(11));
      expect(summary.newGrids, hasLength(5));
      expect(summary.entities, hasLength(12));
      expect(summary.busiest, (9, 6));
      expect(summary.farthest!.call, 'PU5DEMO');
      expect(summary.farthest!.distanceKm!.round(), 18038);
      expect(summary.farthest!.estimated, isFalse);
      expect(
        book
            .summarize(
              const MapFilter(
                activity: 'POTA',
                band: '20m',
                mode: 'FT8',
                device: 'IC-705',
                period: MapPeriod.session,
                sessionId: 'fixture-session',
              ),
            )
            .logs
            .map((log) => log.log.id),
        ['C04', 'C06'],
      );
      expect(
        book.summarize(const MapFilter(activity: 'SOTA', band: '40m')).logs,
        isEmpty,
      );
    },
  );

  test(
    'history is ordered by instant, grouping keeps moved and unknown stations distinct',
    () {
      final sources = mapFixture();
      final old = sources.first.copyWith(
        id: 'old',
        callsign: const QsoField(value: ' ja1demo '),
        dateTime: QsoField(value: DateTime.parse('2025-12-31T23:10:00Z')),
        mapDetails: const QsoMapDetails(
          contact: QsoMapLocation(
            locator: 'FN31',
            source: QsoLocationSource.adif,
          ),
        ),
      );
      final moved = old.copyWith(
        id: 'moved',
        dateTime: QsoField(value: DateTime.utc(2026, 1, 1, 2)),
        mapDetails: const QsoMapDetails(),
      );
      final book = MapLogbook([
        sources.first,
        moved,
        old,
        old.copyWith(
          id: 'earlier-draft',
          status: LogStatus.needsReview,
          dateTime: QsoField(value: DateTime.utc(2025)),
        ),
        sources[1].copyWith(status: LogStatus.exported),
      ], localize: (time) => time.toUtc().add(const Duration(hours: 8)));
      expect(book.contacts, hasLength(4));
      expect(book.contacts.first.log.id, 'old');
      expect(book.contacts.first.localTime.day, 1);
      expect(book.contacts.first.firstCall, isTrue);
      expect(book.contacts.first.distanceKm, isNull);
      final selection = book.summarize(
        MapFilter(
          period: MapPeriod.range,
          start: DateTime.utc(2025, 12, 31, 16),
          end: DateTime.utc(2026, 1, 1, 16),
        ),
      );
      expect(selection.logs, hasLength(2));
      expect(selection.busiest, (6, 1));
      expect(selection.located.single.location!.grid, 'FN31');
      expect(selection.unknown.single.call, 'JA1DEMO');
      expect(selection.firstCalls.single.log.id, 'old');
      expect(book.summarize(const MapFilter()).stations, hasLength(3));
    },
  );

  test(
    'ADIF preserves explicit map metadata and distinguishes references while retaining the QRZ payload',
    () {
      final row = mapFixture().first;
      final base = toAdifRecord(row);
      final enriched = base.replaceFirst(
        '<EOR>',
        '<LAT:11>N035 41.370 '
            '<LON:11>E139 41.502 <GRIDSQUARE:6>PM95AA <MY_GRIDSQUARE:4>OL72 '
            '<MY_POTA_REF:7>AA-0001 <MY_SOTA_REF:9>AB/CD-001 <DXCC:3>339 <EOR>',
      );
      final parsed = decodeAdif(utf8.encode(enriched)).single.qso!;
      expect(parsed.mapDetails.contact!.source, QsoLocationSource.adif);
      expect(
        parsed.mapDetails.contact!.point.latitude,
        closeTo(35.6895, .000001),
      );
      expect(parsed.mapDetails.contact!.grid, 'PM95');
      expect(parsed.mapDetails.origin!.estimated, isTrue);
      expect(parsed.mapDetails.dxcc, 339);
      final contact = MapContact(parsed, DateTime.now(), DateTime.now());
      expect(contact.activities, {'POTA', 'SOTA'});
      expect(contact.estimated, isTrue);
      expect(
        toAdifRecord(parsed),
        toAdifRecord(decodeAdif(utf8.encode(base)).single.qso!),
      );
      expect(
        adifFingerprint(parsed),
        isNot(adifFingerprint(decodeAdif(utf8.encode(base)).single.qso!)),
      );
      expect(
        adifFingerprint(parsed),
        adifFingerprint(
          decodeAdif(
            utf8.encode(enriched.replaceFirst('N035 41.370', 'N036 41.370')),
          ).single.qso!,
        ),
      );
      final roundTrip = decodeAdif(
        utf8.encode(toAdifRecord(parsed, includeMapDetails: true)),
      ).single.qso!;
      expect(roundTrip.mapDetails.toJson(), parsed.mapDetails.toJson());
      final invalid = enriched.replaceFirst('41.370', '61.370');
      final fallback = decodeAdif(utf8.encode(invalid)).single.qso!;
      expect(fallback.mapDetails.contact!.estimated, isTrue);
      expect(fallback.mapDetails.contact!.locator, 'PM95AA');
    },
  );

  test(
    'SQLite saves map details, keeps old rows unknown and restores map metadata from backup',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final directory = await Directory.systemTemp.createTemp('qso-map-test-');
      addTearDown(() => directory.delete(recursive: true));
      final source = AppDatabase(
        databasePath: '${directory.path}/source.sqlite',
      );
      final target = AppDatabase(
        databasePath: '${directory.path}/target.sqlite',
      );
      addTearDown(() async {
        await (await source.instance).close();
        await (await target.instance).close();
      });
      final repo = QsoRepository(source);
      final fixture = mapFixture().first;
      final base = toAdifRecord(fixture);
      final input = decodeAdif(
        utf8.encode(
          '$base\n'
          '${base.replaceFirst('JA1DEMO', 'HL2DEMO').replaceFirst('<EOR>', '<GRIDSQUARE:4>PM37 <DXCC:3>137 <EOR>')}',
        ),
      );
      final preview = await repo.previewAdif(input);
      expect(await repo.importAdif(preview, {1, 2}), 2);
      final logs = await repo.listQsos();
      expect(
        logs
            .singleWhere((log) => log.callsign.value == 'JA1DEMO')
            .mapDetails
            .isEmpty,
        isTrue,
      );
      final enriched = logs.singleWhere(
        (log) => log.callsign.value == 'HL2DEMO',
      );
      expect(enriched.mapDetails.contact!.grid, 'PM37');
      expect(enriched.mapDetails.dxcc, 137);
      final path = File('${directory.path}/fixture.qsobak');
      await LocalBackupService(source, () async => directory).write(path);
      final backup = LocalBackupService(target, () async => directory);
      await backup.restore(await backup.inspect(path), restoreSettings: false);
      final restored = (await QsoRepository(target).findQso(enriched.id!))!;
      expect(restored.mapDetails.toJson(), enriched.mapDetails.toJson());
    },
  );
}
