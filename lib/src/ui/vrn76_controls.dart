part of 'screens.dart';

final _vrn76DisplayProvider = AsyncNotifierProvider<_Vrn76Display, Set<String>>(
  _Vrn76Display.new,
);

class _Vrn76Display extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() =>
      ref.watch(settingsRepositoryProvider).loadVrn76HiddenFields();

  Future<void> setVisible(String key, bool visible) async {
    final hidden = {...?state.value};
    if (visible) {
      hidden.remove(key);
    } else {
      hidden.add(key);
    }
    state = AsyncData(hidden);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setVrn76FieldVisible(key, visible);
    } catch (_) {
      ref.invalidateSelf();
      rethrow;
    }
  }
}

Map<String, String> _vrn76ReadingLabels(AppLocalizations l10n) => {
  'frequency': l10n.vrn76Frequency,
  'number': l10n.vrn76Number,
  'name': l10n.vrn76Name,
  'side': l10n.vrn76Side,
  'battery': l10n.vrn76Battery,
  'signal': l10n.vrn76Signal,
  'connection': l10n.vrn76Connection,
  'updated': l10n.vrn76Updated,
};

Map<String, String> _vrn76PeerLabels(AppLocalizations l10n) => {
  'callsign': l10n.callsign,
  'qth': l10n.qth,
  'rig': l10n.rig,
  'antenna': l10n.antenna,
  'txPower': l10n.cockpitCounterpartyPower,
  'received': l10n.receivedRst,
  'sent': l10n.sentRst,
};

class Vrn76DisplayScreen extends ConsumerWidget {
  const Vrn76DisplayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hidden = ref.watch(_vrn76DisplayProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.vrn76Display)),
      body: ListView(
        padding: AppLayout.settingsPagePadding,
        children: [
          const _StylePicker(),
          const SizedBox(height: AppLayout.sectionGap),
          for (final (title, labels) in [
            (l10n.vrn76Readings, _vrn76ReadingLabels(l10n)),
            (l10n.vrn76Counterparty, _vrn76PeerLabels(l10n)),
          ]) ...[
            _SettingsGroup(
              title: title,
              children: [
                for (final item in labels.entries)
                  SwitchListTile(
                    title: Text(item.value),
                    value: hidden.value?.contains(item.key) != true,
                    onChanged: hidden.hasValue
                        ? (visible) async {
                            try {
                              await ref
                                  .read(_vrn76DisplayProvider.notifier)
                                  .setVisible(item.key, visible);
                            } catch (_) {
                              if (context.mounted) {
                                showTopNotice(
                                  context,
                                  l10n.recordingStorageError,
                                );
                              }
                            }
                          }
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: AppLayout.sectionGap),
          ],
        ],
      ),
    );
  }
}

enum _Vrn76Start { selectedMode, localOnly }

class _Vrn76Action extends ConsumerWidget {
  const _Vrn76Action({this.onRecord, this.realtimeRequested = false});

  final Future<void> Function(bool localOnly)? onRecord;
  final bool realtimeRequested;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(vrn76ReceiverProvider).supported) {
      return const SizedBox.shrink();
    }
    final status = ref.watch(vrn76StatusProvider).value;
    final linked =
        status?.phase == Vrn76Phase.waiting ||
        status?.phase == Vrn76Phase.receiving;
    return IconButton(
      tooltip: context.l10n.vrn76Title,
      icon: Icon(linked ? Icons.bluetooth_connected : Icons.bluetooth),
      onPressed: () async {
        final record = await showDialog<_Vrn76Start>(
          context: context,
          builder: (_) => _Vrn76Dialog(
            canRecord: onRecord != null,
            realtimeRequested: realtimeRequested,
          ),
        );
        if (context.mounted && record != null) {
          await onRecord?.call(record == _Vrn76Start.localOnly);
        }
      },
    );
  }
}

class _Vrn76Dialog extends ConsumerStatefulWidget {
  const _Vrn76Dialog({required this.canRecord, this.realtimeRequested = false});
  final bool canRecord;
  final bool realtimeRequested;

  @override
  ConsumerState<_Vrn76Dialog> createState() => _Vrn76DialogState();
}

