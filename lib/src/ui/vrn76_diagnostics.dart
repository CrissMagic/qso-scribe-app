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
    final status = ref.watch(vrn76StatusProvider).value ?? receiver.status;
    final configured = ref.watch(streamingConfiguredProvider).asData?.value;
    final session = ref.watch(recordingSessionProvider);
    final recognition = ref.watch(stationCaptureProvider) != null
        ? ref.watch(stationLiveProvider)?.capture.recognitionStatus
        : ref.watch(qsoCaptureProvider).value?.recognitionStatus;
    final platform = _platform;
    final times = receiver.readingTimes;
    final timeouts = receiver.readTimeouts;
    final now = DateTime.now();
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
      _
          when !status.selected ||
              status.controlStage == Vrn76ControlStage.idle =>
        l.vrn76DiagChooseDevice,
      _ when _vrn76CanRetryReadings(status) => l.vrn76DiagRetryHelp,
      _ when status.controlStage != Vrn76ControlStage.ready => control,
      _ => audio,
    };
    String state(bool? value, String yes, String no) => switch (value) {
      true => yes,
      false => no,
      null => unknown,
    };
    String recent(DateTime? time) => time == null
        ? l.vrn76DiagNoReply
        : l.vrn76DiagAge(now.difference(time).inSeconds.clamp(0, 9999999));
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
          recent(times[reading]),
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
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: receiver.connectionDiagnostics(
                          _platform,
                          realtimeConfigured: configured,
                          activeMode: session.isRecording
                              ? recognition == LiveRecognitionStatus.unavailable
                                    ? TranscriptionMode.localAfterQso.name
                                    : session.mode.name
                              : null,
                        ),
                      ),
                    );
                    if (context.mounted) showTopNotice(context, l.vrn76Copied);
                  },
                  child: Text(l.vrn76Diagnostic),
                ),
              ],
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
            item(l.vrn76DiagAsrFrames, '${receiver.asrFrames}'),
            item(
              l.vrn76DiagAsrResults,
              '${receiver.asrPartialResults} / ${receiver.asrFinalResults}',
            ),
          ],
        ),
      ),
    );
  }
}
