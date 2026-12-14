import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qso_quick_recap.dart';

void main() {
  final time = DateTime(2026, 12, 14, 19, 30);

  test(
    'speaker tags preserve the operator perspective across stable lines',
    () {
      const other =
          '[对方] Worked N0OTHER. 7.160 MHz, LSB, sent 33, received 55.';
      expect(parseQuickRecap(other, defaultTime: time), isNull);
      final draft = parseQuickRecap(
        '[我方资料] Worked K1OWN, 3.750 MHz, sent 55.\n'
        '[待确认] 刚才和 BG4ABC，14.270 MHz，USB\n'
        '$other\n'
        '[我方] 我给五九，收五七',
        defaultTime: time,
      )!;
      expect(draft.callsign.value, 'BG4ABC');
      expect(draft.frequency.value, '14.270');
      expect(draft.mode.value, 'USB');
      expect(draft.sentRst.value, '59');
      expect(draft.receivedRst.value, '57');
    },
  );

  test('synthetic recap corpus reports field errors by category', () {
    final issues = <String>[];
    for (final (category, examples) in _corpus.entries.map(
      (e) => (e.key, e.value),
    )) {
      var unexpectedDrafts = 0;
      var missingDrafts = 0;
      final scores = <String, _FieldScore>{};
      for (final example in examples) {
        final draft = parseQuickRecap(
          example.text,
          defaultTime: time,
          ownCallsign: 'BA1OWN/P',
        );
        final expected = example.values;
        if (expected == null && draft != null) unexpectedDrafts++;
        if (expected != null && draft == null) missingDrafts++;
        if ((expected == null) != (draft == null)) {
          issues.add(
            '${example.text} → ${draft == null ? 'missing' : 'unexpected'} draft',
          );
        }
        final actual = _fields(draft);
        for (final (key, result) in actual.entries.map(
          (e) => (e.key, e.value),
        )) {
          final score = scores.putIfAbsent(key, _FieldScore.new);
          final want = expected?[key] ?? '';
          final got = result?.value ?? '';
          if (want.isNotEmpty) score.expected++;
          if (got.isEmpty && want.isNotEmpty) score.missing++;
          if (got.isNotEmpty && want.isEmpty) score.unexpected++;
          if (got.isNotEmpty && want.isNotEmpty && got != want) {
            score.incorrect++;
          }
          if (got != want) {
            issues.add('${example.text} → $key: expected "$want", got "$got"');
          }
          final needsSource = example.conflicts.contains(key);
          if (needsSource) score.conflicts++;
          if (needsSource &&
              (result == null ||
                  !result.needsReview ||
                  !(result.sourceText?.isNotEmpty ?? false))) {
            score.lostSources++;
            issues.add('${example.text} → $key: conflict source missing');
          }
        }
      }
      stdout.writeln(
        '$category: n=${examples.length}, unexpected drafts=$unexpectedDrafts, missing drafts=$missingDrafts',
      );
      for (final entry in scores.entries) {
        stdout.writeln('  ${entry.key}: ${entry.value}');
      }
    }
    expect(issues, isEmpty, reason: issues.join('\n'));
  });

  test('conflict retains both excerpts and blocks confirmation', () {
    final draft = parseQuickRecap(
      'Worked BG4ABC, 14.270 MHz, 14.275 MHz, 20m, USB, sent 59, received 57',
      defaultTime: time,
    )!;
    expect(draft.hasRequiredFields, isTrue);
    expect(draft.hasUnreviewedFields, isTrue);
    expect(draft.frequency.value, isEmpty);
    expect(
      draft.frequency.sourceText,
      allOf(contains('14.270 MHz'), contains('14.275 MHz')),
    );
    expect(
      draft
          .copyWith(
            frequency: draft.frequency.copyWith(
              value: '14.275',
              userEdited: true,
            ),
          )
          .hasUnreviewedFields,
      isFalse,
    );
  });

  test(
    'transcript recap preserves identity, retention, and reviewed values',
    () {
      const text = '刚才和 BG4ABC，14.270 MHz，USB，我给五九，收五七';
      final prior = parseQuickRecap(text, defaultTime: time)!.copyWith(
        id: 'recording-id',
        originalAudioDeleted: true,
        rawTranscript: text,
        dateTime: QsoField(
          value: time.subtract(const Duration(minutes: 5)),
          userEdited: true,
        ),
        frequency: const QsoField(value: '14.275', reviewed: true),
        receivedRst: const QsoField(value: '56', userEdited: true),
        qth: const QsoField(value: 'Manual QTH', userEdited: true),
        rig: const QsoField(value: 'Prior auto fill'),
        notes: const QsoField(value: 'Manual note', userEdited: true),
        errorMessage: 'structuring_failed',
      );
      final recap = parseQuickRecap(
        text,
        defaultTime: time,
        existingDraft: prior,
      )!;
      expect(recap.id, prior.id);
      expect(recap.dateTime, same(prior.dateTime));
      expect(recap.frequency, same(prior.frequency));
      expect(recap.receivedRst, same(prior.receivedRst));
      expect(recap.qth, same(prior.qth));
      expect(recap.notes, same(prior.notes));
      expect(recap.rig, isNull);
      expect(recap.rawTranscript, text);
      expect(recap.originalAudioDeleted, isTrue);
      expect(recap.audioPath, isNull);
      expect(recap.errorMessage, isNull);
      expect(recap.status, LogStatus.needsReview);
    },
  );
}