class _Vrn76DialogState extends ConsumerState<_Vrn76Dialog> {
  List<Vrn76Device>? _devices;
  int? _device;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final receiver = ref.read(vrn76ReceiverProvider);
    final recording = ref.read(recordingSessionProvider);
    if (!receiver.connected &&
        !recording.isRecording &&
        !recording.isProcessing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadDevices());
      });
    }
  }

  Future<void> _loadDevices() => _run(() async {
    final receiver = ref.read(vrn76ReceiverProvider);
    final devices = await receiver.pairedDevices();
    if (!mounted) return;
    setState(() {
      _devices = devices;
      _device = devices.length == 1 && !receiver.canReconnect
          ? devices.single.id
          : null;
    });
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.code);
    } catch (_) {
      if (mounted) setState(() => _error = 'platform_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect({required bool record}) => _run(() async {
    final receiver = ref.read(vrn76ReceiverProvider);
    final device = _device;
    final connected = device == null
        ? await receiver.reconnect()
        : await receiver.connect(device);
    if (mounted && connected && record) {
      Navigator.pop(
        context,
        widget.realtimeRequested
            ? _Vrn76Start.localOnly
            : _Vrn76Start.selectedMode,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final receiver = ref.read(vrn76ReceiverProvider);
    final status = ref.watch(vrn76StatusProvider).value ?? receiver.status;
    final recording = ref.watch(recordingSessionProvider);
    final locked = recording.isRecording || recording.isProcessing;
    final controlMessage = _vrn76ControlMessage(l10n, status);
    final linked = receiver.connected;
    final devices = _devices;
    final canConnect =
        !_busy && !locked && (_device != null || receiver.canReconnect);
    final canRecord = widget.canRecord && !locked;
    final configured = widget.realtimeRequested
        ? ref.watch(streamingConfiguredProvider).asData?.value
        : null;
    final canStartRealtime =
        linked && status.allowRealtime && configured == true;
    final controlActive =
        status.controlStage != Vrn76ControlStage.idle &&
        status.controlStage != Vrn76ControlStage.failed;
    final reconnect = _device == null && receiver.canReconnect;
    final connectLabel = reconnect
        ? (canRecord ? l10n.vrn76ReconnectOnly : l10n.vrn76Reconnect)
        : (canRecord ? l10n.vrn76ConnectOnly : l10n.vrn76Connect);
    final connectOnly = canConnect ? () => _connect(record: false) : null;
    final disconnect = _busy ? null : () => _run(receiver.disconnect);
    String deviceName(Vrn76Device device) =>
        device.name.isEmpty ? l10n.vrn76Unnamed : device.name;
    return _AppDialog(
      title: Text(l10n.vrn76Title),
      showClose: true,
      onClose: _busy ? null : () => Navigator.pop(context),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppLayout.groupGap,
        children: [
          if (status.selected) _Vrn76Connection(status: status),
          if (status.selected && controlMessage != null) Text(controlMessage),
          if (status.controlStage == Vrn76ControlStage.ready)
            Text(l10n.vrn76ControlReady),
          if (_vrn76CanRetryReadings(status))
            TextButton(
              onPressed: _busy ? null : () => _run(receiver.retryControl),
              child: Text(l10n.vrn76RetryControl),
            ),
          if (status.phase == Vrn76Phase.connecting)
            TextButton(
              onPressed: () async {
                try {
                  await receiver.disconnect();
                } on PlatformException catch (error) {
                  if (mounted) setState(() => _error = error.code);
                }
              },
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
          if (_error case final code?)
            Text(
              _vrn76Error(l10n, code),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (!linked && !locked) ...[
            if (devices == null && _error == null)
              Text(l10n.vrn76LoadingDevices),
            if (devices?.isEmpty == true) Text(l10n.vrn76NoDevices),
            if (devices != null && devices.isNotEmpty)
              DropdownButtonFormField<int>(
                key: ValueKey(devices),
                initialValue: _device,
                isExpanded: true,
                itemHeight: null,
                decoration: InputDecoration(
                  labelText: l10n.vrn76Choose,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
                selectedItemBuilder: (context) => [
                  for (final device in devices)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Tooltip(
                        message: deviceName(device),
                        excludeFromSemantics: true,
                        child: Text(
                          deviceName(device),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
                items: [
                  for (final device in devices)
                    DropdownMenuItem(
                      value: device.id,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppLayout.controlHeight,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(deviceName(device)),
                        ),
                      ),
                    ),
                ],
                onChanged: _busy ? null : (id) => setState(() => _device = id),
              ),
            if ((devices == null || devices.isEmpty) &&
                (!_busy || devices != null))
              TextButton(
                onPressed: _busy ? null : _loadDevices,
                child: Text(l10n.retry),
              ),
          ],
          if (linked) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.vrn76Monitor),
              value: status.listening,
              onChanged: _busy
                  ? null
                  : (value) => _run(() => receiver.listen(value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.vrn76AllowLive),
              subtitle: Text(l10n.vrn76LiveHelp),
              value: status.allowRealtime,
              onChanged: _busy || locked ? null : receiver.authorizeRealtime,
            ),
          ],
          if (widget.realtimeRequested) ...[
            Text(
              '${l10n.setupRadioService} · ${configured == null
                  ? l10n.setupLoading
                  : configured
                  ? l10n.setupUnchecked
                  : l10n.setupNeedsConfig}',
            ),
            if (!locked && configured == false) const _Vrn76ModelAction(),
          ],
          if (widget.realtimeRequested && canRecord && !canStartRealtime)
            Text(l10n.vrn76RealtimeBeforeConnect),
          TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const _Vrn76Diagnostics()),
            ),
            child: Text(l10n.vrn76DiagnosticTitle),
          ),
          if (status.selected) ...[
            Text(l10n.vrn76CaptureNote),
            if (!locked)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await receiver.disconnect(phone: true);
                        if (context.mounted) Navigator.pop(context);
                      }),
                child: Text(l10n.vrn76UsePhone),
              ),
          ],
        ],
      ),
      actionPair: canRecord
          ? AppActionPair(
              secondaryLabel: linked ? l10n.vrn76Disconnect : connectLabel,
              onSecondary: linked ? disconnect : connectOnly,
              outlineSecondary: !linked,
              primaryLabel: linked
                  ? (widget.realtimeRequested && !canStartRealtime
                        ? l10n.recordOnly
                        : l10n.startRecording)
                  : l10n.vrn76ConnectRecord,
              onPrimary: linked
                  ? (_busy
                        ? null
                        : () => Navigator.pop(
                            context,
                            widget.realtimeRequested && !canStartRealtime
                                ? _Vrn76Start.localOnly
                                : _Vrn76Start.selectedMode,
                          ))
                  : (canConnect ? () => _connect(record: true) : null),
            )
          : null,
      actions: [
        if (!linked && controlActive)
          TextButton(onPressed: disconnect, child: Text(l10n.vrn76Disconnect)),
        if (linked && !locked && !canRecord)
          TextButton(onPressed: disconnect, child: Text(l10n.vrn76Disconnect)),
        if (!linked && !locked && !canRecord)
          FilledButton(onPressed: connectOnly, child: Text(connectLabel)),
      ],
    );
  }
}

