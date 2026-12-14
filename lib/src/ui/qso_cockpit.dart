part of 'screens.dart';

final _cockpitDaylightProvider = FutureProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).loadCockpitDaylight(),
);

Future<void> _openCockpit(BuildContext context, QsoCockpit cockpit) =>
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => cockpit));

Future<void> _setCockpitDisplay(bool enabled) async {
  try {
    await const MethodChannel(
      'qso_scribe/display',
    ).invokeMethod<void>('cockpit', enabled);
  } on MissingPluginException {
    // Hosts without an Android activity use the available viewport.
  } on PlatformException {
    // The route still works with system-managed orientation and bars.
  }
}

Future<bool> _confirmStationEnd(BuildContext context) async {
  final l10n = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.cockpitEndQuestion),
          content: Text(l10n.cockpitEndDetail),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(l10n.stationEnd),
            ),
          ],
        ),
      ) ??
      false;
}

class QsoCockpit extends ConsumerStatefulWidget {
  const QsoCockpit({
    super.key,
    this.mode = TranscriptionMode.afterQso,
    this.localOnly = false,
    this.onStart,
    this.onStop,
    this.stationMode = false,
    this.stationParameters = const StationParameters(),
    this.allowCloud = false,
    this.realtime,
  });

  final TranscriptionMode mode;
  final bool localOnly;
  final Future<void> Function()? onStart;
  final Future<void> Function()? onStop;
  final bool stationMode;
  final StationParameters stationParameters;
  final bool allowCloud;
  final bool? realtime;

  @override
  ConsumerState<QsoCockpit> createState() => _QsoCockpitState();
}

class _QsoCockpitState extends ConsumerState<QsoCockpit> {
  bool _busy = false;
  bool _savingTheme = false;
  StationSession? _lastStation;

  @override
  void initState() {
    super.initState();
    unawaited(_setCockpitDisplay(true));
  }

