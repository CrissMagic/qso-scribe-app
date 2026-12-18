import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
    _turn(
      '我是 BV2ABC，你的 RST 是 five by seven，QTH 在台北，my rig is IC-7300',
      1300,
    ),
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
}

TranscriptSegment _turn(String text, int ms) => TranscriptSegment(
  speaker: TranscriptSpeaker.unknown,
  text: text,
  isFinal: true,
  startOffset: Duration(milliseconds: ms),
  endOffset: Duration(milliseconds: ms + 1000),
);

QsoDraft _draft(String path, List<TranscriptSegment> turns) => QsoDraft(
  id: path.endsWith('fixture.wav') ? 'fixture' : null,
  callsign: const QsoField(value: ''),
  dateTime: QsoField(value: DateTime.utc(2026, 12, 18)),
  band: const QsoField(value: ''),
  frequency: const QsoField(value: ''),
  mode: const QsoField(value: ''),
  sentRst: const QsoField(value: ''),
  receivedRst: const QsoField(value: ''),
  status: LogStatus.needsReview,
  recordedAt: DateTime.utc(2026, 12, 18),
  audioPath: path,
  rawTranscript: turns.map((turn) => turn.text).join('\n'),
  transcriptSegments: turns,
  locallyTranscribed: true,
);