class _Vrn76ModelAction extends StatelessWidget {
  const _Vrn76ModelAction();

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () =>
        _openCloudTask(context, ModelAssignmentTask.transcriptionStreaming),
    child: Text(context.l10n.vrn76SetRealtimeModel),
  );
}

class _Vrn76RealtimeNotice extends ConsumerWidget {
  const _Vrn76RealtimeNotice({this.warning, this.showReadiness = true});

  final String? warning;
  final bool showReadiness;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(vrn76StatusProvider).value;
    if (radio?.selected != true) return const SizedBox.shrink();
    final session = ref.watch(recordingSessionProvider);
    final locked = session.isProcessing || session.isRecording;
    final l = context.l10n;
    final reason =
        warning ??
        (!showReadiness || locked
            ? null
            : !_radioLinked(radio)
            ? 'vrn76_not_connected'
            : !radio!.allowRealtime
            ? 'vrn76_realtime_permission_needed'
            : ref.watch(streamingConfiguredProvider).asData?.value == false
            ? 'streaming_not_configured'
            : null);
    if (reason == null) return const SizedBox.shrink();
    final needsSetup = reason == 'streaming_not_configured';
    final needsBluetooth =
        reason == 'vrn76_not_connected' ||
        reason == 'vrn76_realtime_permission_needed' ||
        reason == 'streaming_connection_failed';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(switch (reason) {
          'streaming_not_configured' => l.vrn76RealtimeModelNeeded,
          'streaming_connection_failed' => l.vrn76RealtimeFailed,
          'vrn76_not_connected' => l.vrn76NotConnected,
          _ => _captureWarningLabel(context, reason),
        }),
        if (needsSetup && !locked) const _Vrn76ModelAction(),
        if (needsBluetooth && !locked)
          TextButton(
            onPressed: () => showDialog<_Vrn76Start>(
              context: context,
              builder: (_) =>
                  const _Vrn76Dialog(canRecord: false, realtimeRequested: true),
            ),
            child: Text(l.vrn76Title),
          ),
      ],
    );
  }
}

