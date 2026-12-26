import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/local_backup_service.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qso_segment_review.dart';
import 'package:qso_scribe_app/src/services/qso_transcript_evidence.dart';
import 'package:qso_scribe_app/src/services/wav_audio.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const own = 'K9ZZZ';
  final turns = [
    _turn('通联 Bravo Victor 两 Alfa Bravo Charlie，给你五勾', 200),
    _turn('我是 BV2ABC，你的 RST 是 five by seven，QTH 在台北，my rig is IC-7300', 1300),
    _turn('第三台 W1XYZ，我在纽约', 2400),
    _turn('QSL，73', 3500),
    _turn('Next station W1XYZ, I sent five six', 4600),
    _turn('This is W1XYZ, you are 58, my QTH is Boston', 5700),
  ];

  test('retains evidence and isolates directions and counterparties', () {
    final evidence = QsoTranscriptEvidence(turns, ownCallsign: own);
    expect(evidence.boundaries, {4: 'W1XYZ'});
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    final first = QsoTranscriptEvidence(
      turns.take(4).toList(),
      ownCallsign: own,
    );
    expect(first.field(QsoFieldKey.callsign).value, 'BV2ABC');
    expect(first.field(QsoFieldKey.sentRst).value, '59');
    expect(first.field(QsoFieldKey.receivedRst).value, '57');
    expect(first.field(QsoFieldKey.sentRst).sourceText, '给你五勾');
    expect(first.field(QsoFieldKey.qth).value, '台北');
    expect(first.field(QsoFieldKey.rig).value, 'IC-7300');
    expect(first.field(QsoFieldKey.rig).needsReview, isTrue);
  });

  test('contested calls and fields remain blank with verbatim evidence', () {
    final evidence = QsoTranscriptEvidence([
      _turn('Worked BV2ABC or BV2ABD, sent 59', 100),
      _turn('you are 57', 2000),
      _turn('我是 K9ZZZ，我的 QTH 是北京', 3000),
    ], ownCallsign: own);
    expect(evidence.field(QsoFieldKey.callsign).value, isEmpty);
    expect(evidence.field(QsoFieldKey.callsign).sourceText, contains('BV2ABD'));
    expect(
      evidence.field(QsoFieldKey.sentRst).sourceText,
      contains('you are 57'),
    );
    expect(evidence.field(QsoFieldKey.receivedRst).value, isEmpty);
    expect(evidence.field(QsoFieldKey.qth).sourceText, isNull);
    expect(evidence.boundaries, isEmpty);
  });

  test('unknown and overlapping timing cannot create inferred audio cuts', () {
    const path = 'fixture.wav';
    final first = turns.first.copyWith(endOffset: const Duration(seconds: 2));
    final overlap = [first, turns[1]];
    expect(
      RecordingSegmentReview([_draft(path, overlap)], 7500, own).cuts,
      isEmpty,
    );
    final untimed = [first, turns[1].copyWith(clearTiming: true)];
    expect(
      RecordingSegmentReview([_draft(path, untimed)], 7500, own).cuts,
      isEmpty,
    );
    expect(RecordingSegmentReview.audioWindow(untimed[1], 7500), isNull);
  });

  test('radio control evidence leaves the speech cut available', () {
    final audioTurns = turns.take(2).toList();
    for (final marker in const [
      TranscriptSegment(
        speaker: TranscriptSpeaker.localTransmit,
        text: '',
        isFinal: true,
        startOffset: Duration(seconds: 2),
        endOffset: Duration(seconds: 3),
      ),
      TranscriptSegment(
        speaker: TranscriptSpeaker.channelReceive,
        text: '',
        isFinal: true,
      ),
    ]) {
      final draft = _draft('fixture.wav', audioTurns).copyWith(
        id: 'radio-segment',
        vrn76Audio: true,
        transcriptSegments: [...audioTurns, marker],
      );
      final review = RecordingSegmentReview([draft], 7500, own);
      expect(review.cuts, {1: 1300}, reason: marker.speaker.name);
      final parts = review.buildSegments({1});
      expect(
        parts
            .expand((part) => part.transcriptSegments)
            .map((turn) => turn.speaker),
        contains(marker.speaker),
      );
      expect(RecordingSegmentReview.audioWindow(marker, 7500), isNull);
    }
  });

  test(
    'radio WAV ranges, playback order and evidence survive split, backup and merge',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final root = await Directory.systemTemp.createTemp('qso-radio-split-');
      addTearDown(() => root.delete(recursive: true));
      final audio = await Directory('${root.path}/audio').create();
      final wav = File('${audio.path}/radio.wav');
      final bytes = [
        ...wavHeader(dataLength: 96000, sampleRate: 16000, channels: 1),
        ...List.filled(32000, 12),
        ...List.filled(64000, 79),
      ];
      await wav.writeAsBytes(bytes);
      final database = AppDatabase(databasePath: '${root.path}/radio.sqlite');
      addTearDown((await database.instance).close);
      final repository = QsoRepository(database);
      const rx = TranscriptSpeaker.channelReceive;
      final speech = [
        _turn('This is K1ABC', 0).copyWith(id: 'rx-a', speaker: rx),
        _turn('This is N7NEW', 1000).copyWith(id: 'rx-b', speaker: rx),
        _turn(
          'Overlapping channel',
          2000,
        ).copyWith(id: 'mixed', speaker: TranscriptSpeaker.radioUncertain),
      ];
      const tx = TranscriptSegment(
        id: 'tx-event',
        speaker: TranscriptSpeaker.localTransmit,
        text: '',
        isFinal: true,
        startOffset: Duration(seconds: 4),
        endOffset: Duration(seconds: 9),
        recordingAudioOffset: Duration(seconds: 1),
      );
      const proof = TranscriptSegment(speaker: rx, text: '', isFinal: true);
      final id = await repository.saveQso(
        _draft(wav.path, speech).copyWith(
          vrn76Audio: true,
          transcriptSegments: [...speech, tx, proof],
        ),
      );
      final saved = (await repository.findQso(id))!;
      final split = RecordingSegmentReview([saved], 3000, own);
      expect(split.turns.map((turn) => turn.id), [
        'rx-a',
        'tx-event',
        'rx-b',
        'mixed',
      ]);
      expect(split.cuts[2], 1000);
      await repository.applyRecordingCuts(split, {2});
      final parts = await repository.recordingParts(saved);
      expect(parts.map((part) => part.recordingRange?.startMs), [0, 1000]);
      expect(
        parts.first.transcriptSegments
            .singleWhere((turn) => turn.isRadioTransmitMarker)
            .endOffset,
        const Duration(seconds: 9),
      );
      expect(
        parts.last.transcriptSegments.any((turn) => turn.isRadioTransmitMarker),
        isFalse,
      );
      expect(
        RecordingSegmentReview.audioWindow(
          parts.last.transcriptSegments.first,
          3000,
        ),
        (const Duration(seconds: 1), const Duration(seconds: 2)),
      );
      expect(parts.map((part) => part.callsign.value), everyElement(isEmpty));
      final archive = File('${root.path}/v5.qsobak');
      await LocalBackupService(database, () async => root).write(archive);
      final restored = AppDatabase(
        databasePath: '${root.path}/restored.sqlite',
      );
      addTearDown((await restored.instance).close);
      final backup = LocalBackupService(restored, () async => root);
      await backup.restore(
        await backup.inspect(archive),
        restoreSettings: false,
      );
      final reloaded = QsoRepository(restored);
      final reloadedParts = await reloaded.recordingParts(
        (await reloaded.findQso(id))!,
      );
      await reloaded.applyRecordingCuts(
        RecordingSegmentReview(reloadedParts, 3000, own),
        {},
      );
      final joined = (await reloaded.findQso(id))!;
      expect(
        joined.transcriptSegments
            .where((turn) => !turn.isRadioReceptionProof)
            .map((turn) => turn.id),
        ['rx-a', 'tx-event', 'rx-b', 'mixed'],
      );
      expect(
        joined.transcriptSegments.where((turn) => turn.isRadioReceptionProof),
        hasLength(1),
      );
      expect(await File(joined.audioPath!).readAsBytes(), bytes);
    },
  );

  test('split and merge are durable, atomic, and safe to retry', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final temporary = await Directory.systemTemp.createTemp('qso-segment-');
    addTearDown(() => temporary.delete(recursive: true));
    final audio = await Directory('${temporary.path}/audio').create();
    final file = File('${audio.path}/original.wav');
    final bytes = [
      ...wavHeader(dataLength: 240000, sampleRate: 16000, channels: 1),
      ...List.filled(240000, 0),
    ];
    await file.writeAsBytes(bytes);
    final database = AppDatabase(databasePath: '${temporary.path}/log.db');
    addTearDown((await database.instance).close);
    final repository = QsoRepository(database);
    final id = await repository.saveQso(_draft(file.path, turns));
    final untouchedId = await repository.saveQso(
      _draft('${temporary.path}/previous.wav', [turns.first]),
    );
    final original = (await repository.findQso(id))!;
    final plan = RecordingSegmentReview([original], 7500, own);
    expect(plan.cuts[4], 4600);
    await repository.applyRecordingCuts(plan, {4});
    await expectLater(
      repository.applyRecordingCuts(plan, {4}),
      throwsStateError,
    );

    final left = (await repository.findQso(id))!;
    final parts = await repository.recordingParts(left);
    final right = parts.last;
    expect(parts, hasLength(2));
    expect(await repository.listQsos(), hasLength(3));
    expect(parts.map((qso) => qso.callsign.value), ['BV2ABC', 'W1XYZ']);
    expect(right.recordedAt, original.recordedAt);
    expect(right.dateTime.value, isNull);
    expect(right.recordingRange?.startMs, 4600);
    expect(
      right.transcriptSegments.first.startOffset,
      const Duration(milliseconds: 4600),
    );
    expect(right.receivedRst.value, '58');
    expect(right.qth?.value, 'Boston');
    expect(right.rig, isNull);
    expect(parts.map((part) => part.audioPath).toSet(), {file.path});
    expect(await file.readAsBytes(), bytes);

    final backup = File('${temporary.path}/split.qsobak');
    await LocalBackupService(database, () async => temporary).write(backup);
    final restoredDatabase = AppDatabase(
      databasePath: '${temporary.path}/restored.db',
    );
    addTearDown((await restoredDatabase.instance).close);
    final restore = LocalBackupService(restoredDatabase, () async => temporary);
    final preview = await restore.inspect(backup);
    expect(preview.audioFiles, 1);
    await restore.restore(preview, restoreSettings: false);
    final restoredRepository = QsoRepository(restoredDatabase);
    final restored = await restoredRepository.recordingParts(
      (await restoredRepository.findQso(id))!,
    );
    expect(restored, hasLength(2));
    expect(restored.map((part) => part.audioPath).toSet(), hasLength(1));
    expect(restored.last.recordingRange, right.recordingRange);

    await repository.applyRecordingCuts(
      RecordingSegmentReview(parts, 7500, own),
      {},
    );
    final merged = (await repository.findQso(id))!;
    expect(merged.recordingRange, isNull);
    expect(merged.rawTranscript, original.rawTranscript);
    expect(merged.callsign.value, isEmpty);
    expect(merged.qth?.value, isEmpty);
    expect(merged.qth?.sourceText, contains('Boston'));
    expect(await repository.findQso(right.id!), isNull);
    expect(await repository.findQso(untouchedId), isNotNull);
    expect(await repository.listQsos(), hasLength(2));

    final beforeEdit = RecordingSegmentReview([merged], 7500, own);
    await repository.saveQso(
      merged.copyWith(
        callsign: const QsoField(
          value: 'BV2ABC',
          userEdited: true,
          reviewed: true,
        ),
      ),
    );
    await expectLater(
      repository.applyRecordingCuts(beforeEdit, {4}),
      throwsStateError,
    );
    final edited = (await repository.findQso(id))!;
    expect(RecordingSegmentReview([edited], 7500, own).cuts, isEmpty);
    expect(edited.callsign.value, 'BV2ABC');
    expect(await file.readAsBytes(), bytes);
  });

  test('recording review isolates QSO identity from WAV reuse', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final root = await Directory.systemTemp.createTemp('qso-part-ownership-');
    addTearDown(() => root.delete(recursive: true));
    final database = AppDatabase(databasePath: '${root.path}/log.db');
    addTearDown((await database.instance).close);
    final repository = QsoRepository(database);
    final original = File('${root.path}/recording.wav');
    final copy = File('${root.path}/copy.wav');
    final audio = [
      ...wavHeader(dataLength: 96000, sampleRate: 16000, channels: 1),
      ...List.filled(96000, 0),
    ];
    await original.writeAsBytes(audio);
    await copy.writeAsBytes(audio);
    final repeated = [
      _turn('Repeated speech', 100),
      _turn('Repeated speech', 1500),
    ];
    final unrelated = [
      _turn('Other transcript', 100),
      _turn('Other station', 1500),
    ];
    const session = 'same-session';
    Future<QsoDraft> save(
      String path,
      List<TranscriptSegment> turns, {
      RecordingRange? range,
    }) async {
      final id = await repository.saveQso(
        _draft(path, turns, sessionId: session).copyWith(recordingRange: range),
      );
      return (await repository.findQso(id))!;
    }

    final first = await save(original.path, repeated);
    final second = await save(original.path, unrelated);
    final copied = await save(copy.path, repeated);

    for (final draft in [first, second, copied]) {
      final loaded = (await repository.recordingParts(draft)).single;
      expect(loaded.id, draft.id);
      expect(loaded.rawTranscript, draft.rawTranscript);
      final review = RecordingSegmentReview([loaded], 3000, own);
      expect(review.cuts, {1: 1500});
      expect(
        review.turns.map((turn) => turn.text),
        draft.transcriptSegments.map((turn) => turn.text),
      );
      expect(review.turns.map((turn) => turn.startOffset?.inMilliseconds), [
        100,
        1500,
      ]);
    }

    await repository.applyRecordingCuts(
      RecordingSegmentReview([first], 3000, own),
      {1},
    );
    await repository.applyRecordingCuts(
      RecordingSegmentReview([second], 3000, own),
      {1},
    );
    final splitFirst = await repository.recordingParts(first);
    final splitSecond = await repository.recordingParts(second);
    expect(splitFirst.map((part) => part.recordingGroupId), [
      first.id,
      first.id,
    ]);
    expect(splitSecond.map((part) => part.recordingGroupId), [
      second.id,
      second.id,
    ]);
    expect(splitFirst.map((part) => part.rawTranscript), [
      'Repeated speech',
      'Repeated speech',
    ]);
    expect(splitSecond.map((part) => part.rawTranscript), [
      'Other transcript',
      'Other station',
    ]);
    expect(
      (await repository.recordingParts(splitFirst.last)).map((part) => part.id),
      splitFirst.map((part) => part.id),
    );

    await repository.applyRecordingCuts(
      RecordingSegmentReview(splitFirst, 3000, own),
      {},
    );
    final merged = (await repository.recordingParts(first)).single;
    expect(merged.rawTranscript, first.rawTranscript);
    expect(merged.recordingGroupId, isNull);
    expect(await repository.findQso(splitFirst.last.id!), isNull);
    expect(
      (await repository.recordingParts(
        second,
      )).map((part) => part.rawTranscript),
      ['Other transcript', 'Other station'],
    );
    expect(
      (await repository.recordingParts(copied)).single.rawTranscript,
      copied.rawTranscript,
    );

    final left = await save(
      copy.path,
      [repeated.first],
      range: (startMs: 0, endMs: 1500, durationMs: 3000),
    );
    final right = await save(
      copy.path,
      [repeated.last],
      range: (startMs: 1500, endMs: 3000, durationMs: 3000),
    );
    expect((await repository.recordingParts(right)).map((part) => part.id), [
      left.id,
      right.id,
    ]);
    await save(copy.path, [unrelated.last], range: right.recordingRange);
    final ambiguous = (await repository.recordingParts(right)).single;
    expect(ambiguous.id, right.id);
    expect(RecordingSegmentReview([ambiguous], 3000, own).cuts, isEmpty);
    expect(await copy.readAsBytes(), await original.readAsBytes());
  });

  test(
    'ADIF and interrupted N76 ranges survive migration, backup and rejoin',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final root = await Directory.systemTemp.createTemp(
        'qso-history-segments-',
      );
      addTearDown(() => root.delete(recursive: true));
      final audio = await Directory('${root.path}/audio').create();
      final file = File('${audio.path}/original.wav');
      final bytes = [
        ...wavHeader(dataLength: 240000, sampleRate: 16000, channels: 1),
        ...List.filled(240000, 0),
      ];
      await file.writeAsBytes(bytes);
      final path = '${root.path}/qso.db';
      final legacy = AppDatabase(databasePath: path);
      final legacyDb = await legacy.instance;
      final id = await QsoRepository(legacy).saveQso(
        _draft(
          file.path,
          turns,
        ).copyWith(vrn76Audio: true, recordingInterrupted: true),
      );
      final legacyRow = (await legacyDb.query('qso_logs')).single;
      for (final column in ['audio_ms', 'outcome', 'price_scope']) {
        await legacyDb.execute('ALTER TABLE token_usage DROP COLUMN $column');
      }
      await legacyDb.setVersion(14);
      await legacyDb.close();

      final db = AppDatabase(databasePath: path);
      final opened = await db.instance;
      addTearDown(opened.close);
      expect(await opened.getVersion(), AppDatabase.databaseVersion);
      expect((await opened.query('qso_logs')).single, legacyRow);
      final repo = QsoRepository(db);
      const adif =
          '<CALL:6>BV2ABC<QSO_DATE:8>20261217<TIME_ON:4>2305'
          '<BAND:3>20m<FREQ:6>14.250<MODE:3>SSB<SUBMODE:3>USB'
          '<RST_SENT:2>59<RST_RCVD:2>57<COMMENT:4>旧台备注<RIG:6>OLD-RX<EOR>';
      final records = decodeAdif(utf8.encode('$adif\n$adif'));
      final preview = await repo.previewAdif(records);
      expect(preview.rows.map((row) => row.canImport), [true, false]);
      expect(await repo.importAdif(preview, {1}), 1);
      final historical = (await repo.callsignHistory('BV2ABC')).single;

      final original = (await repo.findQso(id))!;
      await repo.applyRecordingCuts(
        RecordingSegmentReview([original], 7500, own),
        {4},
      );
      final parts = await repo.recordingParts(original);
      expect(parts.map((part) => part.audioPath).toSet(), {file.path});
      expect(parts.last.recordingRange?.startMs, 4600);
      for (final part in parts) {
        expect(part.vrn76Audio, isTrue);
        expect(part.recordingInterrupted, isTrue);
        expect(part.recordedAt, original.recordedAt);
      }
      expect(parts.last.receivedRst.value, isEmpty);
      expect(parts.last.rawTranscript, contains('you are 58'));
      expect(parts.map((part) => part.callsign.value), everyElement(isEmpty));
      final history = await repo.callsignHistory('BV2ABC', excludeId: id);
      expect(history.single.id, historical.id);
      expect(history.single.notes?.value, '旧台备注');
      expect((await repo.findQso(id))!.notes, isNull);
      expect(
        (await repo.previewAdif(records)).rows.every((row) => !row.canImport),
        isTrue,
      );

      final beforeFailure = await opened.query('qso_logs', orderBy: 'id');
      final attempted = decodeAdif(
        utf8.encode(
          [
            adif.replaceFirst('BV2ABC', 'N0PASS'),
            adif.replaceFirst('BV2ABC', 'N0FAIL'),
          ].join('\n'),
        ),
      );
      final attemptedPreview = await repo.previewAdif(attempted);
      await opened.execute('''
      CREATE TRIGGER reject_adif BEFORE INSERT ON qso_logs
      WHEN NEW.callsign = 'N0FAIL'
      BEGIN SELECT RAISE(ABORT, 'synthetic import failure'); END
    ''');
      await expectLater(
        repo.importAdif(attemptedPreview, {1, 2}),
        throwsA(isA<DatabaseException>()),
      );
      expect(await opened.query('qso_logs', orderBy: 'id'), beforeFailure);
      expect(await file.readAsBytes(), bytes);

      final archive = File('${root.path}/combined.qsobak');
      await LocalBackupService(db, () async => root).write(archive);
      final restoredDb = AppDatabase(databasePath: '${root.path}/restored.db');
      addTearDown((await restoredDb.instance).close);
      final restore = LocalBackupService(restoredDb, () async => root);
      final backup = await restore.inspect(archive);
      expect(backup.logs, 3);
      expect(backup.audioFiles, 1);
      expect((await restore.restore(backup, restoreSettings: false)).added, 3);
      final restored = QsoRepository(restoredDb);
      final restoredHistory = (await restored.callsignHistory('BV2ABC')).single;
      expect(
        restoredHistory.adifDetails?.sourceFingerprint,
        historical.adifDetails?.sourceFingerprint,
      );
      expect(restoredHistory.adifDetails?.minutePrecision, isTrue);
      expect(restoredHistory.adifDetails?.contactRig, 'OLD-RX');
      expect(
        (await restored.previewAdif(
          records,
        )).rows.every((row) => !row.canImport),
        isTrue,
      );

      final left = (await restored.findQso(id))!;
      final restoredParts = await restored.recordingParts(left);
      expect(
        restoredParts.every(
          (row) => row.vrn76Audio && row.recordingInterrupted,
        ),
        isTrue,
      );
      expect(restoredHistory.vrn76Audio, isFalse);
      expect(restoredParts.map((part) => part.audioPath).toSet(), {
        left.audioPath,
      });
      expect(
        restoredParts.map((part) => part.recordingRange),
        parts.map((part) => part.recordingRange),
      );
      expect(await File(left.audioPath!).readAsBytes(), bytes);
      final merge = RecordingSegmentReview(restoredParts, 7500, own);
      await restored.saveQso(
        left.copyWith(
          callsign: const QsoField(
            value: 'BV2ABC',
            reviewed: true,
            userEdited: true,
          ),
          band: const QsoField(value: '20m', reviewed: true),
          mode: const QsoField(value: 'USB', reviewed: true),
          sentRst: const QsoField(
            value: '59',
            reviewed: true,
            userEdited: true,
          ),
          receivedRst: const QsoField(
            value: '57',
            reviewed: true,
            userEdited: true,
          ),
          qth: left.qth?.copyWith(reviewed: true),
          rig: left.rig?.copyWith(reviewed: true),
          status: LogStatus.confirmed,
        ),
      );
      await expectLater(
        restored.applyRecordingCuts(merge, {}),
        throwsStateError,
      );
      final confirmed = (await restored.findQso(id))!;
      final protected = RecordingSegmentReview(
        await restored.recordingParts(confirmed),
        7500,
        own,
      );
      expect(protected.hasProtectedFields, isTrue);
      expect(protected.cuts, isEmpty);
      expect(confirmed.recordingRange, left.recordingRange);
      expect(confirmed.callsign.reviewed, isTrue);
      expect(
        (await restored.callsignHistory('BV2ABC', excludeId: id)).single.id,
        historical.id,
      );

      await repo.applyRecordingCuts(
        RecordingSegmentReview(parts, 7500, own),
        {},
      );
      expect((await repo.findQso(id))!.rawTranscript, original.rawTranscript);
      expect((await repo.findQso(id))!.recordingRange, isNull);
      expect((await repo.findQso(id))!.vrn76Audio, isTrue);
      expect((await repo.findQso(id))!.recordingInterrupted, isTrue);
      expect(await repo.listQsos(), hasLength(2));
      expect((await repo.callsignHistory('BV2ABC')).single.id, historical.id);
      expect(await file.readAsBytes(), bytes);
    },
  );
}

TranscriptSegment _turn(String text, int ms) => TranscriptSegment(
  speaker: TranscriptSpeaker.unknown,
  text: text,
  isFinal: true,
  startOffset: Duration(milliseconds: ms),
  endOffset: Duration(milliseconds: ms + 1000),
);

QsoDraft _draft(
  String path,
  List<TranscriptSegment> turns, {
  String? sessionId,
}) => QsoDraft(
  id: path.endsWith('fixture.wav') ? 'fixture' : null,
  callsign: const QsoField(value: ''),
  dateTime: QsoField(value: DateTime.utc(2026, 12, 18)),
  band: const QsoField(value: ''),
  frequency: const QsoField(value: ''),
  mode: const QsoField(value: ''),
  sentRst: const QsoField(value: ''),
  receivedRst: const QsoField(value: ''),
  status: LogStatus.needsReview,
  stationSessionId: sessionId,
  recordedAt: DateTime.utc(2026, 12, 18),
  audioPath: path,
  rawTranscript: turns.map((turn) => turn.text).join('\n'),
  transcriptSegments: turns,
  locallyTranscribed: true,
);
