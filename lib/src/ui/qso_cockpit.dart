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
        builder: (dialog) => _AppDialog(
          title: Text(l10n.cockpitEndQuestion),
          content: Text(l10n.cockpitEndDetail),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              style: _dangerDialogAction(dialog),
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
    this.onLocalStart,
    this.onStop,
    this.stationMode = false,
    this.stationParameters = const StationParameters(),
    this.allowCloud = false,
    this.realtime,
  });

  final TranscriptionMode mode;
  final bool localOnly;
  final Future<void> Function()? onStart;
  final Future<void> Function()? onLocalStart;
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
    final stationLive = widget.stationMode
        ? ref.watch(stationLiveProvider)
        : null;
    final capture = widget.stationMode
        ? stationLive?.capture
        : ref.watch(qsoCaptureProvider).value;
    final onAir = widget.stationMode ? ref.watch(stationCaptureProvider) : null;
    final capturing = recorder.isRecording || recorder.isProcessing;
    final recording = recorder.isRecording && !recorder.isProcessing;
    final draft = capturing ? capture?.currentDraft : null;
    final stationRecords = station == null
        ? null
        : ref.watch(stationRecordsProvider(station.id));
    final records = widget.stationMode
        ? stationRecords?.value ?? const <QsoDraft>[]
        : ref.watch(qsoSessionProvider);
    final segmentLabel = switch ((
      widget.stationMode,
      stationLive?.segmentNumber,
    )) {
      (false, _) => l10n.cockpitCurrentQso,
      (true, final number?) => l10n.cockpitSegmentNumber(number),
      (true, null) when active != null && stationRecords?.asData != null =>
        l10n.cockpitNextSegmentNumber(records.length + 1),
      _ => l10n.stationParameters,
    };
    final stationCapture = widget.stationMode
        ? ref.read(stationCaptureProvider.notifier)
        : null;
    final stationRealtime =
        widget.realtime ?? stationCapture?.usesRealtime(active?.id) ?? false;
    final radio = ref.watch(vrn76StatusProvider).value;
    final radioSelected = radio?.selected == true;
    final realtimeRequested = widget.stationMode
        ? stationRealtime
        : widget.mode == TranscriptionMode.streaming && !widget.localOnly;
    final mode = capturing
        ? recorder.mode
        : radioSelected
        ? realtimeRequested && radio!.allowRealtime
              ? TranscriptionMode.streaming
              : TranscriptionMode.localAfterQso
        : stationRealtime
        ? TranscriptionMode.streaming
        : widget.mode;
    final local = radioSelected
        ? mode != TranscriptionMode.streaming ||
              capture?.recognitionStatus == LiveRecognitionStatus.unavailable
        : widget.stationMode
        ? !(active?.allowCloud ?? widget.allowCloud)
        : widget.localOnly;
    final recognition = capture?.recognitionStatus;
    final missingService =
        !radioSelected &&
        realtimeRequested &&
        (capture?.warningMessage == 'streaming_not_configured' ||
            (!capturing &&
                ref.watch(streamingConfiguredProvider).value == false));
    final missingStationPermission =
        widget.stationMode &&
        realtimeRequested &&
        !(active?.allowCloud ?? widget.allowCloud);
    final canFollow =
        recording &&
        !local &&
        mode == TranscriptionMode.streaming &&
        recognition == LiveRecognitionStatus.live;
    final unavailable =
        recording &&
        !local &&
        mode == TranscriptionMode.streaming &&
        recognition == LiveRecognitionStatus.unavailable;
    final recorderStatus = switch ((
      recorder.isProcessing,
      recorder.startedAt,
      recording,
    )) {
      (true, null, _) => l10n.startingRecording,
      (true, _, _) => l10n.recordingRecognition,
      (_, _, true) when radio?.phase == Vrn76Phase.waiting => l10n.vrn76Waiting,
      (_, _, true) => l10n.recording,
      _ => l10n.waitingToRecord,
    };
    final transcriptStatus = switch ((recording, recognition, local, mode)) {
      _ when _microphoneDenied(recorder) => l10n.microphonePermissionDenied,
      _ when missingService => l10n.streamingAdapterNotConfigured,
      _ when missingStationPermission => l10n.vrn76StationCloudDisabled,
      (false, _, _, _) => recorderStatus,
      (_, LiveRecognitionStatus.local, _, _) ||
      (_, _, true, _) => l10n.stationLocal,
      (_, _, _, TranscriptionMode.localAfterQso) => l10n.localAsrTab,
      (_, _, _, TranscriptionMode.afterQso) => l10n.taskTranscription,
      (_, LiveRecognitionStatus.live, _, _) => l10n.cockpitListening,
      (_, LiveRecognitionStatus.unavailable, _, _) => l10n.cockpitUnavailable,
      _ => l10n.cockpitConnecting,
    };
    final canAct =
        !_busy &&
        !recorder.isProcessing &&
        (!widget.stationMode || stations != null);
    final canRecord =
        canAct && (active != null || !widget.stationParameters.hasTemplate);
    Future<void> recordAction({bool localOnly = false}) async {
      if (stationCapture == null) {
        final start = localOnly ? widget.onLocalStart : widget.onStart;
        await (recorder.isRecording ? widget.onStop : start)?.call();
      } else if (recorder.isRecording && active != null) {
        await stationCapture.next(active);
      } else {
        final target =
            active ??
            await ref
                .read(stationRepositoryProvider)
                .start(widget.stationParameters, allowCloud: widget.allowCloud);
        _lastStation = target;
        ref.invalidate(stationSessionsProvider);
        await stationCapture.start(
          target,
          realtime: localOnly ? false : widget.realtime,
        );
      }
    }

    return Theme(
      data: buildAppTheme(day ? Brightness.light : Brightness.dark),
      child: Builder(
        builder: (context) {
          final style = ref.watch(_styleProvider).value;
          final simulated = style?.simulated == true;
          final hidden =
              ref.watch(_vrn76DisplayProvider).value ?? const <String>{};
          final readings = _vrn76ReadingLabels(l10n).keys
              .where((key) => key != 'connection' && !hidden.contains(key))
              .length;
          final savedPeer = capturing ? draft : records.lastOrNull;
          final segments =
              capture?.transcriptSegments ?? const <TranscriptSegment>[];
          final projected = savedPeer != null
              ? readCounterparty(
                  savedPeer,
                  capturing ? segments : savedPeer.transcriptSegments,
                  ignoredCallsigns: callsignIdentities(
                    ref.watch(callsignProvider),
                  ),
                  receiveOnly: savedPeer.vrn76Audio,
                  requireAddress: savedPeer.vrn76Audio,
                  includePartial: capturing,
                )
              : null;
          final peer = capturing && savedPeer?.vrn76Audio == true
              ? savedPeer
              : capturing ||
                    (savedPeer != null &&
                        !savedPeer.vrn76Audio &&
                        savedPeer.transcriptSegments.any(
                          (item) => item.hasText,
                        ))
              ? projected?.draft
              : savedPeer;
          final fields = _vrn76PeerFields(
            peer,
            transmitPower: projected?.transmitPower,
          ).keys.where((key) => !hidden.contains(key)).length;
          final showContact =
              fields > 0 &&
              (capturing && mode == TranscriptionMode.streaming ||
                  savedPeer?.rawTranscript?.trim().isNotEmpty == true);
          final showContestExchange =
              active != null &&
              stationCapture != null &&
              draft?.contestExchange != null &&
              recorder.isRecording;
          final showPeer = showContestExchange || showContact || !radioSelected;
          final showCurrent =
              !radioSelected ||
              readings > 0 ||
              radio!.interrupted ||
              radio.rejected > 0 ||
              radio.audioCode != null ||
              recorder.errorMessage != null;
          final leftFlex = radioSelected ? 20 + readings : 24;
          final rightFlex = showContact ? 26 + fields : 28;
          final current = radioSelected
              ? Card(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (recorder.errorMessage case final error?)
                          _CockpitWarning(_errorLabel(context, error)),
                        if (simulated) ...[
                          if (radio!.interrupted)
                            _CockpitWarning(l10n.vrn76LinkGap),
                          if (radio.rejected > 0)
                            _CockpitWarning(l10n.vrn76DecodedGap),
                          if (radio.audioCode case final code?
                              when code != 'link_lost')
                            _CockpitWarning(_vrn76Error(l10n, code)),
                          if (readings > 0)
                            _RadioScreen(
                              status: radio,
                              hidden: hidden,
                              match: style!.match,
                              frequency:
                                  draft?.satellite != null ||
                                      active?.parameters.satellite != null
                                  ? ''
                                  : draft?.frequency.value ??
                                        widget.stationParameters.frequency,
                            ),
                        ] else
                          const _Vrn76Readings(),
                      ],
                    ),
                  ),
                )
              : _CockpitCurrent(
                  simulated: simulated ? hidden : null,
                  recorder: recorder,
                  label: segmentLabel,
                  recorderStatus: recorderStatus,
                  draft: draft,
                  showsContact: showContact,
                  parameters:
                      onAir?.parameters ??
                      active?.parameters ??
                      widget.stationParameters,
                  status: recorder.errorMessage == null
                      ? null
                      : _errorLabel(context, recorder.errorMessage!),
                );
          final transcript = _CockpitTranscript(
            key: ValueKey((
              recorder.startedAt,
              stationLive?.segmentNumber,
              draft?.id,
            )),
            segments: capturing
                ? orderRadioTranscript([
                    ...segments,
                    if (ref.read(audioCaptureServiceProvider)
                        case final RecordAudioCaptureService input
                        when radioSelected)
                      ...input.radioEvidence.where(
                        (turn) => turn.isRadioTransmitMarker,
                      ),
                  ])
                : const [],
            title: mode == TranscriptionMode.streaming && !local
                ? l10n.liveTranscript
                : l10n.cockpitTranscript,
            compact: radioSelected,
            canFollow: canFollow,
            status: transcriptStatus,
            unavailable: unavailable,
            action: _microphoneDenied(recorder)
                ? const _MicrophonePermissionAction()
                : missingService
                ? const _Vrn76ModelAction()
                : radioSelected &&
                      (capture?.warningMessage != null ||
                          (realtimeRequested && !capturing))
                ? _Vrn76RealtimeNotice(warning: capture?.warningMessage)
                : null,
          );
          final overview = _CockpitOverview(
            records: records,
            elapsed: recorder.elapsed,
            station: station,
            clock: ref.read(recordingClockProvider),
            compact: radioSelected || showContact,
          );
          final right = showContestExchange
              ? SingleChildScrollView(
                  child: _LiveContestButton(
                    station: active,
                    draft: draft!,
                    capture: stationCapture,
                    enabled: canAct,
                  ),
                )
              : showContact
              ? Card(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(10),
                    child: _Vrn76Peer(
                      draft: peer,
                      transmitPower: projected?.transmitPower,
                      provisionalSource: capturing
                          ? segments
                                .where((item) => !item.isFinal)
                                .lastOrNull
                                ?.text
                          : null,
                    ),
                  ),
                )
              : overview;
          return ScaffoldMessenger(
            child: Scaffold(
              body: SafeArea(
                minimum: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  children: [
                    Padding(
                      // Immersive privacy indicators can temporarily occupy
                      // either end of the system status bar in landscape.
                      padding: EdgeInsets.symmetric(
                        horizontal: MediaQuery.sizeOf(context).width >= 600
                            ? 72
                            : 0,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: l10n.cockpitExit,
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.fullscreen_exit),
                          ),
                          Expanded(
                            child: radioSelected
                                ? overview
                                : Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          l10n.cockpitTitle,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.appSectionTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (showContact) ...[
                                        const SizedBox(width: 8),
                                        Expanded(child: overview),
                                      ],
                                    ],
                                  ),
                          ),
                          _Vrn76Action(
                            realtimeRequested: realtimeRequested,
                            onRecord: !canAct || capturing
                                ? null
                                : (localOnly) => _run(
                                    () => recordAction(localOnly: localOnly),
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
                            if (recorder.isRecording &&
                                active.parameters.contest != null)
                              IconButton(
                                tooltip: l10n.contestPause,
                                onPressed: !canAct
                                    ? null
                                    : () => _run(
                                        () => stationCapture!.finishSegment(
                                          active,
                                        ),
                                      ),
                                icon: const Icon(Icons.pause),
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
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, space) {
                          if (space.maxWidth < 600) {
                            return ListView(
                              children: [
                                if (showCurrent)
                                  SizedBox(height: 245, child: current),
                                SizedBox(height: 245, child: transcript),
                                if (showPeer)
                                  SizedBox(height: 220, child: right),
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showCurrent)
                                Expanded(flex: leftFlex, child: current),
                              Expanded(
                                flex:
                                    100 -
                                    (showCurrent ? leftFlex : 0) -
                                    (showPeer ? rightFlex : 0),
                                child: transcript,
                              ),
                              if (showPeer)
                                Expanded(flex: rightFlex, child: right),
                            ],
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          if (radioSelected)
                            Expanded(
                              flex: widget.stationMode ? 2 : 4,
                              child: _Vrn76Bar(
                                status: radio!,
                                showConnection: !hidden.contains('connection'),
                                recording: recorder.isRecording,
                                label: recorderStatus,
                                elapsed: recorder.elapsed,
                              ),
                            ),
                          if (recorder.isRecording && active != null) ...[
                            if (draft != null &&
                                active.parameters.activation != null)
                              IconButton(
                                tooltip: l10n.fieldEditActivity,
                                onPressed: canAct
                                    ? () => _run(
                                        () => _editCurrentFieldActivity(
                                          context,
                                          stationCapture!,
                                          draft,
                                        ),
                                      )
                                    : null,
                                icon: const Icon(Icons.landscape_outlined),
                              ),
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
                              onPressed: !canRecord
                                  ? null
                                  : () => _run(recordAction),
                              icon: Icon(
                                recorder.isRecording
                                    ? widget.stationMode
                                          ? Icons.skip_next
                                          : Icons.stop
                                    : radioSelected
                                    ? Icons.bluetooth_audio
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
                                        builder: (context) =>
                                            station.endedAt != null &&
                                                station.parameters.contest !=
                                                    null
                                            ? _ContestReviewScreen(station)
                                            : Scaffold(
                                                appBar: AppBar(
                                                  title: Text(
                                                    l10n.stationReview,
                                                  ),
                                                ),
                                                body: ListView(
                                                  children: [
                                                    _StationProgress(
                                                      session: station,
                                                      review: true,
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
  final Set<String>? simulated;
  const _CockpitCurrent({
    this.simulated,
    required this.recorder,
    required this.label,
    required this.recorderStatus,
    this.draft,
    required this.showsContact,
    required this.parameters,
    this.status,
  });

  final RecordingSessionState recorder;
  final String label;
  final String recorderStatus;
  final QsoDraft? draft;
  final bool showsContact;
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
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(label, style: theme.textTheme.appCompactTitle),
                  ),
                ),
                if (recorder.startedAt != null &&
                    (recorder.isRecording || recorder.isProcessing)) ...[
                  const SizedBox(width: AppLayout.smallGap),
                  Semantics(
                    label: l10n.cockpitTime,
                    child: Text(
                      _cockpitTime(recorder.elapsed),
                      style: theme.textTheme.appMetricValue.appTabular,
                    ),
                  ),
                ],
              ],
            ),
            if (!showsContact)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value(draft?.callsign.value),
                  style: theme.textTheme.appPageTitle.appMonospace,
                ),
              ),
            if ((draft?.satellite ?? parameters.satellite)
                case final satellite?)
              for (final line in _satelliteLabels(l10n, satellite)) Text(line)
            else if (simulated != null) ...[
              if (!simulated!.contains('frequency'))
                _RadioScreen(
                  status: null,
                  hidden: simulated!,
                  match: false,
                  frequency: frequency,
                ),
            ] else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(radio.isEmpty ? '—' : radio),
              ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (recorder.isRecording && !recorder.isProcessing)
                  Icon(
                    Icons.fiber_manual_record,
                    size: 10,
                    color: theme.colorScheme.error,
                  ),
                Text(recorderStatus),
              ],
            ),
            if (recorder.isRecording && !recorder.isProcessing)
              const _CockpitInput(),
            if (status != null) _CockpitWarning(status!),
            const SizedBox(height: 4),
            if (!showsContact)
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
    required this.title,
    required this.status,
    required this.compact,
    required this.canFollow,
    required this.unavailable,
    this.action,
  });

  final List<TranscriptSegment> segments;
  final String title;
  final String status;
  final bool compact;
  final bool canFollow;
  final bool unavailable;
  final Widget? action;

  @override
  State<_CockpitTranscript> createState() => _CockpitTranscriptState();
}

class _CockpitTranscriptState extends State<_CockpitTranscript> {
  final _scroll = ScrollController();
  bool _following = true;
  bool _userScroll = false;
  bool _first = true, _last = true;
  final _seen = <Object>{};
  final _unread = <Object, GlobalKey>{};
  final _viewport = GlobalKey();
  bool _scheduled = false;

  Object _identity(int index, TranscriptSegment segment) =>
      segment.id?.isNotEmpty == true ? segment.id! : index;

  void _track() {
    for (final (index, segment) in widget.segments.indexed) {
      if (!segment.hasText && !segment.isRadioTransmitMarker) continue;
      final key = _identity(index, segment);
      if (_seen.add(key) && !_following) _unread[key] = GlobalKey();
    }
    _markVisible();
  }

  void _markVisible() {
    if (_scheduled || _unread.isEmpty) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      final viewport =
          _viewport.currentContext?.findRenderObject() as RenderBox?;
      if (viewport == null) return;
      final before = _unread.length;
      final bottom =
          viewport.localToGlobal(Offset.zero).dy + viewport.size.height;
      _unread.removeWhere((_, key) {
        final row = key.currentContext?.findRenderObject() as RenderBox?;
        return _following ||
            row == null ||
            row.localToGlobal(Offset.zero).dy + row.size.height <= bottom + 1;
      });
      if (before != _unread.length) setState(() {});
    });
  }

  void _bounds() {
    if (!mounted || !_scroll.hasClients) return;
    _markVisible();
    final p = _scroll.position;
    final first = p.extentBefore < 1, last = p.extentAfter < 1;
    if (first != _first || last != _last) {
      setState(() {
        _first = first;
        _last = last;
      });
    }
  }

  void _jump(bool latest) {
    setState(() => _following = latest);
    _scroll.jumpTo(latest ? _scroll.position.maxScrollExtent : 0);
    _bounds();
  }

  @override
  void initState() {
    super.initState();
    _track();
    _scrollToLatest();
  }

  @override
  void didUpdateWidget(covariant _CockpitTranscript oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.segments, widget.segments)) _track();
    if (widget.canFollow &&
        (!oldWidget.canFollow ||
            !identical(oldWidget.segments, widget.segments))) {
      _scrollToLatest();
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.canFollow && _following && _scroll.hasClients) {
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
    final segments = <Object, TranscriptSegment>{
      for (final (index, segment) in widget.segments.indexed)
        if (segment.hasText || segment.isRadioTransmitMarker)
          _identity(index, segment): segment,
    };
    final latest = segments.values.lastOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppLayout.controlHeight,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        widget.title,
                        style: theme.textTheme.appCompactTitle,
                      ),
                    ),
                  ),
                  if (widget.canFollow) ...[
                    if (!_first || !_last)
                      IconButton(
                        tooltip: l10n.cockpitEarliest,
                        onPressed: _first ? null : () => _jump(false),
                        icon: const Icon(Icons.vertical_align_top),
                      ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TextButton(
                          onPressed: _last ? null : () => _jump(true),
                          child: Text(
                            _following
                                ? l10n.cockpitFollow
                                : l10n.cockpitLatest,
                          ),
                        ),
                      ),
                    ),
                    if (!_first || !_last)
                      IconButton(
                        tooltip: _unread.isEmpty
                            ? l10n.cockpitLatest
                            : l10n.cockpitUnread(_unread.length),
                        onPressed: _last ? null : () => _jump(true),
                        icon: Badge(
                          isLabelVisible: _unread.isNotEmpty,
                          label: ExcludeSemantics(
                            child: Text(
                              _unread.length > 99 ? '99+' : '${_unread.length}',
                            ),
                          ),
                          child: const Icon(Icons.vertical_align_bottom),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (widget.unavailable) _CockpitWarning(widget.status),
            ?widget.action,
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (event) {
                  _bounds();
                  if (event.metrics.extentAfter > 0) {
                    _scrollToLatest();
                  }
                  return false;
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: (event) {
                    if (event is UserScrollNotification) {
                      _userScroll = event.direction != ScrollDirection.idle;
                    }
                    if (_userScroll ||
                        event is ScrollUpdateNotification &&
                            event.dragDetails != null) {
                      final follow = event.metrics.extentAfter < 1;
                      if (follow != _following) {
                        setState(() => _following = follow);
                      }
                    }
                    _bounds();
                    return false;
                  },
                  child: SingleChildScrollView(
                    key: _viewport,
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.unavailable &&
                            (!widget.canFollow || segments.isEmpty))
                          Text(widget.status),
                        for (final MapEntry(key: id, value: segment)
                            in segments.entries)
                          KeyedSubtree(
                            key: _unread[id],
                            child: widget.compact
                                ? _Vrn76Sentence(
                                    segment: segment,
                                    latest: identical(segment, latest),
                                  )
                                : _CockpitSentence(segment: segment),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CockpitWarning extends StatelessWidget {
  const _CockpitWarning(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: AppLayout.controlRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppLayout.smallGap),
          child: Text(
            message,
            style: theme.textTheme.appControlLabel.copyWith(
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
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
      _ => _radioOrSpeakerLabel(context, segment),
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
      subtitle: Text(
        segment.isRadioTransmitMarker
            ? '${_formatSpeechTimeline(segment)} · ${l10n.radioTransmitNoAudio}'
            : segment.text,
        style: theme.textTheme.appBody,
      ),
    );
  }
}

class _CockpitOverview extends StatefulWidget {
  const _CockpitOverview({
    required this.records,
    required this.elapsed,
    required this.station,
    required this.clock,
    required this.compact,
  });

  final List<QsoDraft> records;
  final Duration elapsed;
  final StationSession? station;
  final DateTime Function() clock;
  final bool compact;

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
    final counts = Wrap(
      spacing: AppLayout.smallGap,
      runSpacing: AppLayout.smallGap,
      children: [
        _CockpitCount(
          label: l10n.needsReview,
          count: pending,
          background: pending > 0 ? theme.colorScheme.secondaryContainer : null,
          foreground: pending > 0
              ? theme.colorScheme.onSecondaryContainer
              : null,
        ),
        _CockpitCount(
          label: l10n.failed,
          count: failed,
          background: failed > 0 ? theme.colorScheme.errorContainer : null,
          foreground: failed > 0 ? theme.colorScheme.onErrorContainer : null,
        ),
      ],
    );
    final completed = Text('${l10n.stationCompleted} ${records.length}');
    String recentLabel(QsoDraft draft) => draft.callsign.value.isEmpty
        ? [
            if (widget.station != null)
              l10n.cockpitSegmentNumber(records.indexOf(draft) + 1),
            if (draft.recordedAt ?? draft.dateTime.value case final time?)
              _formatLocalDateTime(time.toLocal()),
            l10n.stationUnknown,
          ].join(' · ')
        : draft.callsign.value;
    void open(QsoDraft draft) => Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _CockpitArchive(draft: draft)),
    );
    if (widget.compact) {
      return Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                spacing: 12,
                children: [
                  Text(
                    station == null
                        ? l10n.cockpitSession
                        : '${l10n.cockpitSession} ${_cockpitTime(elapsed)}',
                    style: theme.textTheme.appCompactTitle.appTabular,
                  ),
                  completed,
                  counts,
                ],
              ),
            ),
          ),
          if (records.isNotEmpty)
            PopupMenuButton<QsoDraft>(
              tooltip: l10n.cockpitRecent,
              icon: const Icon(Icons.history),
              onSelected: open,
              itemBuilder: (_) => [
                for (final draft in records.reversed.take(3))
                  PopupMenuItem(value: draft, child: Text(recentLabel(draft))),
              ],
            ),
        ],
      );
    }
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
            completed,
            counts,
            const SizedBox(height: 4),
            Text(l10n.cockpitRecent, style: theme.textTheme.appCompactTitle),
            for (final draft in records.reversed.take(3))
              TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => open(draft),
                child: Text(recentLabel(draft)),
              ),
          ],
        ),
      ),
    );
  }
}