bool _vrn76CanRetryReadings(Vrn76Status status) =>
    status.controlStage == Vrn76ControlStage.partial ||
    (status.controlStage == Vrn76ControlStage.failed &&
        status.controlCode != 'control_model_or_protocol');

String? _vrn76ControlMessage(AppLocalizations l10n, Vrn76Status status) =>
    switch (status.controlStage) {
      Vrn76ControlStage.idle => l10n.vrn76ControlUnavailable,
      Vrn76ControlStage.connecting ||
      Vrn76ControlStage.identifying ||
      Vrn76ControlStage.reading => l10n.vrn76ControlWaiting,
      Vrn76ControlStage.partial => l10n.vrn76ControlPartial,
      Vrn76ControlStage.ready => null,
      Vrn76ControlStage.failed => switch (status.controlCode) {
        'control_model_or_protocol' => l10n.vrn76ControlUnrecognized,
        'permission_denied' ||
        'bluetooth_unavailable' ||
        'bluetooth_off' ||
        'device_not_paired' => _vrn76Error(l10n, status.controlCode!),
        _ => l10n.vrn76ControlFailed,
      },
    };

String _vrn76Error(AppLocalizations l10n, String code) => switch (code) {
  'bluetooth_unavailable' => l10n.vrn76Unsupported,
  'permission_denied' => l10n.vrn76Denied,
  'bluetooth_off' => l10n.vrn76Off,
  'sdp_failed' || 'sdp_timeout' => l10n.vrn76Busy,
  'device_not_paired' => l10n.vrn76Unpaired,
  'sbc_format' => l10n.vrn76DecodedGap,
  'link_lost' => l10n.vrn76Disconnected,
  _ => l10n.vrn76TryAgain,
};

class _Vrn76Connection extends StatelessWidget {
  const _Vrn76Connection({required this.status});
  final Vrn76Status status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            l10n.vrn76Source,
            style: Theme.of(
              context,
            ).textTheme.appCompactTitle.copyWith(height: 1.2),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            switch (status.phase) {
              Vrn76Phase.connecting => l10n.vrn76Connecting,
              Vrn76Phase.waiting => l10n.vrn76Waiting,
              Vrn76Phase.receiving => l10n.vrn76Receiving,
              _ => l10n.vrn76Disconnected,
            },
            style: Theme.of(
              context,
            ).textTheme.appSupporting.copyWith(height: 1.2),
          ),
        ),
        if (status.phase == Vrn76Phase.waiting ||
            status.phase == Vrn76Phase.receiving)
          LinearProgressIndicator(
            value: status.level,
            minHeight: 5,
            semanticsLabel: l10n.vrn76Connection,
          ),
        if (status.audioCode case final code? when code != 'link_lost')
          Text(_vrn76Error(l10n, code)),
      ],
    );
  }
}

