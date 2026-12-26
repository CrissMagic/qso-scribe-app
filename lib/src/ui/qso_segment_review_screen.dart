part of 'screens.dart';

typedef _SegmentReviewResult = ({
  bool changed,
  QsoTranscriptEvidence? evidence,
});

class _QsoSegmentReviewScreen extends ConsumerStatefulWidget {
  const _QsoSegmentReviewScreen({required this.draft, required this.editing});

  final QsoDraft draft;
  final bool editing;

  @override
  ConsumerState<_QsoSegmentReviewScreen> createState() =>
      _QsoSegmentReviewScreenState();
}

class _QsoSegmentReviewScreenState
    extends ConsumerState<_QsoSegmentReviewScreen> {
  RecordingSegmentReview? _review;
  var _selected = <int>{};
  int? _playing;
  bool _saving = false;
  bool _loadFailed = false;
  bool _failed = false;
  bool _playFailed = false;
  late final Future<void> Function() _stop;

  @override
  void initState() {
    super.initState();
    _stop = ref.read(audioPlaybackServiceProvider).stop;
    unawaited(_load());
  }

  Future<void> _load() async {
    final draft = widget.draft;
    final repository = ref.read(qsoRepositoryProvider);
    final own = ref.read(callsignProvider);
    try {
      final sources = await repository.recordingParts(draft);
      final current = sources
          .where((source) => source.id == draft.id)
          .firstOrNull;
      if (current == null || draft.updatedAt != current.updatedAt) {
        throw StateError('recording_changed');
      }
      final duration = draft.audioPath == null
          ? null
          : await measuredWavDurationMs(draft.audioPath!);
      if (!mounted) return;
      final review = RecordingSegmentReview(sources, duration, own);
      setState(() {
        _review = review;
        _selected = review.originalCuts.keys.toSet();
        _loadFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_stop().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final review = _review;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.segmentReviewTitle)),
        body: SafeArea(
          child: review == null
              ? Center(
                  child: _loadFailed
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(l10n.segmentReviewLoadError),
                            TextButton(
                              onPressed: _load,
                              child: Text(l10n.retry),
                            ),
                          ],
                        )
                      : const CircularProgressIndicator(),
                )
              : _buildReview(review),
        ),
      ),
    );
  }

  Widget _buildReview(RecordingSegmentReview review) {
    final l10n = context.l10n;
    final canEdit = widget.editing && review.cuts.isNotEmpty;
    final changed = !setEquals(_selected, review.originalCuts.keys.toSet());
    final suggestions = review.evidence.boundaries.keys
        .where(review.cuts.containsKey)
        .toSet();
    final active = review.sources.singleWhere(
      (draft) => draft.id == widget.draft.id,
    );
    final evidence = QsoTranscriptEvidence(
      recordingReviewTurns(active),
      ownCallsign: review.ownCallsign,
      radioAudio: active.vrn76Audio,
    );
    final fields = {
      for (final key in _reviewEvidenceKeys)
        if (evidence
            .candidates(key)
            .any(
              (item) => !_contactEvidenceKeys.contains(key) || item.explicit,
            ))
          key: evidence.field(key),
    };
    final callRoles = {
      for (final call in evidence.calls)
        if (call.role != QsoCallRole.counterparty) call,
    };
    final unassignedReports = {
      for (final report in evidence.candidates(QsoFieldKey.sentRst))
        if (!report.explicit) report,
    };
    final turnOffset = review.sources
        .takeWhile((source) => source.id != active.id)
        .expand(recordingReviewTurns)
        .length;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(AppLayout.gutter),
            itemCount: review.turns.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppLayout.groupGap,
                  children: [
                    Text(
                      canEdit
                          ? l10n.segmentReviewHelp
                          : review.hasProtectedFields || !widget.editing
                          ? l10n.segmentReviewProtected
                          : l10n.segmentReviewUntimed,
                    ),
                    if (canEdit && !suggestions.every(_selected.contains))
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () =>
                                  setState(() => _selected.addAll(suggestions)),
                        child: Text(l10n.segmentUseSuggestions),
                      ),
                    if (canEdit)
                      Text(l10n.segmentPartCount(_selected.length + 1)),
                    if (_playFailed) Text(l10n.audioPlaybackFailed),
                    if (fields.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: changed || _saving
                            ? null
                            : () => Navigator.of(
                                context,
                              ).pop((changed: false, evidence: evidence)),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: Text(l10n.segmentUseEvidence),
                      ),
                    if (fields.isNotEmpty ||
                        callRoles.isNotEmpty ||
                        unassignedReports.isNotEmpty)
                      ExpansionTile(
                        title: Text(l10n.segmentFieldEvidence),
                        children: [
                          for (final call in callRoles)
                            ListTile(
                              title: Text(call.value),
                              subtitle: Text(
                                [
                                  switch (call.role) {
                                    QsoCallRole.self => l10n.cockpitSelf,
                                    QsoCallRole.target =>
                                      l10n.segmentCallTarget,
                                    QsoCallRole.overheard =>
                                      l10n.segmentCallOverheard,
                                    QsoCallRole.thirdParty =>
                                      l10n.segmentCallThirdParty,
                                    _ => l10n.segmentUnassignedCall,
                                  },
                                  call.excerpt,
                                ].join('\n'),
                              ),
                              trailing: _candidatePlayback(review, [
                                turnOffset + call.turn,
                                if (call.continuationTurn
                                    case final continuation?)
                                  turnOffset + continuation,
                              ]),
                            ),
                          for (final report in unassignedReports)
                            ListTile(
                              title: Text(
                                '${l10n.segmentUnassignedReport} · ${report.value}',
                              ),
                              subtitle: Text(report.excerpt),
                              trailing: _candidatePlayback(review, [
                                turnOffset + report.turn,
                              ]),
                            ),
                          for (final MapEntry(:key, :value) in fields.entries)
                            ListTile(
                              title: Text(_evidenceLabel(key)),
                              subtitle: Text(
                                [
                                  if (value.value.isEmpty) ...[
                                    l10n.needsReview,
                                    evidence
                                        .candidates(key)
                                        .where(
                                          (item) =>
                                              !_contactEvidenceKeys.contains(
                                                key,
                                              ) ||
                                              item.explicit,
                                        )
                                        .map((item) => item.value)
                                        .toSet()
                                        .join(' / '),
                                  ] else
                                    value.value,
                                  ?value.sourceText,
                                ].join('\n'),
                              ),
                            ),
                        ],
                      ),
                  ],
                );
              }
              final turnIndex = index - 1;
              final turn = review.turns[turnIndex];
              final window = RecordingSegmentReview.audioWindow(
                turn,
                review.durationMs,
              );
              final suggestion = canEdit && review.cuts.containsKey(turnIndex)
                  ? review.evidence.boundaries[turnIndex]
                  : null;
              final speaker = switch (turn.speaker) {
                TranscriptSpeaker.self => l10n.cockpitSelf,
                TranscriptSpeaker.other => l10n.cockpitOther,
                TranscriptSpeaker.unknown => l10n.cockpitUnknownSpeaker,
                _ => _radioOrSpeakerLabel(context, turn),
              };
              return Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canEdit && review.cuts.containsKey(turnIndex))
                      CheckboxListTile(
                        value: _selected.contains(turnIndex),
                        onChanged: _saving
                            ? null
                            : (selected) => setState(() {
                                if (selected == true) {
                                  _selected.add(turnIndex);
                                } else {
                                  _selected.remove(turnIndex);
                                }
                              }),
                        title: Text(l10n.segmentSplitHere),
                      ),
                    if (suggestion != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(l10n.segmentSuggestedCall(suggestion)),
                      ),
                    ListTile(
                      title: Text(
                        turn.isRadioTransmitMarker
                            ? l10n.radioTransmitNoAudio
                            : turn.text,
                      ),
                      subtitle: Text(
                        window == null && !turn.isRadioTransmitMarker
                            ? speaker
                            : '$speaker · ${_formatSpeechTimeline(turn)}',
                      ),
                      trailing: window == null
                          ? null
                          : IconButton(
                              tooltip: _playing == turnIndex
                                  ? l10n.stopAudio
                                  : l10n.playAudio,
                              onPressed: _saving
                                  ? null
                                  : () => _play(turnIndex, window),
                              icon: Icon(
                                _playing == turnIndex
                                    ? Icons.stop
                                    : Icons.play_arrow,
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (canEdit)
          Padding(
            padding: const EdgeInsets.all(AppLayout.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_failed) Text(l10n.segmentReviewSaveError),
                FilledButton(
                  onPressed: changed && !_saving ? () => _apply(review) : null,
                  child: Text(
                    _saving ? l10n.processing : l10n.segmentApplyBoundaries,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget? _candidatePlayback(RecordingSegmentReview review, List<int> indexes) {
    final l10n = context.l10n;
    final buttons = [
      for (final index in indexes)
        if (RecordingSegmentReview.audioWindow(
              review.turns[index],
              review.durationMs,
            )
            case final window?)
          IconButton(
            tooltip: _playing == index
                ? l10n.stopAudio
                : '${l10n.playAudio} · ${_formatSpeechTimeline(review.turns[index])}',
            onPressed: _saving ? null : () => _play(index, window),
            icon: Icon(_playing == index ? Icons.stop : Icons.play_arrow),
          ),
    ];
    return buttons.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: buttons);
  }

  String _evidenceLabel(QsoFieldKey key) {
    final l10n = context.l10n;
    return switch (key) {
      QsoFieldKey.callsign => l10n.callsign,
      QsoFieldKey.sentRst => l10n.sentRst,
      QsoFieldKey.receivedRst => l10n.receivedRst,
      QsoFieldKey.qth => l10n.segmentOtherQth,
      QsoFieldKey.rig => l10n.segmentOtherRig,
      QsoFieldKey.antenna => l10n.segmentOtherAntenna,
      QsoFieldKey.power => l10n.segmentOtherPower,
      _ => throw ArgumentError.value(key),
    };
  }

  Future<void> _play(int index, (Duration, Duration) window) async {
    final wasPlaying = _playing == index;
    setState(() {
      _playing = wasPlaying ? null : index;
      _playFailed = false;
    });
    try {
      if (wasPlaying) {
        await _stop();
      } else {
        await ref
            .read(audioPlaybackServiceProvider)
            .play(
              widget.draft.audioPath!,
              startOffset: window.$1,
              endOffset: window.$2,
            );
      }
    } catch (_) {
      if (mounted) setState(() => _playFailed = true);
    } finally {
      if (mounted && _playing == index) setState(() => _playing = null);
    }
  }

  Future<void> _apply(RecordingSegmentReview review) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    final repository = ref.read(qsoRepositoryProvider);
    final log = ref.read(qsoLogProvider.notifier);
    try {
      await repository.applyRecordingCuts(review, _selected);
      await log.refresh();
      if (!mounted) return;
      if (widget.draft.stationSessionId case final id?) {
        ref.invalidate(stationRecordsProvider(id));
      }
      ref.invalidate(localDataSummaryProvider);
      setState(() => _saving = false);
      Navigator.of(context).pop((changed: true, evidence: null));
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }
}

const _reviewEvidenceKeys = [
  QsoFieldKey.callsign,
  QsoFieldKey.sentRst,
  QsoFieldKey.receivedRst,
  QsoFieldKey.qth,
  QsoFieldKey.rig,
  QsoFieldKey.antenna,
  QsoFieldKey.power,
];

const _contactEvidenceKeys = {
  QsoFieldKey.callsign,
  QsoFieldKey.sentRst,
  QsoFieldKey.receivedRst,
};