  @override
  void dispose() {
    unawaited(_setCockpitDisplay(false));
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showTopNotice(context, context.l10n.recordingStorageError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setDaylight(bool daylight) async {
    setState(() => _savingTheme = true);
    try {
      await ref.read(settingsRepositoryProvider).saveCockpitDaylight(daylight);
      if (mounted) ref.invalidate(_cockpitDaylightProvider);
    } catch (_) {
      if (mounted) showTopNotice(context, context.l10n.recordingStorageError);
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daylight = ref.watch(_cockpitDaylightProvider);
    final day = daylight.value == true;
    final recorder = ref.watch(recordingSessionProvider);
    final l10n = context.l10n;
    final stations = widget.stationMode
        ? ref.watch(stationSessionsProvider).value
        : null;
    final active = stations?.where((item) => item.endedAt == null).firstOrNull;
    final station =
        active ??
        stations?.where((item) => item.id == _lastStation?.id).firstOrNull ??
        _lastStation;
    final capture = widget.stationMode
        ? ref.watch(stationLiveProvider)
        : ref.watch(qsoCaptureProvider).value;
    final onAir = widget.stationMode ? ref.watch(stationCaptureProvider) : null;
    final capturing = recorder.isRecording || recorder.isProcessing || _busy;
    final draft = capturing ? capture?.currentDraft : null;
    final records = widget.stationMode
        ? station == null
              ? const <QsoDraft>[]
              : ref.watch(stationRecordsProvider(station.id)).value ?? const []
        : ref.watch(qsoSessionProvider);
    final stationCapture = widget.stationMode
        ? ref.read(stationCaptureProvider.notifier)
        : null;
    final stationRealtime =
        widget.realtime ?? stationCapture?.usesRealtime(active?.id) ?? false;
    final mode = capturing
        ? recorder.mode
        : stationRealtime
        ? TranscriptionMode.streaming
        : widget.mode;
    final local = widget.stationMode
        ? !(active?.allowCloud ?? widget.allowCloud)
        : widget.localOnly;
    final recognition = capture?.recognitionStatus;
    final transcriptStatus = switch ((
      capturing ? recognition : null,
      local,
      mode,
    )) {
      (LiveRecognitionStatus.connecting, _, _) => l10n.cockpitConnecting,
      (LiveRecognitionStatus.live, _, _) => l10n.cockpitListening,
      (LiveRecognitionStatus.unavailable, _, _) => l10n.cockpitUnavailable,
      (LiveRecognitionStatus.local, _, _) || (_, true, _) => l10n.stationLocal,
      (_, _, TranscriptionMode.afterQso) => l10n.taskTranscription,
      _ => l10n.waitingToRecord,
    };
    final canAct =
        !_busy &&
        !recorder.isProcessing &&
        (!widget.stationMode || stations != null);

    return Theme(
      data: buildAppTheme(day ? Brightness.light : Brightness.dark),
      child: Builder(
        builder: (context) {
          final current = _CockpitCurrent(
            recorder: recorder,
            draft: draft,
            parameters:
                onAir?.parameters ??
                active?.parameters ??
                widget.stationParameters,
            status: recorder.errorMessage == null
                ? null
                : _errorLabel(context, recorder.errorMessage!),
          );
          final transcript = _CockpitTranscript(
            key: ValueKey(
              draft?.id ?? draft?.dateTime.value ?? recorder.startedAt,
            ),
            segments: capturing
                ? capture?.transcriptSegments ?? const []
                : const [],
            emptyText: transcriptStatus,
            status:
                recognition == LiveRecognitionStatus.unavailable && capturing
                ? transcriptStatus
                : null,
          );
          final overview = _CockpitOverview(
            records: records,
            elapsed: recorder.elapsed,
            station: station,
            clock: ref.read(recordingClockProvider),
          );
          return ScaffoldMessenger(
            child: Scaffold(
              body: SafeArea(
                minimum: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: l10n.cockpitExit,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.fullscreen_exit),
                        ),
                        Expanded(
                          child: Text(
                            l10n.cockpitTitle,
                            style: Theme.of(context).textTheme.appSectionTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: day ? l10n.cockpitNight : l10n.cockpitDay,
                          onPressed: _savingTheme || daylight.isLoading
                              ? null
                              : () => _setDaylight(!day),
                          icon: Icon(
                            day
                                ? Icons.dark_mode_outlined
                                : Icons.light_mode_outlined,
                          ),
                        ),
                        if (active != null)
                          TextButton.icon(
                            onPressed: !canAct
                                ? null
                                : () => _run(() async {
                                    if (!await _confirmStationEnd(context) ||
                                        !mounted) {
                                      return;
                                    }
                                    _lastStation = active;
                                    await stationCapture!.end(active);
                                  }),
                            icon: const Icon(Icons.stop),
                            label: Text(l10n.stationEnd),
                          ),
                      ],
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, space) {
                          if (space.maxWidth < 600) {
                            return ListView(
                              children: [
                                SizedBox(height: 245, child: current),
                                SizedBox(height: 245, child: transcript),
                                SizedBox(height: 220, child: overview),
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 24, child: current),
                              Expanded(flex: 48, child: transcript),
                              Expanded(flex: 28, child: overview),
                            ],
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          if (recorder.isRecording && active != null) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: canAct
                                    ? () => _run(
                                        () => stationCapture!.finishSegment(
                                          active,
                                        ),
                                      )
                                    : null,
                                child: Text(
                                  l10n.cockpitFinishSegment,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(
                                  AppLayout.recordingActionHeight,
                                ),
                                backgroundColor:
                                    recorder.isRecording && !widget.stationMode
                                    ? Theme.of(context).colorScheme.error
                                    : null,
                                foregroundColor:
                                    recorder.isRecording && !widget.stationMode
                                    ? Theme.of(context).colorScheme.onError
                                    : null,
                              ),
                              onPressed: !canAct
                                  ? null
                                  : () => _run(() async {
                                      if (stationCapture == null) {
                                        await (recorder.isRecording
                                                ? widget.onStop
                                                : widget.onStart)
                                            ?.call();
                                      } else if (recorder.isRecording &&
                                          active != null) {
                                        await stationCapture.next(active);
                                      } else {
                                        final target =
                                            active ??
                                            await ref
                                                .read(stationRepositoryProvider)
                                                .start(
                                                  widget.stationParameters,
                                                  allowCloud: widget.allowCloud,
                                                );
                                        _lastStation = target;
                                        ref.invalidate(stationSessionsProvider);
                                        await stationCapture.start(
                                          target,
                                          realtime: widget.realtime,
                                        );
                                      }
                                    }),
                              icon: Icon(
                                recorder.isRecording
                                    ? widget.stationMode
                                          ? Icons.skip_next
                                          : Icons.stop
                                    : Icons.mic,
                              ),
                              label: Text(
                                recorder.isRecording
                                    ? widget.stationMode
                                          ? l10n.stationNext
                                          : l10n.endRecording
                                    : widget.stationMode
                                    ? active == null
                                          ? l10n.stationStart
                                          : l10n.stationResume
                                    : l10n.startRecording,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          if (station != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute(
                                        builder: (context) => Scaffold(
                                          appBar: AppBar(
                                            title: Text(l10n.stationReview),
                                          ),
                                          body: ListView(
                                            children: [
                                              _StationProgress(
                                                session: station,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                child: Text(
                                  l10n.stationReview,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

String _cockpitTime(Duration time) {
  final seconds = time.inSeconds.clamp(0, 2147483647);
  final hours = seconds ~/ 3600;
  final minutes = (seconds ~/ 60) % 60;
  String digits(int value) => value.toString().padLeft(2, '0');
  return '${hours > 0 ? '${digits(hours)}:' : ''}${digits(minutes)}:${digits(seconds % 60)}';
}

class _CockpitCurrent extends StatelessWidget {
  const _CockpitCurrent({
    required this.recorder,
    this.draft,
    required this.parameters,
    this.status,
  });

  final RecordingSessionState recorder;
  final QsoDraft? draft;
  final StationParameters parameters;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    String value(String? text) => text?.trim().isNotEmpty == true ? text! : '—';
    final frequency = draft?.frequency.value ?? parameters.frequency;
    final mode = draft?.mode.value ?? parameters.mode;
    final radio = [
      if (frequency.isNotEmpty) '$frequency MHz',
      if (mode.isNotEmpty) mode,
    ].join(' · ');
    return Card(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.stationCurrent,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.appCompactTitle,
                  ),
                ),
                Semantics(
                  label: l10n.cockpitTime,
                  child: Text(
                    _cockpitTime(recorder.elapsed),
                    style: theme.textTheme.appCompactTitle,
                  ),
                ),
              ],
            ),
            Text(
              value(draft?.callsign.value),
              style: theme.textTheme.appMetricValue,
            ),
            Text(radio.isEmpty ? '—' : radio),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (recorder.isRecording)
                  Icon(
                    Icons.fiber_manual_record,
                    size: 10,
                    color: theme.colorScheme.error,
                  ),
                Text(
                  recorder.isRecording
                      ? l10n.recording
                      : recorder.isProcessing
                      ? l10n.recordingRecognition
                      : l10n.waitingToRecord,
                ),
              ],
            ),
            if (recorder.isRecording) const _CockpitInput(),
            if (status != null) Text(status!),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '${l10n.sentRst} ${value(draft?.sentRst.value)}',
                  style: theme.textTheme.appSupporting,
                ),
                Text(
                  '${l10n.receivedRst} ${value(draft?.receivedRst.value)}',
                  style: theme.textTheme.appSupporting,
                ),
              ],
            ),
            if (parameters.name.isNotEmpty)
              Text(
                parameters.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.appSupporting,
              ),
          ],
        ),
      ),
    );
  }
}

class _CockpitInput extends ConsumerWidget {
  const _CockpitInput();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(microphoneLevelProvider).value;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.microphoneInput,
            style: Theme.of(context).textTheme.appSupporting,
          ),
          if (level == null)
            Text(
              l10n.cockpitNoInput,
              style: Theme.of(context).textTheme.appSupporting,
            )
          else
            ExcludeSemantics(
              child: LinearProgressIndicator(value: level, minHeight: 6),
            ),
        ],
      ),
    );
  }
}