class _Vrn76Readings extends ConsumerWidget {
  const _Vrn76Readings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(vrn76StatusProvider).value;
    if (status == null || !status.selected) return const SizedBox.shrink();
    final l10n = context.l10n;
    final hidden = ref.watch(_vrn76DisplayProvider).value ?? const <String>{};
    final labels = _vrn76ReadingLabels(l10n);
    final tuning = status.tuning;
    final controlMessage = _vrn76ControlMessage(l10n, status);
    final receiving = tuning?.receiving;
    final selected = tuning?.selected;
    final primary = receiving ?? selected;
    final alternate =
        receiving != null &&
        selected != null &&
        (receiving.frequencyHz != selected.frequencyHz ||
            receiving.number != selected.number);
    String channelNumber(Vrn76Channel channel) =>
        channel.number?.toString() ?? l10n.vrn76Vfo;
    final names = [
      ?primary?.name,
      if (alternate && selected.name != null)
        '${l10n.vrn76Selected} ${selected.name}',
    ];
    final battery = status.battery;
    final values = <String, String?>{
      'number': primary == null
          ? null
          : '${channelNumber(primary)}${alternate ? ' · ${l10n.vrn76Selected} ${channelNumber(selected)}' : ''}',
      'signal': status.signal == null ? null : '${status.signal}/15',
      'battery': battery?.percent != null
          ? '${battery!.percent}%'
          : battery?.level == null
          ? null
          : '${l10n.vrn76Level} ${battery!.level}',
      'name': names.isEmpty ? null : names.join(' · '),
      'side': tuning == null
          ? null
          : [
              if (tuning.selectedSide case final side?)
                '${l10n.vrn76Selected} $side',
              if (tuning.dualWatch) l10n.vrn76Dual,
              if (tuning.receivingSide case final side?)
                '${l10n.vrn76ActiveRx} $side'
              else if (tuning.dualWatch)
                l10n.vrn76RxUnknown,
            ].join(' · '),
      'updated': tuning == null
          ? null
          : DateFormat.Hms().format(tuning.time.toLocal()),
    };
    Widget reading(String key, IconData icon) {
      final label = labels[key]!;
      final value = values[key] ?? l10n.vrn76NoReading;
      final text = Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style:
            (key == 'signal' || key == 'battery'
                    ? Theme.of(context).textTheme.appCompactTitle
                    : Theme.of(context).textTheme.appSupporting)
                .appTabular
                .copyWith(height: 1.2),
      );
      return Tooltip(
        message: '$label · $value',
        excludeFromSemantics: true,
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              semanticLabel: label,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: key == 'name'
                  ? text
                  : FittedBox(
                      alignment: AlignmentDirectional.centerStart,
                      fit: BoxFit.scaleDown,
                      child: text,
                    ),
            ),
          ],
        ),
      );
    }

    return Column(
      spacing: hidden.containsAll({'name', 'number', 'updated'}) ? 6 : 2,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status.interrupted) _CockpitWarning(l10n.vrn76LinkGap),
        if (status.rejected > 0) _CockpitWarning(l10n.vrn76DecodedGap),
        if (status.audioCode case final code? when code != 'link_lost')
          _CockpitWarning(_vrn76Error(l10n, code)),
        if (!hidden.containsAll(const {
              'frequency',
              'number',
              'name',
              'side',
              'updated',
              'signal',
              'battery',
            }) &&
            controlMessage != null)
          Text(controlMessage),
        if (primary != null && !hidden.contains('frequency')) ...[
          Text(
            l10n.vrn76Frequency,
            style: Theme.of(context).textTheme.appSupporting,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${primary.mhz} MHz',
              style: Theme.of(context).textTheme.appMetricValue.appTabular,
            ),
          ),
          if (alternate)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${l10n.vrn76Selected} ${selected.mhz} MHz',
                style: Theme.of(context).textTheme.appSupporting.appTabular,
              ),
            ),
        ],
        if (!hidden.contains('signal') || !hidden.contains('battery'))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                if (!hidden.contains('signal'))
                  Expanded(child: reading('signal', Icons.signal_cellular_alt)),
                if (!hidden.contains('battery'))
                  Expanded(child: reading('battery', Icons.battery_std)),
              ],
            ),
          ),
        if (tuning != null)
          for (final entry in const {
            'number': Icons.numbers,
            'name': Icons.label_outline,
            'side': Icons.swap_vert,
            'updated': Icons.schedule,
          }.entries)
            if (!hidden.contains(entry.key)) reading(entry.key, entry.value),
      ],
    );
  }
}