class _CockpitCount extends StatelessWidget {
  const _CockpitCount({
    required this.label,
    required this.count,
    this.background,
    this.foreground,
  });

  final String label;
  final int count;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background ?? theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppLayout.controlRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text.rich(
          TextSpan(
            text: '$label ',
            style: theme.textTheme.appSupporting.copyWith(color: foreground),
            children: [
              TextSpan(
                text: '$count',
                style: theme.textTheme.appMetricValue.appTabular.copyWith(
                  color: foreground,
                ),
              ),
            ],
          ),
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
        ? ref
                  .watch(qsoSessionProvider)
                  .where((row) => row.id == draft.id)
                  .firstOrNull ??
              draft
        : ref
                  .watch(stationRecordsProvider(stationId))
                  .value
                  ?.where((row) => row.id == draft.id)
                  .firstOrNull ??
              draft;
    final l10n = context.l10n;
    final active = ref.watch(recordingSessionProvider).isRecording;
    final peer = readCounterparty(
      current,
      current.transcriptSegments,
      ignoredCallsigns: callsignIdentities(ref.watch(callsignProvider)),
      receiveOnly: current.vrn76Audio,
      requireAddress: current.vrn76Audio,
    );
    final display =
        !current.vrn76Audio &&
            current.transcriptSegments.any((item) => item.hasText)
        ? peer.draft
        : current;
    final finalizing =
        current.recordingStatus == RecordingStatus.finishingRealtime ||
        current.recordingStatus == RecordingStatus.queued;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cockpitArchive)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            if (_vrn76PeerFields(
              display,
              transmitPower: peer.transmitPower,
            ).values.any((field) => field?.value.trim().isNotEmpty == true))
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: _Vrn76Peer(
                    draft: display,
                    transmitPower: peer.transmitPower,
                  ),
                ),
              ),
            if (current.transcriptSegments.isEmpty)
              Text(current.rawTranscript ?? l10n.noRawTranscript),
            for (final segment in orderRadioTranscript(
              current.transcriptSegments,
            ))
              if (segment.hasText || segment.isRadioTransmitMarker)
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
