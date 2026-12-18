import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/adif_import.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/export_service.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/logbook_upload_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qrz_upload.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<AdifRecord> _parse(String text) => decodeAdif(utf8.encode(text));

String _adi({
  String call = 'N0FIX/P',
  String date = '20261217',
  String time = '235959',
  String band = '20m',
  String freq = '14.250',
  String mode = 'SSB',
  String? submode = 'USB',
  String received = '57',
  String notes = 'fixture',
  String rig = 'RX-17',
}) {
  final fields = {
    'call': call,
    'qso_date': date,
    'time_on': time,
    if (band.isNotEmpty) 'band': band,
    if (freq.isNotEmpty) 'freq': freq,
    'mode': mode,
    'submode': ?submode,
    'rst_sent': '59',
    if (received.isNotEmpty) 'rst_rcvd': received,
    'comment': notes,
    'rig': rig,
    'my_rig': 'TX-42',
  };
  return '${fields.entries.map((e) => '<${e.key}:${e.value.length}>${e.value}').join()}<eor>';
}

void main() {
  test('reads UTC, both time precisions and multibyte ADI lengths', () {
    final unicode = _adi(time: '2359', notes: '测试🎙️ <EOR> 内容');
    const byteNote = '中文台';
    final bytes = _adi(notes: byteNote)
        .replaceFirst('<comment:${byteNote.length}>$byteNote', '')
        .replaceFirst('<eor>', '<comment:9:S>$byteNote<eor>');
    final rows = _parse(
      '\ufeffSynthetic export\n<adif_ver:5>3.1.7<eoh>\n$unicode\n$bytes\n${_adi(date: '20261218', time: '000000')}',
    );
    expect(rows.map((row) => row.problem), [null, null, null]);
    final minute = rows.first.qso!;
    expect(minute.dateTime.value, DateTime.utc(2026, 12, 17, 23, 59));
    expect(minute.adifDetails!.minutePrecision, isTrue);
    expect(minute.adifDetails!.submode, 'USB');
    expect(minute.adifDetails!.contactRig, 'RX-17');
    expect(minute.rig!.value, 'TX-42');
    expect(minute.notes!.value, '测试🎙️ <EOR> 内容');
    expect(rows[1].qso!.notes!.value, byteNote);
    expect(rows.last.qso!.dateTime.value, DateTime.utc(2026, 12, 18));
    final exported = toAdifRecord(minute);
    expect(exported, contains('<TIME_ON:4>2359'));
    expect(_parse(exported).single.qso!.notes!.value, minute.notes!.value);

    final legacy = _parse('$bytes\n${_adi(call: 'N0NEW')}');
    expect(legacy.map((row) => row.qso?.notes?.value), [byteNote, 'fixture']);
    expect(() => decodeAdif([0xff]), throwsFormatException);
  });

  test('previews malformed and incomplete rows without losing later QSOs', () {
    final records = _parse(
      [
        _adi(call: 'bad <x>'),
        _adi(date: '20260230'),
        _adi(time: '2460'),
        _adi(mode: 'USB <'),
        _adi(freq: 'NaN'),
        _adi(freq: '0'),
        _adi(band: '40m'),
        _adi(band: '20m', freq: '99'),
        _adi(band: 'twenty'),
        _adi(band: '', freq: ''),
        '<call:-2>N0FIX<eor>',
        _adi().replaceFirst('<eor>', '<call:5>N0FIX<eor>'),
        _adi(freq: '', received: ''),
        _adi(band: '', freq: '420.000'),
        _adi(band: '', freq: '47000.000'),
        _adi().replaceFirst('<eor>', ''),
      ].join('\n'),
    );
    expect(records.map((record) => record.problem), [
      AdifProblem.invalidCallsign,
      AdifProblem.invalidDate,
      AdifProblem.invalidTime,
      AdifProblem.invalidMode,
      AdifProblem.invalidFrequency,
      AdifProblem.invalidFrequency,
      AdifProblem.bandFrequencyMismatch,
      AdifProblem.bandFrequencyMismatch,
      AdifProblem.invalidBand,
      AdifProblem.missingBandOrFrequency,
      AdifProblem.malformedField,
      AdifProblem.repeatedField,
      null,
      null,
      null,
      AdifProblem.missingEndOfRecord,
    ]);
    expect(records[12].qso!.status, LogStatus.needsReview);
    expect(records[13].qso!.frequency.value, '420');
    expect(records[13].qso!.band.value, '70cm');
    expect(records[14].qso!.band.value, '6mm');
  });

  test(
    'deduplicates normalized exact rows and separates distinct contacts',
    () {
      final preview = compareAdifRecords(
        _parse(
          [
            _adi(),
            _adi(call: 'n0fix/p', band: '', freq: '014.25000'),
            _adi(time: '235958'),
            _adi(band: '40m', freq: '7.2'),
            _adi(mode: 'CW', submode: null),
            _adi(submode: 'LSB'),
            _adi(call: 'N0FIX'),
            _adi(time: '2359', notes: 'Minute precision'),
            _adi(freq: '14.251'),
          ].join('\n'),
        ),
        const [],
      );
      expect(preview.rows[1].canImport, isFalse);
      expect(preview.rows[1].matches.single.fileRow, 1);
      expect(
        preview.rows.sublist(2, 7).every((row) => row.matches.isEmpty),
        isTrue,
      );
      expect(preview.rows[7].matches.map((match) => match.fileRow), [1, 3]);
      expect(preview.rows[7].canImport, isTrue);
      expect(preview.rows[8].matches.first.fileRow, 1);
      expect(preview.rows[8].canImport, isTrue);
    },
  );

  group('SQLite import', () {
    late Directory root;
    late AppDatabase database;
    late QsoRepository logs;
    late Database db;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() async {
      root = await Directory.systemTemp.createTemp('adif-import-test');
      database = AppDatabase(databasePath: '${root.path}/app.sqlite');
      logs = QsoRepository(database);
      db = await database.instance;
    });
    tearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });

    test(
      'keeps originals, supports selective conflicts and reimport after edits',
      () async {
        final first = _parse(_adi()).single.qso!;
        final original = QsoDraft(
          id: 'existing',
          callsign: first.callsign,
          dateTime: first.dateTime,
          band: first.band,
          frequency: first.frequency,
          mode: const QsoField(value: 'USB'),
          sentRst: first.sentRst,
          receivedRst: first.receivedRst,
          status: LogStatus.exported,
          notes: const QsoField(value: 'Existing note'),
        );
        await logs.saveQso(original);
        final uploads = LogbookUploadRepository(database);
        final upload = await uploads.claimQrz(
          QrzUploadCandidate((await logs.findQso('existing'))!, null),
        );
        await uploads.finishQrz(
          upload.attempt!,
          accepted: true,
          remoteId: '42',
        );
        final originalRow = (await db.query('qso_logs')).single;
        final originalUpload = (await db.query('logbook_uploads')).single;
        final records = _parse(
          '${_adi()}${_adi()}${_adi(call: 'N0SKIP')}${_adi(time: '2359', received: '')}',
        );
        final preview = await logs.previewAdif(records);
        expect(await db.query('qso_logs'), [originalRow]);
        expect(preview.rows.first.matches.single.qso.id, 'existing');
        expect(preview.rows[1].canImport, isFalse);
        expect(preview.rows[2].matches, isEmpty);
        expect(await logs.importAdif(preview, {1, 4}), 2);
        final history = await logs.callsignHistory(
          ' n0fix/p ',
          excludeId: 'existing',
        );
        expect(history.single.notes!.value, 'fixture');
        expect(await logs.callsignHistory('N0FIX'), isEmpty);
        expect(await logs.callsignHistory('N0SKIP'), isEmpty);
        expect(await db.query('qso_logs', where: "id = 'existing'"), [
          originalRow,
        ]);
        expect(await db.query('logbook_uploads'), [originalUpload]);
        final repeat = await logs.previewAdif(records);
        expect(repeat.rows.map((row) => row.canImport), [
          false,
          false,
          true,
          false,
        ]);
        expect(await logs.importAdif(repeat, {}), 0);

        await logs.saveQso(
          history.single.copyWith(
            callsign: const QsoField(value: 'N0EDIT'),
            dateTime: QsoField(value: DateTime.utc(2026, 12, 18, 1)),
          ),
        );
        final afterEdit = await logs.previewAdif(records);
        expect(
          afterEdit.rows.first.matches.any((match) => match.identical),
          isTrue,
        );
      },
    );

    test(
      'revalidates stale previews and rolls back a mid-batch failure',
      () async {
        final records = _parse(
          '${_adi(call: 'N0FIRST')}${_adi(call: 'N0LATER')}',
        );
        final preview = await logs.previewAdif(records);
        await logs.saveQso(_parse(_adi(call: 'N0KEEP')).single.qso!);
        final original = (await db.query('qso_logs')).single;
        await db.execute('''
        CREATE TRIGGER reject_later BEFORE INSERT ON qso_logs
        WHEN NEW.callsign = 'N0LATER'
        BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END
      ''');
        await expectLater(
          logs.importAdif(preview, {1, 2}),
          throwsA(isA<DatabaseException>()),
        );
        expect(await db.query('qso_logs'), [original]);
        await db.execute('DROP TRIGGER reject_later');
        final alreadyImported = await logs.previewAdif([records.last]);
        await logs.importAdif(alreadyImported, {2});
        await expectLater(
          logs.importAdif(preview, {1, 2}),
          throwsA(isA<AdifPreviewChanged>()),
        );
        expect(
          (await logs.listQsos()).map((qso) => qso.callsign.value),
          unorderedEquals(['N0KEEP', 'N0LATER']),
        );
      },
    );

    test(
      'backup and ADIF export preserve precision, rig and import identity',
      () async {
        final records = _parse(_adi(time: '2359', notes: '合成资料'));
        final preview = await logs.previewAdif(records);
        await logs.importAdif(preview, {1});
        final export = await ExportService(
          logs,
        ).exportAdif(const ExportFilter());
        expect(export.content, contains('<SUBMODE:3>USB'));
        expect(export.content, contains('<TIME_ON:4>2359'));
        expect(export.confirmedQsoVersions, hasLength(1));
        expect(_parse(export.content).single.qso!.notes!.value, '合成资料');

        final archive = File('${root.path}/roundtrip.qsobak');
        await LocalBackupService(database, () async => root).write(archive);
        final destination = AppDatabase(
          databasePath: '${root.path}/restored.sqlite',
        );
        addTearDown(() async => (await destination.instance).close());
        final backup = LocalBackupService(destination, () async => root);
        await backup.restore(
          await backup.inspect(archive),
          restoreSettings: false,
        );
        final restored = QsoRepository(destination);
        final history = await restored.callsignHistory('N0FIX/P');
        expect(history.single.notes!.value, '合成资料');
        expect(history.single.adifDetails!.minutePrecision, isTrue);
        expect(history.single.adifDetails!.contactRig, 'RX-17');
        expect(
          (await restored.previewAdif(records)).rows.single.canImport,
          isFalse,
        );
      },
    );
  });
}