class _Vrn76Bar extends StatelessWidget {
  const _Vrn76Bar({
    required this.status,
    required this.showConnection,
    required this.recording,
    required this.label,
    required this.elapsed,
  });
  final Vrn76Status status;
  final bool showConnection;
  final bool recording;
  final String label;
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final linked =
        status.phase == Vrn76Phase.receiving ||
        status.phase == Vrn76Phase.waiting;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          spacing: 8,
          children: [
            if (recording)
              Icon(
                Icons.fiber_manual_record,
                color: theme.colorScheme.error,
                size: 12,
              ),
            Text(label, style: theme.textTheme.appCompactTitle),
            if (recording)
              Text(
                _cockpitTime(elapsed),
                style: theme.textTheme.appMetricValue.appTabular,
              ),
            if (showConnection || status.interrupted) ...[
              Icon(
                linked ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                semanticLabel: l10n.vrn76Source,
              ),
              Text(switch (status.phase) {
                Vrn76Phase.receiving => 'VR-N76 · RX',
                Vrn76Phase.waiting => l10n.vrn76Waiting,
                Vrn76Phase.connecting => l10n.vrn76Connecting,
                _ => l10n.vrn76Disconnected,
              }),
              if (linked)
                SizedBox(
                  width: 64,
                  child: LinearProgressIndicator(
                    value: status.level,
                    semanticsLabel: l10n.vrn76Connection,
                    minHeight: 5,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Vrn76Sentence extends StatelessWidget {
  const _Vrn76Sentence({required this.segment, required this.latest});
  final TranscriptSegment segment;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final meta = [
      if (segment.speechStartOffset case final offset?) _cockpitTime(offset),
      if (segment.speaker == TranscriptSpeaker.self) l10n.cockpitSelf,
      if (segment.speaker == TranscriptSpeaker.other) l10n.cockpitOther,
      if (segment.speaker == TranscriptSpeaker.channelReceive ||
          segment.speaker == TranscriptSpeaker.radioUncertain ||
          segment.isRadioTransmitMarker)
        _radioOrSpeakerLabel(context, segment),
      if (!segment.isFinal) l10n.cockpitPartial,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (meta.isNotEmpty)
            Text(
              meta.join(' · '),
              style: theme.textTheme.appSupporting.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Text(
            segment.isRadioTransmitMarker
                ? '${_formatSpeechTimeline(segment)} · ${l10n.radioTransmitNoAudio}'
                : segment.text,
            style: latest
                ? theme.textTheme.appItemTitle
                : theme.textTheme.appBody.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
          ),
        ],
      ),
    );
  }
}

Map<String, QsoField<String>?> _vrn76PeerFields(
  QsoDraft? draft, {
  QsoField<String>? transmitPower,
}) => {
  'callsign': draft?.callsign,
  'qth': draft?.qth,
  'rig': draft?.rig,
  'antenna': draft?.antenna,
  'txPower': transmitPower,
  'received': draft?.receivedRst,
  'sent': draft?.sentRst,
};

class _Vrn76Peer extends ConsumerWidget {
  const _Vrn76Peer({
    required this.draft,
    this.transmitPower,
    this.provisionalSource,
  });
  final QsoDraft? draft;
  final QsoField<String>? transmitPower;
  final String? provisionalSource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final hidden = ref.watch(_vrn76DisplayProvider).value ?? const <String>{};
    final labels = _vrn76PeerLabels(l10n);
    final fields = _vrn76PeerFields(draft, transmitPower: transmitPower);
    Widget field(String key, {bool report = false}) {
      final field = fields[key];
      final label = labels[key]!;
      final value = field?.value.isNotEmpty == true ? field!.value : '—';
      final conflict =
          (field?.confidence ?? 1) < 0.5 && field?.sourceText != null;
      final provisional =
          provisionalSource != null &&
          field?.sourceText?.split('\n').contains(provisionalSource) == true;
      TextStyle? style(TextStyle? base) =>
          provisional ? base?.copyWith(fontStyle: FontStyle.italic) : base;
      return Tooltip(
        message: [
          '$label · $value',
          if (conflict) l10n.vrn76Conflict,
          if (provisional) l10n.cockpitPartial,
          ?field?.sourceText,
        ].join('\n'),
        excludeFromSemantics: true,
        child: Row(
          spacing: 5,
          children: [
            if (!report && key != 'callsign')
              Text(label, style: theme.textTheme.appSupporting),
            Expanded(
              child: report
                  ? FittedBox(
                      alignment: AlignmentDirectional.centerStart,
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 4,
                        children: [
                          Text(label, style: theme.textTheme.appSupporting),
                          Text(
                            value,
                            style: style(
                              theme.textTheme.appMetricValue.appTabular,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Text(
                      value,
                      maxLines: key == 'antenna' ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: style(
                        key == 'callsign'
                            ? theme.textTheme.appMetricValue.appMonospace
                            : theme.textTheme.appCompactTitle,
                      ),
                    ),
            ),
            if (conflict)
              Tooltip(
                message: '${l10n.vrn76Conflict}\n${field!.sourceText}',
                child: Icon(
                  Icons.help_outline,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.vrn76Counterparty, style: theme.textTheme.appSupporting),
        if (!hidden.contains('callsign')) field('callsign'),
        if (!hidden.containsAll({'received', 'sent'}))
          Row(
            spacing: 8,
            children: [
              for (final key in ['received', 'sent'])
                if (!hidden.contains(key))
                  Expanded(child: field(key, report: true)),
            ],
          ),
        for (final key in ['qth', 'rig', 'antenna'])
          if (!hidden.contains(key)) field(key),
        if (!hidden.contains('txPower') && transmitPower != null)
          field('txPower'),
      ],
    );
  }
}
