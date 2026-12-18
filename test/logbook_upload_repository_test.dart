import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/logbook_upload_repository.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qrz_upload.dart';
import 'package:qso_scribe_app/src/services/qrz_batch_upload.dart';
import 'package:qso_scribe_app/src/services/qrz_logbook_upload_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory root;
  late AppDatabase database;
  late Database db;
  late QsoRepository logs;
  late LogbookUploadRepository uploads;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<void> open() async {
    database = AppDatabase(databasePath: '${root.path}/test.sqlite');
    db = await database.instance;
    logs = QsoRepository(database);
    uploads = LogbookUploadRepository(database);
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('qrz-batch-test');
    await open();
  });

  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<QrzUploadCandidate> candidate(String id) async => QrzUploadCandidate(
    (await logs.findQso(id))!,
    await uploads.findUpload(qsoId: id, logbook: ExternalLogbook.qrz),
  );

  Future<List<QrzBatchRow>> send(
    List<QrzUploadCandidate> preview,
    MockClient client, {
    bool Function()? shouldStop,
    void Function(QrzBatchRow)? onProgress,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final service = QrzLogbookUploadService(
      httpClient: client,
      endpoint: Uri.parse('http://127.0.0.1/qrz-fixture'),
      timeout: timeout,
    );
    addTearDown(service.close);
    final rows = <int, QrzBatchRow>{};
    await QrzBatchUpload(uploads, service).send(
      preview: preview,
      apiKey: 'fixture-key',
      shouldStop: shouldStop ?? () => false,
      onProgress: (index, row) {
        rows[index] = row;
        onProgress?.call(row);
      },
    );
    return rows.values.toList();
  }

  test(
    'partial batch persists success, rejection and unknown across reopen',
    () async {
      final original = [
        fixture('1').copyWith(power: const QsoField(value: '0.5W')),
        fixture('2').copyWith(power: const QsoField(value: '5')),
        fixture('3').copyWith(power: const QsoField(value: '200mW')),
      ];
      for (final qso in original) {
        await logs.saveQso(qso);
      }
      final preview = [for (final qso in original) await candidate(qso.id!)];
      final requests = <String>[];
      final never = Completer<http.Response>();
      final client = MockClient((request) async {
        expect(request.url.host, '127.0.0.1');
        expect(request.method, 'POST');
        expect(request.followRedirects, isFalse);
        expect(
          request.bodyFields.keys,
          unorderedEquals(['KEY', 'ACTION', 'ADIF']),
        );
        expect(request.bodyFields['ACTION'], 'INSERT');
        expect(request.bodyFields['KEY'], 'fixture-key');
        final adif = request.bodyFields['ADIF']!;
        requests.add(adif);
        if (adif.contains('N0FIX3')) return never.future;
        if (adif.contains('N0FIX2') && requests.length == 2) {
          return http.Response(
            'RESULT=FAIL&COUNT=0&REASON=PRIVATE-response-echo',
            200,
          );
        }
        return http.Response('RESULT=OK&COUNT=1&LOGIDS=101', 200);
      });

      final results = await send(
        preview,
        client,
        timeout: const Duration(milliseconds: 80),
      );
      expect(results.map((item) => item.candidate.sync?.status), [
        LogbookUploadStatus.succeeded,
        LogbookUploadStatus.failed,
        LogbookUploadStatus.pending,
      ]);
      expect(
        results
            .where((item) => item.canRetry)
            .map((item) => item.candidate.qso.id),
        ['2'],
      );
      expect(requests, preview.map((item) => toAdifRecord(item.qso)));
      expect(
        await db.query('logbook_uploads', columns: ['error_message']),
        everyElement({'error_message': null}),
      );
      final success = (await candidate('1')).sync!;

      await db.close();
      await open();
      expect((await candidate('3')).block, QrzUploadBlock.unknown);
      expect((await candidate('1')).sync!.uploadedAt, success.uploadedAt);
      final retry = await send([
        await candidate('1'),
        await candidate('2'),
        await candidate('3'),
      ], client);
      expect(requests.length, 4);
      expect(requests.last, contains('N0FIX2'));
      expect(retry[1].candidate.sync?.status, LogbookUploadStatus.succeeded);
      expect((await candidate('1')).sync!.id, success.id);
      for (final qso in original) {
        final saved = (await logs.findQso(qso.id!))!;
        expect(saved.power?.value, qso.power?.value);
        expect(saved.status, qso.status);
        expect(toAdifRecord(saved), toAdifRecord(qso));
      }

      await logs.saveQso(
        preview.first.qso.copyWith(notes: const QsoField(value: 'edited')),
      );
      final stale = await candidate('1');
      expect(stale.block, QrzUploadBlock.locallyModified);
      expect(stale.sync!.uploadedAt, success.uploadedAt);
      expect(stale.sync!.remoteId, success.remoteId);
      expect((await logs.findQso('1'))!.status, LogStatus.confirmed);
      never.complete(http.Response('RESULT=OK&COUNT=1&LOGID=102', 200));
      expect((await candidate('3')).block, QrzUploadBlock.unknown);
    },
  );

  test(
    'rejects changed, removed and newly ineligible preview snapshots',
    () async {
      for (final id in ['1', '2', '3']) {
        await logs.saveQso(fixture(id));
      }
      final preview = [
        for (final id in ['1', '2', '3']) await candidate(id),
      ];
      await logs.saveQso(
        preview.first.qso.copyWith(callsign: const QsoField(value: 'N0EDIT')),
      );
      await db.delete('qso_logs', where: 'id = ?', whereArgs: ['2']);
      await logs.saveQso(
        preview.last.qso.copyWith(status: LogStatus.needsReview),
      );
      final results = await send(
        preview,
        MockClient((_) async => fail('unexpected send')),
      );
      expect(results.map((row) => row.candidate.block), [
        QrzUploadBlock.changed,
        QrzUploadBlock.removed,
        QrzUploadBlock.needsConfirmation,
      ]);
      expect(await uploads.listUploads(ExternalLogbook.qrz), isEmpty);
    },
  );

  test(
    'only one claim wins and stale completion cannot overwrite a newer attempt',
    () async {
      await logs.saveQso(fixture('1'));
      final preview = await candidate('1');
      final claims = await Future.wait([
        uploads.claimQrz(preview),
        uploads.claimQrz(preview),
      ]);
      final attempts = claims.map((claim) => claim.attempt).nonNulls.toList();
      final first = attempts.single;
      expect((await candidate('1')).block, QrzUploadBlock.unknown);
      await uploads.finishQrz(first, accepted: false);
      expect((await uploads.claimQrz(preview)).attempt, isNull);
      final retry = (await uploads.claimQrz(await candidate('1'))).attempt!;
      await uploads.finishQrz(first, accepted: true, remoteId: '111');
      expect((await candidate('1')).sync!.id, retry.pending.id);
      expect((await candidate('1')).block, QrzUploadBlock.unknown);

      await logs.saveQso(
        preview.qso.copyWith(
          notes: const QsoField(value: 'changed while sending'),
        ),
      );
      final finished = await uploads.finishQrz(
        retry,
        accepted: true,
        remoteId: '222',
      );
      expect(finished!.status, LogbookUploadStatus.stale);
      expect(finished.remoteId, '222');
      expect(finished.uploadedAt, isNotNull);
      await uploads.finishQrz(retry, accepted: false);
      expect((await candidate('1')).sync!.status, LogbookUploadStatus.stale);
      expect((await candidate('1')).sync!.uploadedAt, finished.uploadedAt);
    },
  );

  test('stop after the active request leaves the next log unsent', () async {
    await logs.saveQso(fixture('1'));
    await logs.saveQso(fixture('2'));
    var stop = false;
    var requests = 0;
    final results = await send(
      [await candidate('1'), await candidate('2')],
      MockClient((_) async {
        requests++;
        expect((await candidate('1')).block, QrzUploadBlock.unknown);
        stop = true;
        return http.Response('RESULT=OK&LOGID=101&COUNT=1', 200);
      }),
      shouldStop: () => stop,
    );
    expect(requests, 1);
    expect(results.map((row) => row.progress), [
      QrzBatchProgress.finished,
      QrzBatchProgress.stopped,
    ]);
    expect((await candidate('1')).sync!.status, LogbookUploadStatus.succeeded);
    expect((await candidate('2')).sync, isNull);
  });

  test(
    'interrupted claims and legacy pending or duplicate entries stay blocked',
    () async {
      for (final id in ['1', '2', '3', '4']) {
        await logs.saveQso(fixture(id));
      }
      final interrupted = await uploads.claimQrz(await candidate('1'));
      expect(interrupted.attempt, isNotNull);
      for (final (id, status, error) in [
        ('2', 'pending', null),
        (
          '3',
          'failed',
          'QRZ rejected the QSO: Duplicate QSO with PRIVATE data',
        ),
        ('4', 'failed', 'QRZ rejected the QSO: Date out of range'),
      ]) {
        const timestamp = '2026-01-01T00:00:00.000Z';
        await db.insert('logbook_uploads', {
          'id': '$id-qrz',
          'qso_id': id,
          'logbook': 'qrz',
          'status': status,
          'error_message': error,
          'updated_at': timestamp,
          'created_at': timestamp,
        });
      }
      await db.close();
      await open();
      for (final id in ['1', '2', '3']) {
        expect((await candidate(id)).block, QrzUploadBlock.unknown);
        expect((await uploads.claimQrz(await candidate(id))).attempt, isNull);
      }
      expect((await uploads.claimQrz(await candidate('4'))).attempt, isNotNull);
    },
  );

  test(
    'ADIF import and shared recording stay intact and only ADIF leaves the app',
    () async {
      const adi =
          '<CALL:6>N0IMP1<QSO_DATE:8>20261217<TIME_ON:4>1215'
          '<BAND:3>20m<FREQ:6>14.074<MODE:4>MFSK<SUBMODE:3>FT8'
          '<RST_SENT:3>-09<RST_RCVD:3>-13<EOR>'
          '<CALL:6>N0IMP2<QSO_DATE:8>20261217<TIME_ON:4>1220'
          '<BAND:3>20m<MODE:3>SSB<EOR>';
      final import = await logs.previewAdif(decodeAdif(utf8.encode(adi)));
      expect(await logs.importAdif(import, {1, 2}), 2);
      for (final (number, id) in ['1', '2'].indexed) {
        await logs.saveQso(
          fixture(id).copyWith(
            audioPath: 'PRIVATE-shared.wav',
            rawTranscript: 'PRIVATE-transcript',
            recordingRange: (
              startMs: number * 100,
              endMs: (number + 1) * 100,
              durationMs: 200,
            ),
          ),
        );
      }
      final before = await db.query('qso_logs');
      final all = await logs.listQsos();
      final data = <String>[];
      final rows = await send(
        [for (final qso in all) await candidate(qso.id!)],
        MockClient((request) async {
          final adif = request.bodyFields['ADIF']!;
          expect(adif, isNot(contains('PRIVATE')));
          data.add(adif);
          return http.Response('RESULT=OK&LOGID=101&COUNT=1', 200);
        }),
      );
      expect(data.length, 3);
      expect(
        data.singleWhere((adif) => adif.contains('N0IMP1')),
        contains('<TIME_ON:4>1215'),
      );
      expect(
        data.singleWhere((adif) => adif.contains('N0IMP1')),
        contains('<SUBMODE:3>FT8'),
      );
      expect(
        rows
            .singleWhere((row) => row.candidate.qso.callsign.value == 'N0IMP2')
            .candidate
            .block,
        QrzUploadBlock.needsConfirmation,
      );
      expect(await db.query('qso_logs'), before);
      expect((await logs.findQso('1'))!.recordingRange!.endMs, 100);
      expect((await logs.findQso('2'))!.recordingRange!.startMs, 100);
    },
  );

  test(
    'old confirmed log without required fields, FMO and unreviewed fields are blocked',
    () async {
      await logs.saveQso(fixture('1'));
      await db.update(
        'qso_logs',
        {'sent_rst': ''},
        where: 'id = ?',
        whereArgs: ['1'],
      );
      expect((await candidate('1')).block, QrzUploadBlock.missingFields);
      expect(
        QrzUploadCandidate(
          fixture('1').copyWith(fmoRelayUid: 'fixture'),
          null,
        ).block,
        QrzUploadBlock.fmo,
      );
      expect(
        QrzUploadCandidate(
          fixture('1').copyWith(
            callsign: const QsoField(value: 'N0TEST', confidence: 0.3),
          ),
          null,
        ).block,
        QrzUploadBlock.unreviewedFields,
      );
    },
  );

  for (final (body, code, expected) in [
    ('RESULT=AUTH', 200, LogbookUploadStatus.failed),
    (
      'RESULT=FAIL&REASON=Duplicate+QSO&COUNT=0',
      200,
      LogbookUploadStatus.pending,
    ),
    ('RESULT=OK&COUNT=0&LOGID=123', 200, LogbookUploadStatus.pending),
    ('RESULT=OK&COUNT=1&LOGID=private', 200, LogbookUploadStatus.pending),
    ('RESULT=FAIL&REASON=fixture&RESULT=OK', 200, LogbookUploadStatus.pending),
    ('RESULT=FAIL', 503, LogbookUploadStatus.pending),
    ('RESULT=OK&COUNT=1&LOGID=123', 302, LogbookUploadStatus.pending),
  ]) {
    test(
      'classifies ${body.split('&').first} / $code as ${expected.name}',
      () async {
        await logs.saveQso(fixture('1'));
        await send([
          await candidate('1'),
        ], MockClient((_) async => http.Response(body, code)));
        expect((await candidate('1')).sync!.status, expected);
      },
    );
  }
}

QsoDraft fixture(String id) => QsoDraft(
  id: id,
  callsign: QsoField(value: 'N0FIX$id'),
  dateTime: QsoField(value: DateTime.utc(2026, 12, 17, 9, int.parse(id))),
  band: const QsoField(value: '20m'),
  frequency: const QsoField(value: '14.250'),
  mode: const QsoField(value: 'SSB'),
  sentRst: const QsoField(value: '59'),
  receivedRst: const QsoField(value: '57'),
  status: LogStatus.confirmed,
);
