part of 'screens.dart';

class _Vrn76Diagnostics extends ConsumerStatefulWidget {
  const _Vrn76Diagnostics();

  @override
  ConsumerState<_Vrn76Diagnostics> createState() => _Vrn76DiagnosticsState();
}

class _Vrn76DiagnosticsState extends ConsumerState<_Vrn76Diagnostics> {
  Vrn76Platform? _platform;
  bool _checking = false;
  bool _checkFailed = false;
  late final AppLifecycleListener _lifecycle;
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _checkFailed = false;
    });
    final receiver = ref.read(vrn76ReceiverProvider);
    try {
      final platform = await receiver.inspectPlatform();
      if (mounted) setState(() => _platform = platform);
    } on PlatformException {
      if (mounted) {
        setState(() {
          _platform = null;
          _checkFailed = true;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _platform = null;
          _checkFailed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final style = Theme.of(context).textTheme;
    final receiver = ref.watch(vrn76ReceiverProvider);
    ref.watch(vrn76StatusProvider);
    final status = receiver.status;
    final health = receiver.health;
    final configured = ref.watch(streamingConfiguredProvider).asData?.value;
    final session = ref.watch(recordingSessionProvider);
    final recognition = ref.watch(stationCaptureProvider) != null
        ? ref.watch(stationLiveProvider)?.capture.recognitionStatus
        : ref.watch(qsoCaptureProvider).value?.recognitionStatus;
    final platform = _platform;
    final times = receiver.readingTimes;
    final timeouts = receiver.readTimeouts;
    final now = receiver.now;
    final unknown = l.vrn76DiagUnknown;
    final audio = switch (status.phase) {
      Vrn76Phase.idle => l.vrn76DiagNotConnected,
      Vrn76Phase.connecting => l.vrn76Connecting,
      Vrn76Phase.waiting => l.vrn76Waiting,
      Vrn76Phase.receiving => l.vrn76Receiving,
      Vrn76Phase.closed =>
        status.audioCode == null
            ? l.vrn76Disconnected
            : _vrn76Error(l, status.audioCode!),
    };
    final control = switch (status.controlStage) {
      Vrn76ControlStage.idle => l.vrn76DiagNotConnected,
      Vrn76ControlStage.connecting => l.vrn76DiagOpeningControl,
      Vrn76ControlStage.identifying => l.vrn76DiagIdentifying,
      Vrn76ControlStage.reading => l.vrn76ControlWaiting,
      Vrn76ControlStage.partial => l.vrn76DiagPartial,
      Vrn76ControlStage.ready => l.vrn76ControlReady,
      Vrn76ControlStage.failed => _vrn76ControlMessage(l, status)!,
    };
    final summary = switch (platform?.hasBluetooth) {
      false => l.vrn76Unsupported,
      _ when platform?.permission == false => l.vrn76Denied,
      _ when platform?.enabled == false => l.vrn76Off,
      _ when platform?.pairedCount == 0 => l.vrn76NoDevices,
      _ when platform?.selectedPaired == false => l.vrn76Unpaired,
      _ when _checkFailed => l.vrn76DiagCheckFailed,
      _ when !status.selected => l.vrn76DiagChooseDevice,
      _ when status.phase == Vrn76Phase.closed => switch (status.audioCode) {
        'sdp_failed' || 'sdp_timeout' || 'permission_denied' => audio,
        _ => l.vrn76DiagReconnectHelp,
      },
      _
          when status.controlCode == 'sdp_failed' ||
              status.controlCode == 'sdp_timeout' =>
        l.vrn76DiagControlBusy,
      _ when _vrn76CanRetryReadings(status) => l.vrn76DiagRetryHelp,
      _ => audio,
    };
    String state(bool? value, String yes, String no) => switch (value) {
      true => yes,
      false => no,
      null => unknown,
    };
    final locale = Localizations.localeOf(context).toString();
    final dateFormat = DateFormat.yMd(locale).add_Hms();
    String at(DateTime? value) =>
        value == null ? unknown : dateFormat.format(value.toLocal());
    String recent(DateTime? time) => time == null
        ? l.vrn76DiagNoReply
        : '${at(time)} · ${l.vrn76DiagAge(now.difference(time).inSeconds.clamp(0, 9999999))}';
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(top: AppLayout.groupGap),
      child: Text(label, style: style.appSectionTitle),
    );
    Widget item(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: style.appCompactTitle),
          Text(value),
        ],
      ),
    );
    Widget reading(
      String label,
      Vrn76Reading reading,
      List<String> operations,
    ) {
      final expired = operations.fold<int>(
        0,
        (count, op) => count + (timeouts[op] ?? 0),
      );
      return item(
        label,
        [
          switch (receiver.readingFreshness(reading)) {
            Vrn76Freshness.fresh => l.vrn76DiagFresh,
            Vrn76Freshness.stale => l.vrn76DiagStale,
            Vrn76Freshness.unavailable => l.vrn76DiagUnavailable,
            Vrn76Freshness.missing => l.vrn76DiagNoReply,
          },
          if (times[reading] case final time?) recent(time),
          if (expired > 0) l.vrn76DiagTimeouts(expired),
        ].join(' · '),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l.vrn76DiagnosticTitle),
        actions: [
          IconButton(
            onPressed: _checking ? null : _refresh,
            tooltip: l.vrn76DiagRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            Text(summary, style: style.appLead),
            Wrap(
              spacing: AppLayout.smallGap,
              children: [
                if (_vrn76CanRetryReadings(status) &&
                    platform?.enabled != false &&
                    platform?.permission != false)
                  FilledButton(
                    onPressed: receiver.retryControl,
                    child: Text(l.vrn76RetryControl),
                  ),
                OutlinedButton(
                  onPressed: () => _preview(
                    receiver.connectionDiagnostics(
                      _platform,
                      realtimeConfigured: configured,
                      activeMode: session.isRecording
                          ? recognition == LiveRecognitionStatus.unavailable
                                ? TranscriptionMode.localAfterQso.name
                                : session.mode.name
                          : null,
                    ),
                  ),
                  child: Text(l.vrn76DiagPreview),
                ),
              ],
            ),
            heading(l.vrn76DiagRecording),
            if (health.startedAt case final time?) ...[
              item(l.vrn76DiagStarted, at(time)),
              if (health.endedAt != null)
                item(l.vrn76DiagEnded, at(health.endedAt)),
              item(
                l.vrn76DiagWritten,
                l.vrn76DiagAudioSeconds(
                  (health.recordedMs / 1000).toStringAsFixed(2),
                ),
              ),
              item(l.vrn76DiagLastWritten, recent(health.lastPcmAt)),
            ] else
              Text(l.vrn76DiagNoRecording),
            heading(l.vrn76DiagAudio),
            item(l.vrn76DiagAudioLink, audio),
            item(l.vrn76DiagFrames, '${status.frames} / ${status.rejected}'),
            item(l.vrn76DiagLastAudio, recent(receiver.lastAudioAt)),
            heading(l.vrn76DiagAsr),
            item(
              l.vrn76DiagAsrConfigured,
              state(configured, l.vrn76DiagOn, l.vrn76DiagOff),
            ),
            item(
              l.vrn76DiagAsrAuthorized,
              state(
                status.allowRealtime,
                l.vrn76DiagAllowed,
                l.vrn76DiagDenied,
              ),
            ),
            if (recognition == LiveRecognitionStatus.unavailable)
              Text(l.vrn76DiagAsrRecovery),
            item(
              l.vrn76DiagAsrFrames,
              '${receiver.asrFrames} · ${recent(health.lastAsrAt)}',
            ),
            item(
              l.vrn76DiagAsrResults,
              '${receiver.asrPartialResults} / ${receiver.asrFinalResults} · ${recent(health.lastSubtitleAt)}',
            ),
            heading(l.vrn76DiagSystem),
            item(
              l.vrn76DiagPermission,
              state(
                platform?.permission,
                l.vrn76DiagAllowed,
                l.vrn76DiagDenied,
              ),
            ),
            item(
              l.vrn76DiagBluetooth,
              platform?.hasBluetooth == false
                  ? l.vrn76Unsupported
                  : state(platform?.enabled, l.vrn76DiagOn, l.vrn76DiagOff),
            ),
            item(
              l.vrn76Choose,
              [
                if (platform?.pairedCount case final count?)
                  l.vrn76DiagPaired(count)
                else
                  unknown,
                if (platform?.selectedPaired case final paired?)
                  paired ? l.vrn76DiagSelectedPaired : l.vrn76Unpaired,
              ].join(' · '),
            ),
            heading(l.vrn76Readings),
            item(l.vrn76DiagControl, control),
            item(l.vrn76DiagFirmware, receiver.firmware ?? unknown),
            reading(l.vrn76DiagIdentity, Vrn76Reading.identity, ['info']),
            if (receiver.identityReply case final reply?)
              item(
                l.vrn76DiagReplyFormat,
                [
                  'len=${reply.length}',
                  'status=${reply.status}',
                  if (reply.product case final product?)
                    'model=0x${product.toRadixString(16).padLeft(4, '0')}',
                  if (reply.channelCount case final count?) 'channels=$count',
                ].join(' · '),
              ),
            reading(l.vrn76DiagStatus, Vrn76Reading.status, ['status']),
            reading(l.vrn76Number, Vrn76Reading.channel, [
              'settings',
              'channel',
            ]),
            reading(l.vrn76Frequency, Vrn76Reading.frequency, [
              'settings',
              'channel',
              'vfo',
            ]),
            reading(l.vrn76Battery, Vrn76Reading.battery, [
              'batteryPercent',
              'batteryLevel',
            ]),
            reading(l.vrn76Signal, Vrn76Reading.signal, []),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text(l.vrn76DiagTimeline, style: style.appSectionTitle),
              children: [
                if (health.events.isEmpty)
                  Text(l.vrn76DiagNoEvents)
                else
                  for (final entry in health.events.reversed)
                    item(_eventLabel(l, entry), at(entry.at)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _preview(String summary) async {
    final l = context.l10n;
    final copied = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.vrn76DiagPreview),
        scrollable: true,
        content: SelectableText(summary),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.vrn76Diagnostic),
          ),
        ],
      ),
    );
    if (copied != true || !mounted) return;
    await Clipboard.setData(ClipboardData(text: summary));
    if (mounted) showTopNotice(context, l.vrn76Copied);
  }

  String _eventLabel(AppLocalizations l, Vrn76HealthEntry entry) {
    return switch (entry.event) {
      Vrn76HealthEvent.connecting => l.vrn76Connecting,
      Vrn76HealthEvent.reconnecting => l.vrn76DiagReconnecting,
      Vrn76HealthEvent.audioConnected => l.vrn76DiagAudioConnected,
      Vrn76HealthEvent.audioClosed => l.vrn76DiagAudioClosed,
      Vrn76HealthEvent.controlConnected => l.vrn76DiagControlConnected,
      Vrn76HealthEvent.controlClosed => l.vrn76DiagControlClosed,
      Vrn76HealthEvent.controlRetry => l.vrn76RetryControl,
      Vrn76HealthEvent.routeChanged => l.vrn76DiagRouteChanged,
      Vrn76HealthEvent.lateReply => l.vrn76DiagLateReply,
      Vrn76HealthEvent.recordingStarted => l.vrn76DiagStarted,
      Vrn76HealthEvent.recordingInterrupted => l.vrn76DiagInterrupted,
      Vrn76HealthEvent.segmentCut => l.vrn76DiagSegmentCut,
      Vrn76HealthEvent.wavPreserved => l.vrn76DiagPreserved,
      Vrn76HealthEvent.recordingEnded => l.vrn76DiagEnded,
      Vrn76HealthEvent.background => l.vrn76DiagBackground,
      Vrn76HealthEvent.foreground => l.vrn76DiagForeground,
      Vrn76HealthEvent.recognitionUnavailable => l.vrn76DiagAsrRecovery,
    };
  }
}
