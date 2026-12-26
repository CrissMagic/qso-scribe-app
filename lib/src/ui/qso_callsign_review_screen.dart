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
  late final Future<void> Function() _stop;
  (String, CallsignReviewSource)? _playing;
  bool _playFailed = false;

  @override
  void initState() {
    super.initState();
    _stop = ref.read(audioPlaybackServiceProvider).stop;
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
    if (_playing != null) unawaited(_stop().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.callsignReviewTitle)),
      body: SafeArea(
        child: FutureBuilder(
          future: _history,
          builder: (context, snapshot) {
            final history = snapshot.data ?? const <String, DateTime>{};
            return ListView.builder(
              padding: const EdgeInsets.all(AppLayout.gutter),
              itemCount: 1 + _review.candidates.length,
              itemBuilder: (context, index) {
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
                    if (_playFailed)
                      Semantics(
                        liveRegion: true,
                        child: Text(l10n.audioPlaybackFailed),
                      ),
                  ],
                );
              },
            );
          },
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
            for (final source in candidate.sources)
              _source(context, callsign, source),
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

  Widget _source(
    BuildContext context,
    String callsign,
    CallsignReviewSource source,
  ) {
    final l10n = context.l10n;
    final start = source.start;
    final end = source.end;
    final path = widget.draft.audioPath;
    final playing = _playing == (callsign, source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source.excerpt),
        if (start != null && end != null)
          if (path == null)
            Text(
              _formatSpeechWindow(start, end),
              style: Theme.of(context).textTheme.appSupporting,
            )
          else
            TextButton.icon(
              onPressed: _playing != null && !playing
                  ? null
                  : () => _play(callsign, source, path),
              icon: Icon(playing ? Icons.stop : Icons.play_arrow),
              label: Text(
                '${playing ? l10n.stopAudio : l10n.playAudio} · ${_formatSpeechWindow(start, end)}',
              ),
            ),
      ],
    );
  }

  Future<void> _play(
    String callsign,
    CallsignReviewSource source,
    String path,
  ) async {
    try {
      if (_playing != null) {
        await _stop();
        return;
      }
      setState(() {
        _playing = (callsign, source);
        _playFailed = false;
      });
      await ref
          .read(audioPlaybackServiceProvider)
          .play(path, startOffset: source.start, endOffset: source.end);
    } catch (_) {
      if (mounted) setState(() => _playFailed = true);
    } finally {
      if (mounted) setState(() => _playing = null);
    }
  }
}
