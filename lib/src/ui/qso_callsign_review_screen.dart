part of 'screens.dart';

class _QsoCallsignReviewScreen extends ConsumerStatefulWidget {
  const _QsoCallsignReviewScreen({required this.draft, this.contestCallsign});

  final QsoDraft draft;
  final String? contestCallsign;

  @override
  ConsumerState<_QsoCallsignReviewScreen> createState() =>
      _QsoCallsignReviewScreenState();
}

class _QsoCallsignReviewScreenState
    extends ConsumerState<_QsoCallsignReviewScreen> {
  late final _review = callsignReview(
    widget.draft,
    ownCallsign: ref.read(callsignProvider),
    ownIdentities: callsignIdentities(widget.contestCallsign ?? ''),
  );
  late final Future<Map<String, DateTime>> _history = _loadHistory();
  late final _playback = _ReviewClipPlayback(
    ref.read(audioPlaybackServiceProvider),
  );
  late final _fallbackTurns = callsignReviewSpeech(widget.draft);
  Duration? _recordedDuration;

  @override
  void initState() {
    super.initState();
    if (widget.draft.audioPath case final path?) {
      unawaited(_measureDuration(path));
    }
  }

  Future<void> _measureDuration(String path) async {
    final lengthMs = await measuredWavDurationMs(path);
    if (mounted && lengthMs != null) {
      setState(() => _recordedDuration = Duration(milliseconds: lengthMs));
    }
  }

  Future<Map<String, DateTime>> _loadHistory() async {
    if (_review.candidates.isEmpty) return const {};
    final draft = widget.draft;
    final before = draft.recordedAt ?? draft.dateTime.value ?? DateTime.now();
    final repository = ref.read(qsoRepositoryProvider);
    final results = await Future.wait(
      _review.candidates.map((candidate) async {
        final last = await repository.latestCallsignContact(
          candidate.callsign,
          before: before,
          excludeId: draft.id,
          excludeAudioPath: draft.audioPath,
        );
        return (candidate.callsign, last);
      }),
    );
    return {for (final (call, date) in results) call: ?date};
  }

  @override
  void dispose() {
    _playback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final speech =
        widget.draft.audioPath != null &&
            !_review.candidates
                .expand((candidate) => candidate.sources)
                .any((source) => _window(source) != null)
        ? _fallbackTurns.where((source) => _window(source) != null).toList()
        : const <CallsignReviewSource>[];
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_playback.stop());
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.callsignReviewTitle)),
        body: SafeArea(
          child: FutureBuilder(
            future: _history,
            builder: (context, snapshot) {
              final history = snapshot.data ?? const <String, DateTime>{};
              return ListView.builder(
                padding: const EdgeInsets.all(AppLayout.gutter),
                itemCount: 1 + _review.candidates.length + speech.length,
                itemBuilder: (context, index) {
                  if (index > _review.candidates.length) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppLayout.gutter),
                        child: _source(
                          context,
                          speech[index - _review.candidates.length - 1],
                        ),
                      ),
                    );
                  }
                  if (index > 0) {
                    final candidate = _review.candidates[index - 1];
                    return _candidate(
                      context,
                      candidate,
                      history[candidate.callsign],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppLayout.smallGap,
                    children: [
                      Text(
                        _review.needsSplit
                            ? l10n.callsignReviewSplit
                            : _review.candidates.isEmpty
                            ? l10n.callsignReviewEmpty
                            : l10n.callsignReviewHelp,
                      ),
                      if (snapshot.hasError) Text(l10n.callsignHistoryFailed),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _candidate(
    BuildContext context,
    CallsignReviewCandidate candidate,
    DateTime? lastContact,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final callsign = candidate.callsign;
    return Card(
      margin: const EdgeInsets.only(top: AppLayout.groupGap),
      child: Padding(
        padding: const EdgeInsets.all(AppLayout.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppLayout.smallGap,
          children: [
            Text(callsign, style: theme.textTheme.appItemTitle.appMonospace),
            Text(
              candidate.sources.first.start == null
                  ? l10n.callsignReviewUntimed
                  : l10n.callsignReviewCurrent(candidate.sources.length),
              style: theme.textTheme.appMetadata,
            ),
            for (final source in candidate.sources) _source(context, source),
            if (lastContact != null) ...[
              const Divider(),
              Text(
                l10n.callsignReviewLocalHistory(
                  _formatDateTime(lastContact.toLocal()),
                ),
                style: theme.textTheme.appSupporting,
              ),
            ],
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(candidate),
              child: Text(l10n.callsignReviewUse(callsign)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _source(BuildContext context, CallsignReviewSource source) {
    final start = source.start;
    final end = source.end;
    final path = widget.draft.audioPath;
    final window = _window(source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source.excerpt),
        if (path != null && window != null)
          _ReviewClipControls(playback: _playback, path: path, window: window)
        else if (start != null && end != null)
          Text(
            _formatSpeechWindow(start, end),
            style: Theme.of(context).textTheme.appSupporting,
          ),
      ],
    );
  }

  ReviewAudioWindow? _window(CallsignReviewSource source) {
    final start = source.start;
    final end = source.end;
    if (start == null || end == null) return null;
    final duration = _recordedDuration;
    if (duration != null && end > duration) return null;
    final window = (start, end);
    return isRecordingSpeechWindow(widget.draft, window) ? window : null;
  }
}