Map<String, QsoField<String>?> _fields(QsoDraft? draft) => {
  'call': draft?.callsign,
  'MHz': draft?.frequency,
  'band': draft?.band,
  'mode': draft?.mode,
  'sent': draft?.sentRst,
  'received': draft?.receivedRst,
  'QTH': draft?.qth,
  'rig': draft?.rig,
};

class _FieldScore {
  int expected = 0;
  int missing = 0;
  int unexpected = 0;
  int incorrect = 0;
  int conflicts = 0;
  int lostSources = 0;

  @override
  String toString() =>
      'expected=$expected, missing=$missing, unexpected=$unexpected, incorrect=$incorrect, conflict sources=${conflicts - lostSources}/$conflicts';
}

class _Example {
  const _Example(this.text, [this.values, this.conflicts = const {}]);

  final String text;
  final Map<String, String>? values;
  final Set<String> conflicts;
}

const _basic = {
  'call': 'BG4ABC',
  'MHz': '14.270',
  'mode': 'USB',
  'sent': '59',
  'received': '57',
};

// Original synthetic utterances with manually labelled fields and empty values.
const _corpus = <String, List<_Example>>{
  'Chinese numbers and order': [
    _Example('刚才和 BG4ABC，14.270 MHz，USB，我给五九，收五七', _basic),
    _Example('刚刚跟 BG4ABC，十四点二七零兆赫，USB，收五拐，我给五勾', _basic),
    _Example('刚和ＢＧ４ＡＢＣ，１４．２７０ＭＨｚ，ＵＳＢ，五九我发，五七我收到', _basic),
    _Example('刚才和 BG4ABC，频率 14.27，USB，我给五九收五七', _basic),
    _Example('通联 BG4ABC，四百三十点五兆赫，FM，发五九，接收五八', {
      'call': 'BG4ABC',
      'MHz': '430.500',
      'mode': 'FM',
      'sent': '59',
      'received': '58',
    }),
    _Example('对方是 BG4ABC，14.270MHz USB，收到五七，给对方五九', _basic),
    _Example('刚才和 BG4ABC 14.270MHz USB我给五九收五七', _basic),
  ],
  'Mixed, phonetic, and RST notation': [
    _Example('I worked BG4ABC, 14.270 MHz, USB, received 57, sent 59', _basic),
    _Example(
      '刚才和 Bravo Golf 四 Alfa Bravo Charlie，one four point two seven zero MHz，USB，sent five 九，收 five seven',
      _basic,
    ),
    _Example(
      'Worked Bravo Golf four alpha bravo charlie, 14270 kHz, USB, 59 sent, 57 received',
      _basic,
    ),
    _Example('Worked 9A1ZZ/P, 7.030 MHz, CW, TX 5NN, RX 559', {
      'call': '9A1ZZ/P',
      'MHz': '7.030',
      'mode': 'CW',
      'sent': '599',
      'received': '559',
    }),
    _Example('对方呼号是 B G 4 A B C，十四点二七兆赫兹，USB，QSL，发五九，收五七', _basic),
    _Example('BG4ABC, 0.01427 GHz, USB', {
      'call': 'BG4ABC',
      'MHz': '14.270',
      'mode': 'USB',
    }),
  ],
  'Station roles and missing fields': [
    _Example('我是 BA7ME，刚才和 BG4ABC，14.270 MHz，USB，他给我五七，我给他五九', _basic),
    _Example('Worked BG4ABC, my call is BA7ME, received 57', {
      'call': 'BG4ABC',
      'received': '57',
    }),
    _Example('BA1OWN，刚才跟 BG4ABC，14.270 MHz，USB，我给五九，收五七', _basic),
    _Example(
      'Worked BG4ABC, 14.270 MHz, USB, sent 59, received 57.\n[interruption] Worked BY6XYZ, FM, sent 33',
      _basic,
    ),
    _Example('刚才和 BG4ABC，14.270 MHz，USB，我给五九，插话：BY6XYZ 收三三', {
      'call': 'BG4ABC',
      'MHz': '14.270',
      'mode': 'USB',
      'sent': '59',
    }),
    _Example('通联 BG4ABC，对方 QTH：海边，我方设备：合成样机，对方设备：另一台，我方 QTH：家中', {
      'call': 'BG4ABC',
      'QTH': '海边',
      'rig': '合成样机',
    }),
    _Example(
      'Worked BG4ABC, other station’s QTH: Test city, my rig: Test radio',
      {'call': 'BG4ABC', 'QTH': 'Test city', 'rig': 'Test radio'},
    ),
    _Example('14.270 MHz, USB, received 57', {
      'MHz': '14.270',
      'mode': 'USB',
      'received': '57',
    }),
    _Example('通联 BG4ABC，五九和五七', {'call': 'BG4ABC'}),
    _Example('通联 BA7TMP，40m，LSB，我给五九，收五八', {
      'call': 'BA7TMP',
      'band': '40m',
      'mode': 'LSB',
      'sent': '59',
      'received': '58',
    }),
  ],
  'Repeat and conflicting evidence': [
    _Example(
      'Worked BG4ABC, 14.27 MHz, 14270 kHz, USB, sent 59, sent five nine, received 57',
      _basic,
    ),
    _Example('通联 BG4ABC，对方呼号 BG4ABD，14.270 MHz，USB，我给五九，收五七', {}, {
      'call',
      'MHz',
      'mode',
      'sent',
      'received',
    }),
    _Example('对方呼号 BG4ABC 还是 BG4ABD，14.270 MHz', {}, {'call', 'MHz'}),
    _Example(
      'Worked BG4ABC, 14.270 MHz, USB or LSB, sent 59, received 57, received 58',
      {'call': 'BG4ABC', 'MHz': '14.270', 'sent': '59'},
      {'mode', 'received'},
    ),
    _Example(
      'Worked BG4ABC, 14.270 MHz or 14.275 MHz, USB, sent 59, received 57',
      {'call': 'BG4ABC', 'mode': 'USB', 'sent': '59', 'received': '57'},
      {'MHz'},
    ),
    _Example(
      'Worked BG4ABC, my rig: Radio A, my rig: Radio B',
      {'call': 'BG4ABC'},
      {'rig'},
    ),
    _Example(
      'Worked BG4ABC, 14.270 or 14.275 MHz, USB, sent 59, received 57 or 58',
      {'call': 'BG4ABC', 'mode': 'USB', 'sent': '59'},
      {'MHz', 'received'},
    ),
    _Example(
      'Worked BG4ABC, 40m, 14.270 MHz, USB',
      {'call': 'BG4ABC', 'mode': 'USB'},
      {'band', 'MHz'},
    ),
  ],
  'Ordinary narrative and other negative samples': [
    _Example('刚才和 BG4ABC 一起散步，今天 57 岁，预算 59 元'),
    _Example('刚才和 BG4ABC，一起吃饭。'),
    _Example('刚才和 BG4ABC 和我一起散步。'),
    _Example('The USB cable is 59 cm. I paid 57 dollars.'),
    _Example('刚才没通联 BG4ABC，频率 14.270 MHz，USB'),
    _Example('My callsign is BA1OWN, 14.270 MHz, USB'),
    _Example('今天 14:27，计划和 BG4ABC 通联，收到五九元'),
    _Example('Updated firmware 14.270 on the BG4ABC demo board, USB'),
    _Example('[插话] BG4ABC，14.270 MHz，USB，我给五九，收五七'),
    _Example('BG4ABC'),
    _Example(''),
  ],
};
