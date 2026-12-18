import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/services/qso_segment_review.dart';
import 'package:qso_scribe_app/src/services/qso_transcript_evidence.dart';

const _fields = [
  QsoFieldKey.callsign,
  QsoFieldKey.sentRst,
  QsoFieldKey.receivedRst,
  QsoFieldKey.qth,
  QsoFieldKey.rig,
  QsoFieldKey.antenna,
  QsoFieldKey.power,
];
const _layers = {'clear', 'weak', 'overlap', 'mixed'};

void main() {
  test('evaluate labeled recording transcripts', () {
    const path = String.fromEnvironment(
      'QSO_EVAL_CASES',
      defaultValue: 'tool/fixtures/qso_segment_eval.json',
    );
    final fixture =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final cases = (fixture['cases'] as List).cast<Map<String, dynamic>>();
    final summaries = <(String, String), _Metrics>{};
    final ids = <String>{};
    for (final sample in cases) {
      final id = sample['id'] as String;
      final layer = sample['layer'] as String;
      expect(ids.add(id), isTrue, reason: 'duplicate sample $id');
      expect(_layers, contains(layer), reason: id);
      final own = sample['own'] as String;
      final history = (sample['history'] as List? ?? []).cast<String>().toSet();
      final inputs = (sample['inputs'] as Map<String, dynamic>);
      expect(inputs, contains('baseline'), reason: id);
      for (final MapEntry(key: variant, value: data) in inputs.entries) {
        final duration = data['durationMs'] as int?;
        final turns = [
          for (final turn in data['turns'] as List)
            TranscriptSegment(
              text: turn['text'] as String,
              speaker: TranscriptSpeaker.values.byName(
                turn['speaker'] as String? ?? 'unknown',
              ),
              isFinal: true,
              startOffset: _offset(turn['startMs']),
              endOffset: _offset(turn['endMs']),
            ),
        ];
        final labels = (data['contacts'] as List).cast<Map<String, dynamic>>();
        // Labels partition the field test independently of boundary errors.
        // With no contact annotation, any populated field is a false fill.
        final starts = labels.isEmpty
            ? [0]
            : labels.map((label) => label['turn'] as int).toList();
        expect(starts.first, 0, reason: id);
        expect(starts.last, lessThan(turns.length), reason: id);
        expect(starts.toSet().toList()..sort(), starts, reason: id);
        final expected = starts.skip(1).toSet();
        final plan = RecordingSegmentReview([_draft(turns)], duration, own);
        final proposed = plan.evidence.boundaries.keys
            .where(plan.cuts.containsKey)
            .toSet();
        final policies = variant == 'baseline'
            ? [
                'baseline',
                'repetition',
                'history',
                if (inputs.containsKey('denoised')) 'pairedBaseline',
              ]
            : [variant];
        for (final policy in policies) {
          final summary = summaries.putIfAbsent((layer, policy), _Metrics.new);
          summary.recordings++;
          summary.boundaries += expected.length;
          summary.missedCuts += expected.difference(proposed).length;
          summary.extraCuts += proposed.difference(expected).length;
          for (final (index, start) in starts.indexed) {
            final last = index + 1 == starts.length
                ? turns.length
                : starts[index + 1];
            final evidence = QsoTranscriptEvidence(
              turns.sublist(start, last),
              ownCallsign: own,
            );
            for (final key in _fields) {
              final label = labels.isEmpty
                  ? ''
                  : labels[index][key.name] as String? ?? '';
              final field = evidence.field(key);
              final value = key == QsoFieldKey.callsign && field.value.isEmpty
                  ? switch (policy) {
                      'repetition' => _repeatCandidate(evidence),
                      'history' => _historicalCandidate(evidence, history),
                      _ => '',
                    }
                  : field.value;
              summary.count(key, label, value);
            }
          }
        }
      }
    }
    final output = {
      'provenance': fixture['provenance'],
      'results': [
        for (final MapEntry(key: (layer, variant), :value) in summaries.entries)
          {'layer': layer, 'variant': variant, ...value.toJson()},
      ],
    };
    const outfile = String.fromEnvironment('QSO_EVAL_REPORT');
    final json = const JsonEncoder.withIndent('  ').convert(output);
    if (outfile.isNotEmpty) File(outfile).writeAsStringSync('$json\n');
    stdout.writeln(json);
  });
}

Duration? _offset(Object? value) =>
    value == null ? null : Duration(milliseconds: value as int);

String _repeatCandidate(QsoTranscriptEvidence evidence) {
  final counts = <String, Set<int>>{};
  for (final candidate in evidence.candidates(QsoFieldKey.callsign)) {
    if (candidate.explicit) {
      (counts[candidate.value] ??= {}).add(candidate.turn);
    }
  }
  final ordered = counts.entries.toList()
    ..sort((a, b) => b.value.length.compareTo(a.value.length));
  if (ordered.isEmpty ||
      ordered.first.value.length < 2 ||
      (ordered.length > 1 &&
          ordered[0].value.length == ordered[1].value.length)) {
    return '';
  }
  return ordered.first.key;
}

String _historicalCandidate(
  QsoTranscriptEvidence evidence,
  Set<String> history,
) {
  final observed = evidence
      .candidates(QsoFieldKey.callsign)
      .map((candidate) => candidate.value)
      .toSet()
      .intersection(history);
  return observed.length == 1 ? observed.single : '';
}

class _Metrics {
  var recordings = 0;
  var boundaries = 0;
  var missedCuts = 0;
  var extraCuts = 0;
  final _fields = <QsoFieldKey, _FieldMetrics>{};

  void count(QsoFieldKey key, String expected, String result) {
    final field = _fields.putIfAbsent(key, _FieldMetrics.new);
    if (expected.isNotEmpty) {
      field.labeled++;
      if (result == expected) field.exact++;
      if (result.isEmpty) field.missed++;
    }
    if (result.isNotEmpty && result != expected) field.falseFills++;
  }

  Map<String, Object?> toJson() => {
    'recordings': recordings,
    'expectedCuts': boundaries,
    'missedCuts': missedCuts,
    'extraCuts': extraCuts,
    'fields': {
      for (final MapEntry(:key, :value) in _fields.entries)
        key.name: {
          'labeled': value.labeled,
          'exact': value.exact,
          'exactRate': value.labeled == 0 ? null : value.exact / value.labeled,
          'missed': value.missed,
          'falseFills': value.falseFills,
        },
    },
  };
}

class _FieldMetrics {
  var labeled = 0;
  var exact = 0;
  var missed = 0;
  var falseFills = 0;
}

QsoDraft _draft(List<TranscriptSegment> turns) => QsoDraft(
  id: 'fixture',
  callsign: const QsoField(value: ''),
  dateTime: const QsoField(value: null),
  band: const QsoField(value: ''),
  frequency: const QsoField(value: ''),
  mode: const QsoField(value: ''),
  sentRst: const QsoField(value: ''),
  receivedRst: const QsoField(value: ''),
  status: LogStatus.needsReview,
  rawTranscript: turns.map((turn) => turn.text).join('\n'),
  transcriptSegments: turns,
);
