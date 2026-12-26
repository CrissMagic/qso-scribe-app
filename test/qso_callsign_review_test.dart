import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/data/app_database.dart';
import 'package:qso_scribe_app/src/data/qso_repository.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qso_callsign_review.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'unassigned replay takes speech inside the log and respects TX anchors',
    () {
      final draft =
          _draft([
            _turn('Out of this log', 100, 1100),
            _turn('Unclear report', 1250, 1600),
            _turn('[BLANK_AUDIO]', 1550, 1600),
            _turn('Crosses the TX gap', 1500, 2500),
            const TranscriptSegment(
              speaker: TranscriptSpeaker.localTransmit,
              text: '',
              isFinal: true,
              startOffset: Duration(seconds: 13),
              endOffset: Duration(seconds: 18),
              recordingAudioOffset: Duration(seconds: 2),
            ),
            _turn('Another report', 2500, 3200),
            _turn('No valid range', 3500, 3400),
          ]).copyWith(
            recordingRange: (startMs: 1200, endMs: 3600, durationMs: 4000),
          );
      expect(callsignReview(draft, ownCallsign: 'N1OWN').candidates, isEmpty);
      expect(callsignReviewSpeech(draft).map((source) => source.excerpt), [
        'Unclear report',
        'Another report',
      ]);
    },
  );

  test('only separated final speech ranks candidates with exact callsigns', () {
    final review = callsignReview(
      _draft([
        _turn('This is K2BCD', 0, 1500),
        _turn('This is K2BCE', 1750, 2500, id: 'result'),
        _turn('This is K2BCE. This is K2BCE', 1750, 2500, finalResult: false),
        _turn('This is K2BCE. This is K2BCE', 1750, 2500, id: 'result'),
        _turn('This is K2BCE', 2250, 3000),
        _turn('This is K2BCE', 2800, 3500),
        _turn('This is K2BCE', 3800, 4600, id: 'result'),
        _turn('This is Kilo Two Bravo Charlie Echo', 5000, 6000),
      ]),
      ownCallsign: 'N1OWN',
    );
    expect(review.needsSplit, isFalse);
    expect(review.candidates.map((c) => c.callsign), ['K2BCE', 'K2BCD']);
    expect(review.candidates.first.sources, [
      (
        excerpt: 'This is K2BCE',
        start: const Duration(milliseconds: 1750),
        end: const Duration(milliseconds: 2500),
      ),
      (
        excerpt: 'This is Kilo Two Bravo Charlie Echo',
        start: const Duration(seconds: 5),
        end: const Duration(seconds: 6),
      ),
    ]);
  });

  test('a split spelling plays both windows but counts as one support', () {
    final review = callsignReview(
      _draft([
        _turn('This is Kilo Two', 0, 500),
        _turn('Bravo Charlie Delta', 500, 1000),
        _turn('This is K2BCD', 750, 1100),
        _turn('This is K2BCD', 1400, 2000),
      ]),
      ownCallsign: 'N1OWN',
    );
    final sources = review.candidates.single.sources;
    expect(sources, hasLength(2));
    expect(sources.first.excerpt, 'This is Kilo Two\nBravo Charlie Delta');
    expect(sources.first.end, const Duration(seconds: 1));
  });

  test(
    'several untimed lines stay unweighted and alternatives stay separate',
    () {
      final review = callsignReview(
        _draft(const []).copyWith(
          rawTranscript:
              '[对方] This is K2BCD or K2BCE\n'
              '[对方] This is K2BCD\n[对方] This is K2BCE',
        ),
        ownCallsign: 'N1OWN',
      );
      expect(
        review.candidates.map((c) => c.callsign),
        unorderedEquals(['K2BCD', 'K2BCE']),
      );
      for (final candidate in review.candidates) {
        expect(candidate.sources.single.start, isNull);
      }
    },
  );

  test('only attributed counterpart speech qualifies on the radio lane', () {
    final review = callsignReview(
      _draft([
        _turn(
          'N1OWN this is K2BCD',
          0,
          1000,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _turn(
          'N1OWN this is K2BCD',
          1200,
          2200,
          speaker: TranscriptSpeaker.radioUncertain,
        ),
        _turn(
          'W3ABC this is W4DEF',
          2300,
          3300,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _turn(
          'Calling K9ZZZ',
          3400,
          4400,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _turn(
          'Third station W5QRS',
          4500,
          5500,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _turn(
          'N1OWN this is N1OWN/P',
          5600,
          6600,
          speaker: TranscriptSpeaker.channelReceive,
        ),
        _turn(
          'CQ DX W7ABC',
          6700,
          7700,
          speaker: TranscriptSpeaker.channelReceive,
        ),
      ]).copyWith(vrn76Audio: true),
      ownCallsign: 'N1OWN',
    );
    expect(review.candidates.single.callsign, 'K2BCD');
    expect(review.candidates.single.sources, hasLength(1));
  });

  test(
    'recognized station changes require a split and each range stays local',
    () {
      final draft = _draft([
        _turn('I worked K2BCD', 0, 1200, speaker: TranscriptSpeaker.self),
        _turn('73', 1500, 2200, speaker: TranscriptSpeaker.self),
        _turn(
          'Next station W4DEF',
          3000,
          4000,
          speaker: TranscriptSpeaker.self,
        ),
      ]);
      final uncut = callsignReview(draft, ownCallsign: 'N1OWN');
      expect(uncut.needsSplit, isTrue);
      expect(uncut.candidates, isEmpty);
      final first = callsignReview(
        draft.copyWith(
          recordingRange: (startMs: 0, endMs: 3000, durationMs: 4000),
        ),
        ownCallsign: 'N1OWN',
      );
      final second = callsignReview(
        draft.copyWith(
          recordingRange: (startMs: 3000, endMs: 4000, durationMs: 4000),
        ),
        ownCallsign: 'N1OWN',
      );
      expect(first.candidates.single.callsign, 'K2BCD');
      expect(second.candidates.single.callsign, 'W4DEF');
      expect(
        second.candidates.single.sources.single.start,
        const Duration(seconds: 3),
      );
    },
  );

  test('a voiced correction suppresses the withdrawn callsign', () {
    final review = callsignReview(
      _draft([
        _turn(
          'I worked K2BCD, correction K2BCE',
          0,
          1400,
          speaker: TranscriptSpeaker.self,
        ),
      ]),
      ownCallsign: 'N1OWN',
    );
    expect(review.candidates.single.callsign, 'K2BCE');
  });

  test(
    'a saved range cannot inherit untimed text from the whole recording',
    () {
      final draft = _draft(const []).copyWith(
        rawTranscript: '[对方] This is K2BCD',
        recordingRange: (startMs: 2000, endMs: 4000, durationMs: 4000),
      );
      expect(callsignReview(draft, ownCallsign: 'N1OWN').candidates, isEmpty);
    },
  );

  test(
    'local history yields only an earlier exact confirmed contact',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final root = await Directory.systemTemp.createTemp('callsign-history-');
      addTearDown(() => root.delete(recursive: true));
      final database = AppDatabase(databasePath: '${root.path}/test.db');
      final sqlite = await database.instance;
      addTearDown(sqlite.close);
      final repository = QsoRepository(database);

      Future<void> log(
        String id,
        int day,
        LogStatus status, {
        String call = 'K2BCD',
        String? audioPath,
      }) async {
        await repository.saveQso(
          _draft(const []).copyWith(
            id: id,
            dateTime: QsoField(value: DateTime.utc(2025, 1, day)),
            callsign: QsoField(value: call),
            status: status,
            audioPath: audioPath,
          ),
        );
      }

      await log('first', 1, LogStatus.confirmed);
      await log('last', 2, LogStatus.exported);
      await log('lookalike', 3, LogStatus.confirmed, call: 'K2BCE');
      await log('portable', 4, LogStatus.confirmed, call: 'K2BCD/P');
      await log('unconfirmed', 5, LogStatus.needsReview);
      await log(
        'same-recording',
        6,
        LogStatus.confirmed,
        audioPath: 'shared.wav',
      );
      await log('current', 7, LogStatus.confirmed);
      await log('same-time', 8, LogStatus.confirmed);
      await log('future', 9, LogStatus.confirmed);

      final date = await repository.latestCallsignContact(
        'k2bcd',
        before: DateTime.utc(2025, 1, 8),
        excludeId: 'current',
        excludeAudioPath: 'shared.wav',
      );
      expect(date, DateTime.utc(2025, 1, 2));
      expect(
        await repository.latestCallsignContact(
          'K2BCF',
          before: DateTime.utc(2025, 1, 8),
        ),
        isNull,
      );
    },
  );
}

QsoDraft _draft(List<TranscriptSegment> turns) => QsoDraft(
  callsign: const QsoField(value: ''),
  dateTime: const QsoField(value: null),
  band: const QsoField(value: '20m'),
  frequency: const QsoField(value: '14.250'),
  mode: const QsoField(value: 'SSB'),
  sentRst: const QsoField(value: '59'),
  receivedRst: const QsoField(value: '57'),
  status: LogStatus.needsReview,
  transcriptSegments: turns,
);

TranscriptSegment _turn(
  String text,
  int start,
  int end, {
  String? id,
  bool finalResult = true,
  TranscriptSpeaker speaker = TranscriptSpeaker.other,
}) => TranscriptSegment(
  id: id,
  speaker: speaker,
  text: text,
  isFinal: finalResult,
  startOffset: Duration(milliseconds: start),
  endOffset: Duration(milliseconds: end),
);