class _CockpitTranscript extends StatefulWidget {
  const _CockpitTranscript({
    super.key,
    required this.segments,
    required this.emptyText,
    this.status,
  });

  final List<TranscriptSegment> segments;
  final String emptyText;
  final String? status;

  @override
  State<_CockpitTranscript> createState() => _CockpitTranscriptState();
}

class _CockpitTranscriptState extends State<_CockpitTranscript> {
  final _scroll = ScrollController();
  bool _following = true;
  bool _userScroll = false;

  @override
  void initState() {
    super.initState();
    _scrollToLatest();
  }

  @override
  void didUpdateWidget(covariant _CockpitTranscript oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.segments, widget.segments)) _scrollToLatest();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _following && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final segments = widget.segments
        .where((segment) => segment.hasText)
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.liveTranscript,
                    style: theme.textTheme.appCompactTitle,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _following = !_following);
                    _scrollToLatest();
                  },
                  child: Text(
                    _following ? l10n.cockpitFollow : l10n.cockpitLatest,
                  ),
                ),
              ],
            ),
            if (widget.status != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.status!,
                  style: theme.textTheme.appSupporting,
                ),
              ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (event) {
                  if (event is UserScrollNotification) {
                    _userScroll = event.direction != ScrollDirection.idle;
                  }
                  if ((_userScroll ||
                          event is ScrollUpdateNotification &&
                              event.dragDetails != null) &&
                      event.metrics.extentAfter > 12 &&
                      _following) {
                    setState(() => _following = false);
                  }
                  return false;
                },
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    if (segments.isEmpty && widget.status == null)
                      Text(widget.emptyText),
                    for (final segment in segments)
                      _CockpitSentence(segment: segment),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CockpitSentence extends StatelessWidget {
  const _CockpitSentence({required this.segment, this.stationArchive = false});

  final TranscriptSegment segment;
  final bool stationArchive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final speaker = switch (segment.speaker) {
      TranscriptSpeaker.self => l10n.cockpitSelf,
      TranscriptSpeaker.other => l10n.cockpitOther,
      TranscriptSpeaker.unknown => l10n.cockpitUnknownSpeaker,
    };
    return ListTile(
      minTileHeight: 0,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      tileColor: segment.isFinal ? null : theme.colorScheme.secondaryContainer,
      title: Text(
        [
          if (segment.speechStartOffset ??
                  (stationArchive ? segment.startOffset : null)
              case final offset?)
            _cockpitTime(offset),
          speaker,
          segment.isFinal ? l10n.cockpitStable : l10n.cockpitPartial,
        ].join(' · '),
        style: theme.textTheme.appSupporting,
      ),
      subtitle: Text(segment.text, style: theme.textTheme.appBody),
    );
  }
}

class _CockpitOverview extends StatefulWidget {
  const _CockpitOverview({
    required this.records,
    required this.elapsed,
    required this.station,
    required this.clock,
  });

  final List<QsoDraft> records;
  final Duration elapsed;
  final StationSession? station;
  final DateTime Function() clock;

  @override
  State<_CockpitOverview> createState() => _CockpitOverviewState();
}

class _CockpitOverviewState extends State<_CockpitOverview> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant _CockpitOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.station?.id != widget.station?.id ||
        oldWidget.station?.endedAt != widget.station?.endedAt) {
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (widget.station != null && widget.station!.endedAt == null) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final records = widget.records;
    final station = widget.station;
    final elapsed = station == null
        ? widget.elapsed
        : (station.endedAt ?? widget.clock()).difference(station.startedAt);
    final pending = records
        .where(
          (qso) =>
              qso.status == LogStatus.needsReview ||
              qso.status == LogStatus.draft,
        )
        .length;
    final failed = records
        .where(
          (qso) =>
              qso.recordingStatus == RecordingStatus.failed ||
              qso.status == LogStatus.failed,
        )
        .length;
    return Card(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.cockpitSession, style: theme.textTheme.appCompactTitle),
            Text(
              '${l10n.cockpitSessionTime} ${_cockpitTime(elapsed)}',
              style: theme.textTheme.appSupporting,
            ),
            Text('${l10n.stationCompleted} ${records.length}'),
            Wrap(
              spacing: 10,
              children: [
                Text('${l10n.needsReview} $pending'),
                Text(
                  '${l10n.failed} $failed',
                  style: TextStyle(
                    color: failed > 0 ? theme.colorScheme.error : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(l10n.cockpitRecent, style: theme.textTheme.appCompactTitle),
            for (final draft in records.reversed.take(3))
              TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) => _CockpitArchive(draft: draft),
                  ),
                ),
                child: Text(
                  draft.callsign.value.isEmpty
                      ? [
                          if (draft.recordedAt ?? draft.dateTime.value
                              case final time?)
                            _formatLocalDateTime(time.toLocal()),
                          l10n.stationUnknown,
                        ].join(' · ')
                      : draft.callsign.value,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CockpitArchive extends ConsumerWidget {
  const _CockpitArchive({required this.draft});

  final QsoDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stationId = draft.stationSessionId;
    final current = stationId == null
        ? draft
        : ref
                  .watch(stationRecordsProvider(stationId))
                  .value
                  ?.where((row) => row.id == draft.id)
                  .firstOrNull ??
              draft;
    final l10n = context.l10n;
    final active = ref.watch(recordingSessionProvider).isRecording;
    final finalizing =
        current.recordingStatus == RecordingStatus.finishingRealtime ||
        current.recordingStatus == RecordingStatus.queued;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cockpitArchive)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            if (current.transcriptSegments.isEmpty)
              Text(current.rawTranscript ?? l10n.noRawTranscript),
            for (final segment in current.transcriptSegments)
              if (segment.hasText)
                _CockpitSentence(
                  segment: segment,
                  stationArchive: stationId != null,
                ),
            if (!active && !finalizing)
              OutlinedButton(
                onPressed: () => Navigator.of(context).push<LogStatus>(
                  MaterialPageRoute(
                    builder: (_) => QsoReviewScreen(draft: current),
                  ),
                ),
                child: Text(l10n.qsoReview),
              ),
          ],
        ),
      ),
    );
  }
}
