part of 'screens.dart';

final _localModelStatusProvider =
    FutureProvider.autoDispose<Map<String, Object?>>((ref) async {
      final speech = ref.watch(localSpeechServiceProvider);
      if (!speech.isAndroid) return {'supported': false};
      try {
        return await speech.modelStatus();
      } on MissingPluginException {
        return {'supported': false};
      }
    });

typedef _TaskConfiguration = ({
  ProviderProfile profile,
  AiModelOption? model,
  bool complete,
});

final _taskConfigurationProvider = FutureProvider.autoDispose
    .family<_TaskConfiguration?, ModelAssignmentTask>((ref, task) async {
      final assignments = ref.watch(modelAssignmentsProvider.future);
      final profiles = ref.watch(providerProfilesProvider.future);
      final models = ref.watch(modelOptionsProvider.future);
      final streamingConfigured =
          task == ModelAssignmentTask.transcriptionStreaming
          ? ref.watch(streamingConfiguredProvider.future)
          : null;
      final assigned = await assignments;
      final assignment =
          assigned.where((value) => value.task == task).firstOrNull ??
          (streamingConfigured != null && await streamingConfigured
              ? assigned
                    .where(
                      (value) =>
                          value.task == ModelAssignmentTask.transcription,
                    )
                    .firstOrNull
              : null);
      final profile = (await profiles)
          .where((profile) => profile.id == assignment?.providerId)
          .firstOrNull;
      final model = (await models)
          .where(
            (model) =>
                model.id == assignment?.modelId &&
                model.providerId == profile?.id,
          )
          .firstOrNull;
      if (profile == null) return null;
      final descriptor = descriptorFor(AiProvider.fromKey(profile.type));
      final url = _profileSetupUrl(profile, descriptor);
      return (
        profile: profile,
        model: model,
        complete: streamingConfigured != null
            ? await streamingConfigured
            : descriptor.supportsTask(task) &&
                  model?.supports(task.capability) == true &&
                  _validSetupUrl(url) &&
                  (profile.hasApiKey || !_usesDefaultSetupUrl(descriptor, url)),
      );
    });

String _profileSetupUrl(
  ProviderProfile profile,
  ProviderDescriptor descriptor,
) => _blankToNull(profile.baseUrl ?? '') ?? descriptor.defaultBaseUrl;

bool _usesDefaultSetupUrl(ProviderDescriptor descriptor, String url) {
  final normalized = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  return normalized == descriptor.defaultBaseUrl;
}

bool _validSetupUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return false;
  }
  final host = uri.host;
  return uri.scheme == 'https' ||
      (uri.scheme == 'http' &&
          (host == 'localhost' ||
              host == '10.0.2.2' ||
              InternetAddress.tryParse(host)?.isLoopback == true));
}

String _setupTaskLabel(AppLocalizations l, ModelAssignmentTask task) =>
    switch (task) {
      ModelAssignmentTask.transcription => l.cloudTranscription,
      ModelAssignmentTask.transcriptionStreaming => l.liveCaptions,
      ModelAssignmentTask.structuring => l.optionalLogAi,
    };

String _setupTaskHelp(AppLocalizations l, ModelAssignmentTask task) =>
    switch (task) {
      ModelAssignmentTask.transcription => l.setupCloudAudio,
      ModelAssignmentTask.transcriptionStreaming => l.setupLiveAudio,
      ModelAssignmentTask.structuring => l.optionalLogAiHelp,
    };

void _refreshCloudSetup(WidgetRef ref) {
  ref.invalidate(providerProfilesProvider);
  ref.invalidate(modelOptionsProvider);
  ref.invalidate(modelAssignmentsProvider);
}

Future<void> _openCloudTask(BuildContext context, ModelAssignmentTask task) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _CloudTaskScreen(task: task)),
    );

Future<void> _chooseRecordingMode(
  BuildContext context,
  WidgetRef ref,
  TranscriptionMode mode,
) async {
  try {
    await ref.read(appSettingsProvider.notifier).setTranscriptionMode(mode);
  } catch (_) {
    if (context.mounted) showTopNotice(context, context.l10n.setupSaveFailed);
  }
}

class _RecordingSetupScreen extends ConsumerWidget {
  const _RecordingSetupScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final selected = ref.watch(transcriptionModeProvider);
    final local = ref.watch(_localModelStatusProvider);
    final localReady = local.asData?.value['installed'] == true;
    final recorder = ref.watch(recordingSessionProvider);
    final locked = recorder.isRecording || recorder.isProcessing;
    final recordOnly = selected == TranscriptionMode.recordOnly;
    final onDevice = selected == TranscriptionMode.localAfterQso;
    void openLocal() => unawaited(_openLocalSetup(context, ref));

    return Scaffold(
      appBar: AppBar(title: Text(l.recordingSetup)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: AppLayout.settingsPagePadding,
          children: [
            Material(
              color: theme.colorScheme.surface,
              shape: theme.cardTheme.shape,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SetupRow(
                    icon: Icons.mic_none,
                    title: l.recordOnly,
                    selected: recordOnly,
                    status: recordOnly ? null : l.setupCanUse,
                    detail: l.setupLocalAudio,
                    action: recordOnly ? null : l.setupUseShort,
                    useAction: !recordOnly,
                    onTap: locked || recordOnly
                        ? null
                        : () => _chooseRecordingMode(
                            context,
                            ref,
                            TranscriptionMode.recordOnly,
                          ),
                  ),
                  const Divider(height: 1),
                  _SetupRow(
                    icon: Icons.smartphone,
                    title: l.deviceTranscription,
                    selected: onDevice,
                    status: local.when(
                      data: (status) => _deviceSetupLabel(l, status, selected),
                      error: (_, _) => l.setupLoadFailed,
                      loading: () => l.setupDeviceLoading,
                    ),
                    detail: l.setupDeviceAudioShort,
                    action: localReady && !onDevice
                        ? l.setupUseShort
                        : localReady
                        ? l.setupManageShort
                        : l.setupInstallShort,
                    onTap: locked
                        ? null
                        : localReady && !onDevice
                        ? () => _chooseRecordingMode(
                            context,
                            ref,
                            TranscriptionMode.localAfterQso,
                          )
                        : openLocal,
                    useAction: localReady && !onDevice,
                    extraAction: !locked && localReady && !onDevice
                        ? openLocal
                        : null,
                    extraLabel: l.setupManageLocal,
                  ),
                  const Divider(height: 1),
                  _CloudSetupRow(
                    task: ModelAssignmentTask.transcription,
                    mode: TranscriptionMode.afterQso,
                    icon: Icons.cloud_outlined,
                    selected: selected == TranscriptionMode.afterQso,
                    locked: locked,
                  ),
                  const Divider(height: 1),
                  _CloudSetupRow(
                    task: ModelAssignmentTask.transcriptionStreaming,
                    mode: TranscriptionMode.streaming,
                    icon: Icons.closed_caption_outlined,
                    selected: selected == TranscriptionMode.streaming,
                    locked: locked,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppLayout.groupGap),
            Material(
              color: theme.colorScheme.surface,
              shape: theme.cardTheme.shape,
              clipBehavior: Clip.antiAlias,
              child: _CloudSetupRow(
                task: ModelAssignmentTask.structuring,
                icon: Icons.auto_awesome_outlined,
                selected: false,
                locked: locked,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: locked
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const AiModelSettingsScreen(),
                        ),
                      ),
                child: Text(l.providerManagement),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.status,
    required this.detail,
    required this.action,
    required this.onTap,
    this.service,
    this.useAction = false,
    this.extraAction,
    this.extraLabel,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final String? status;
  final String detail;
  final String? action;
  final VoidCallback? onTap;
  final String? service;
  final bool useAction;
  final VoidCallback? extraAction;
  final String? extraLabel;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadata = theme.textTheme.appMetadata.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Ink(
      color: selected ? colors.primaryContainer.withAlpha(70) : null,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              selected: selected,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppLayout.controlHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      12,
                      AppLayout.smallGap,
                      extraAction == null ? 12 : 4,
                      AppLayout.smallGap,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            icon,
                            size: 20,
                            color: selected
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: AppLayout.smallGap),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 3,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          title,
                                          style: theme.textTheme.appItemTitle,
                                        ),
                                        if (selected)
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: colors.primaryContainer,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              child: Text(
                                                l.setupCurrentShort,
                                                style: theme
                                                    .textTheme
                                                    .appMetadata
                                                    .copyWith(
                                                      color: colors
                                                          .onPrimaryContainer,
                                                    ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (action case final label?
                                      when onTap != null) ...[
                                    const SizedBox(width: AppLayout.smallGap),
                                    Text(
                                      label,
                                      style: theme.textTheme.appCompactTitle
                                          .copyWith(
                                            color: useAction || !selected
                                                ? colors.primary
                                                : colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                              if (status != null || service != null)
                                Wrap(
                                  spacing: AppLayout.smallGap,
                                  runSpacing: 2,
                                  children: [
                                    if (status case final text?)
                                      Text(text, style: metadata),
                                    if (service case final text?)
                                      Text(text, style: metadata),
                                  ],
                                ),
                              Text(
                                detail,
                                style: theme.textTheme.appSupporting.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (extraAction != null)
            IconButton(
              tooltip: extraLabel,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: extraAction,
              icon: const Icon(Icons.tune, size: 20),
            ),
        ],
      ),
    );
  }
}

class _CloudSetupRow extends ConsumerWidget {
  const _CloudSetupRow({
    required this.task,
    this.mode,
    required this.icon,
    required this.selected,
    required this.locked,
  });

  final ModelAssignmentTask task;
  final TranscriptionMode? mode;
  final IconData icon;
  final bool selected;
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final configuration = ref.watch(_taskConfigurationProvider(task));
    final config = configuration.asData?.value;
    final ready = config?.complete == true;
    final canSelect = ready && !selected && mode != null;
    void manage() => unawaited(_openCloudTask(context, task));

    return _SetupRow(
      icon: icon,
      title: _setupTaskLabel(l, task),
      selected: selected,
      status: configuration.when(
        data: (value) => ready
            ? l.setupUnchecked
            : task == ModelAssignmentTask.structuring && value == null
            ? l.setupAiOff
            : l.setupNeedsConfig,
        error: (_, _) => l.setupLoadFailed,
        loading: () => l.setupLoading,
      ),
      service: config?.profile.name,
      detail: switch (task) {
        ModelAssignmentTask.transcription => l.setupCloudAudioShort,
        ModelAssignmentTask.transcriptionStreaming => l.setupLiveAudioShort,
        ModelAssignmentTask.structuring => l.setupAiAudioShort,
      },
      action: canSelect
          ? l.setupUseShort
          : ready
          ? l.setupChangeShort
          : l.setupSetUpShort,
      useAction: canSelect,
      onTap: locked
          ? null
          : canSelect
          ? () => _chooseRecordingMode(context, ref, mode!)
          : manage,
      extraAction: !locked && canSelect ? manage : null,
      extraLabel: l.setupManageTask(_setupTaskLabel(l, task)),
    );
  }
}

String _cloudSetupStatus(
  AppLocalizations l,
  AsyncValue<_TaskConfiguration?> status,
) => status.when(
  data: (config) => config?.complete == true
      ? '${config!.profile.name} · ${l.setupUnchecked}'
      : l.setupNeedsConfig,
  error: (_, _) => l.setupLoadFailed,
  loading: () => l.setupLoading,
);

String _deviceSetupLabel(
  AppLocalizations l,
  Map<String, Object?> status,
  TranscriptionMode selected,
) {
  if (status['supported'] != true) return l.localAsrUnsupported;
  if (status['operation'] == 'verify' ||
      status['transferStage'] == 'verifying' && status['operation'] != null) {
    return l.setupDeviceVerify;
  }
  if (status['operation'] == 'import') return l.setupDeviceImport;
  if (status['operation'] == 'download') return l.localAsrDownload;
  if (status['installed'] == true) {
    return selected == TranscriptionMode.localAfterQso
        ? l.setupDeviceReady
        : l.setupDeviceInstalledIdle;
  }
  if ((status['transferError'] as String?)?.startsWith('local_asr_download') ==
      true) {
    return l.setupDeviceFailed;
  }
  return l.localAsrNotInstalled;
}

class _CloudTaskScreen extends ConsumerWidget {
  const _CloudTaskScreen({required this.task});

  final ModelAssignmentTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final status = ref.watch(_taskConfigurationProvider(task));
    final profiles = ref.watch(providerProfilesProvider);
    final models = ref.watch(modelOptionsProvider);
    final configs = profiles.asData?.value;
    final options = models.asData?.value;
    final failed = status.hasError || profiles.hasError || models.hasError;
    return Scaffold(
      appBar: AppBar(title: Text(_setupTaskLabel(l, task))),
      body: failed
          ? Center(
              child: TextButton(
                onPressed: () => _refreshCloudSetup(ref),
                child: Text('${l.setupLoadFailed} ${l.retry}'),
              ),
            )
          : configs == null || options == null || status.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _CloudTaskForm(
              task: task,
              current: status.asData?.value,
              profiles: configs,
              models: options,
            ),
    );
  }
}

class _CloudTaskForm extends ConsumerStatefulWidget {
  const _CloudTaskForm({
    required this.task,
    required this.current,
    required this.profiles,
    required this.models,
  });

  final ModelAssignmentTask task;
  final _TaskConfiguration? current;
  final List<ProviderProfile> profiles;
  final List<AiModelOption> models;

  @override
  ConsumerState<_CloudTaskForm> createState() => _CloudTaskFormState();
}

class _CloudTaskFormState extends ConsumerState<_CloudTaskForm> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  final _model = TextEditingController();
  final _key = TextEditingController();
  ProviderProfile? _profile;
  ProviderDescriptor? _descriptor;
  String? _choice;
  String? _error;
  String? _probeResult;
  bool _advanced = false;
  bool _busy = false;
  bool _keyInvalidated = false;

  bool get _live => widget.task == ModelAssignmentTask.transcriptionStreaming;
  bool get _structuring => widget.task == ModelAssignmentTask.structuring;
  bool get _requiresKey =>
      _live || _usesDefaultSetupUrl(_descriptor!, _url.text.trim());

  List<ProviderDescriptor> get _providers => selectableProviders
      .where((provider) => provider.supportsTask(widget.task))
      .toList();

  List<ProviderProfile> get _profiles => widget.profiles.where((profile) {
    final descriptor = descriptorFor(AiProvider.fromKey(profile.type));
    return descriptor.supportsTask(widget.task) &&
        (!_live ||
            _profileSetupUrl(profile, descriptor) == descriptor.defaultBaseUrl);
  }).toList();

  bool get _reuseKey {
    final profile = _profile;
    return !_keyInvalidated &&
        profile != null &&
        profile.hasApiKey &&
        _url.text.trim() == _profileSetupUrl(profile, _descriptor!) &&
        _key.text.trim().isEmpty;
  }

  @override
  void initState() {
    super.initState();
    final current = widget.current?.profile;
    final selected =
        _profiles.where((profile) => profile.id == current?.id).firstOrNull ??
        (_profiles.length == 1 ? _profiles.single : null);
    if (selected != null) {
      _select(selected.id);
    } else if (_providers.length == 1) {
      _select('new:${_providers.single.provider.name}');
    }
  }

  void _select(String choice) {
    _choice = choice;
    _profile = _profiles.where((profile) => profile.id == choice).firstOrNull;
    final profile = _profile;
    final descriptor = descriptorFor(
      AiProvider.fromKey(profile?.type ?? choice.substring(4)),
    );
    _descriptor = descriptor;
    _name.text = profile?.name ?? descriptor.displayName;
    _url.text = profile == null
        ? descriptor.defaultBaseUrl
        : _profileSetupUrl(profile, descriptor);
    _model.text =
        widget.current?.profile.id == profile?.id &&
            widget.current?.model?.supports(widget.task.capability) == true
        ? widget.current!.model!.name
        : _savedModels.firstOrNull?.name ??
              descriptor.defaultModelFor(widget.task) ??
              '';
    _key.clear();
    _keyInvalidated = false;
    _error = null;
    _probeResult = null;
  }

  Iterable<AiModelOption> get _savedModels => widget.models.where(
    (model) =>
        model.providerId == _profile?.id &&
        model.supports(widget.task.capability),
  );

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  void _changed() {
    if (_error != null || _probeResult != null) {
      setState(() {
        _error = null;
        _probeResult = null;
      });
    }
  }

  bool _validate() {
    final l = context.l10n;
    final error = _descriptor == null
        ? l.setupChooseService
        : _name.text.trim().isEmpty
        ? l.providerRequiredFields
        : !_validSetupUrl(_url.text.trim())
        ? l.stationServiceUrl
        : _model.text.trim().isEmpty
        ? l.modelRequiredFields
        : _requiresKey && !_reuseKey && _key.text.trim().isEmpty
        ? l.setupKeyNeeded
        : null;
    if (error != null) {
      setState(() {
        _error = error;
        if (error != l.setupChooseService && error != l.setupKeyNeeded) {
          _advanced = true;
        }
      });
    }
    return error == null;
  }

  Future<void> _save() async {
    if (_busy || !_validate()) return;
    final profile = _profile;
    final descriptor = _descriptor!;
    final url = _url.text.trim();
    final model = _model.text.trim();
    final name = _name.text.trim();
    final reuseKey = _reuseKey;
    final sameEndpoint =
        profile != null && url == _profileSetupUrl(profile, descriptor);
    final id = sameEndpoint
        ? profile.id
        : 'provider-${DateTime.now().toUtc().microsecondsSinceEpoch}';
    final assignment = ModelAssignment(
      task: widget.task,
      providerId: id,
      modelId: '$id:$model',
    );
    await _commit(
      () => ref
          .read(providerRepositoryProvider)
          .saveConfiguration(
            id: id,
            name: name,
            provider: descriptor.provider,
            baseUrl: url,
            apiKey: _blankToNull(_key.text),
            reuseKey: reuseKey,
            models: [
              (
                name: model,
                capabilities: {
                  widget.task.capability,
                  if (_structuring) ModelCapability.text,
                },
              ),
            ],
            assignment: assignment,
          ),
    );
  }

  Future<void> _commit(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = context.l10n.setupSaveFailed;
          _busy = false;
        });
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    _refreshCloudSetup(ref);
  }

  Future<void> _probe() async {
    if (_busy || !_validate()) return;
    setState(() => _busy = true);
    final choice = await _confirmProviderProbe(context);
    if (!mounted) return;
    if (!choice) {
      setState(() => _busy = false);
      return;
    }
    final l = context.l10n;
    try {
      final saved = _reuseKey
          ? await ref
                .read(providerRepositoryProvider)
                .findConnection(_profile!.id)
          : null;
      if (_reuseKey &&
          (saved?.hasApiKey != true ||
              saved?.type != _descriptor!.provider.name ||
              (_blankToNull(saved?.baseUrl ?? '') ??
                      _descriptor!.defaultBaseUrl) !=
                  _url.text.trim())) {
        throw StateError('credential_changed');
      }
      await ref
          .read(providerStructuringClientProvider)
          .probe(
            descriptor: _descriptor!,
            baseUrl: _url.text.trim(),
            apiKey: saved?.apiKey ?? _blankToNull(_key.text),
            modelName: _model.text.trim(),
          );
      if (mounted) setState(() => _probeResult = l.setupChecked);
    } catch (error) {
      if (mounted) setState(() => _probeResult = _providerProbeError(l, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final configured = widget.current?.complete == true;
    return PopScope(
      canPop: !_busy,
      child: _SettingsFormTheme(
        child: ListView(
          padding: AppLayout.settingsPagePadding,
          children: [
            Text(_setupTaskHelp(l, widget.task)),
            if (widget.current case final current?) ...[
              const SizedBox(height: AppLayout.smallGap),
              Text(l.setupSelectedService(current.profile.name)),
              Text(configured ? l.setupUnchecked : l.setupNeedsConfig),
            ],
            const SizedBox(height: AppLayout.groupGap),
            _SettingsPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppLayout.groupGap,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _choice,
                    isExpanded: true,
                    itemHeight: null,
                    decoration: InputDecoration(
                      labelText: l.setupChooseService,
                    ),
                    items: [
                      for (final profile in _profiles)
                        DropdownMenuItem(
                          value: profile.id,
                          child: Text(
                            profile.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      for (final provider in _providers)
                        DropdownMenuItem(
                          value: 'new:${provider.provider.name}',
                          child: Text(
                            l.setupNewService(provider.displayName),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (choice) {
                            if (choice != null && choice != _choice) {
                              setState(() => _select(choice));
                            }
                          },
                  ),
                  if (_descriptor != null) ...[
                    TextField(
                      controller: _key,
                      enabled: !_busy,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      onChanged: (_) => _changed(),
                      decoration: InputDecoration(
                        labelText: l.apiKey,
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        hintText: _reuseKey ? l.setupSavedKey : null,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _advanced = !_advanced),
                      icon: Icon(_advanced ? Icons.expand_less : Icons.tune),
                      label: Text(l.setupAdvanced),
                    ),
                    if (_advanced) ...[
                      if (!_live)
                        TextField(
                          controller: _url,
                          enabled: !_busy,
                          keyboardType: TextInputType.url,
                          onChanged: (_) => setState(() {
                            _key.clear();
                            _keyInvalidated = true;
                            _error = null;
                            _probeResult = null;
                          }),
                          decoration: InputDecoration(labelText: l.baseUrl),
                        ),
                      if (!_live) Text(l.setupProviderChanged),
                      TextField(
                        controller: _name,
                        enabled: !_busy,
                        onChanged: (_) => _changed(),
                        decoration: InputDecoration(labelText: l.displayName),
                      ),
                      TextField(
                        controller: _model,
                        enabled: !_busy,
                        onChanged: (_) => _changed(),
                        decoration: InputDecoration(labelText: l.modelName),
                      ),
                      Text(l.setupModelAdvancedHint),
                      if (_savedModels.isNotEmpty)
                        Wrap(
                          spacing: AppLayout.smallGap,
                          children: [
                            for (final model in _savedModels)
                              ActionChip(
                                label: Text(model.name),
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                        _model.text = model.name;
                                        _probeResult = null;
                                        _error = null;
                                      }),
                              ),
                          ],
                        ),
                    ],
                    if (_error case final error?)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(l.confirmAndSave),
                    ),
                    if (_structuring) ...[
                      OutlinedButton(
                        onPressed: _busy ? null : _probe,
                        child: Text(l.testConnection),
                      ),
                      if (_probeResult case final result?) Text(result),
                    ] else
                      Text(l.setupNoSafeProbe),
                  ],
                ],
              ),
            ),
            if (_structuring && widget.current != null)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _commit(
                        () => ref
                            .read(modelAssignmentRepositoryProvider)
                            .clearAssignment(widget.task),
                      ),
                child: Text(l.setupDisableAi),
              ),
          ],
        ),
      ),
    );
  }
}

Future<bool> _confirmProviderProbe(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l = dialogContext.l10n;
        return _AppDialog(
          title: Text(l.testConnection),
          content: Text(l.stationServiceProbeDetail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                MaterialLocalizations.of(dialogContext).cancelButtonLabel,
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l.testConnection),
            ),
          ],
        );
      },
    ) ??
    false;

String _providerProbeError(AppLocalizations l, Object error) =>
    switch (error is StateError ? error.message : '') {
      'connection_test_failed:401' ||
      'connection_test_failed:403' => l.stationServiceDenied,
      'connection_test_failed:429' => l.stationServiceRate,
      'connection_test_failed:400' ||
      'connection_test_failed:404' => l.stationServiceModel,
      _ => l.stationServiceUnavailable,
    };
typedef _RecordSetupAction = ({
  String label,
  IconData icon,
  Future<void> Function() onPressed,
});

Future<void> _openLocalSetup(BuildContext context, WidgetRef ref) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const _LocalSpeechSettingsScreen()),
  );
  if (context.mounted) ref.invalidate(_localModelStatusProvider);
}

bool _radioLinked(Vrn76Status? radio) =>
    radio?.phase == Vrn76Phase.waiting || radio?.phase == Vrn76Phase.receiving;

_RecordSetupAction? _recordSetupAction(
  BuildContext context,
  WidgetRef ref,
  TranscriptionMode mode, {
  bool watch = true,
}) {
  final l = context.l10n;
  final radio =
      (watch ? ref.watch(vrn76StatusProvider) : ref.read(vrn76StatusProvider))
          .value;
  if (mode == TranscriptionMode.recordOnly ||
      (mode == TranscriptionMode.afterQso && radio?.selected == true)) {
    return null;
  }
  if (mode == TranscriptionMode.localAfterQso) {
    final status = watch
        ? ref.watch(_localModelStatusProvider)
        : ref.read(_localModelStatusProvider);
    return status.asData?.value['installed'] == true
        ? null
        : (
            label: l.setupAvailableActions,
            icon: Icons.smartphone,
            onPressed: () => _openLocalSetup(context, ref),
          );
  }
  final task = mode == TranscriptionMode.streaming
      ? ModelAssignmentTask.transcriptionStreaming
      : ModelAssignmentTask.transcription;
  final config = watch
      ? ref.watch(_taskConfigurationProvider(task))
      : ref.read(_taskConfigurationProvider(task));
  if (config.asData?.value?.complete != true) {
    return (
      label: l.setupAvailableActions,
      icon: Icons.settings_voice_outlined,
      onPressed: () => _openCloudTask(context, task),
    );
  }
  if (mode == TranscriptionMode.streaming &&
      radio?.selected == true &&
      (!_radioLinked(radio) || radio?.allowRealtime != true)) {
    return (
      label: _radioLinked(radio) ? l.setupRadioAllow : l.setupRadioConnect,
      icon: Icons.bluetooth,
      onPressed: () async {
        await showDialog<_Vrn76Start>(
          context: context,
          builder: (_) =>
              const _Vrn76Dialog(canRecord: false, realtimeRequested: true),
        );
      },
    );
  }
  return null;
}

Future<void> _startSelectedRecording(
  BuildContext context,
  WidgetRef ref,
  TranscriptionMode mode,
) async {
  final setup = _recordSetupAction(context, ref, mode, watch: false);
  if (setup != null) {
    await setup.onPressed();
    return;
  }
  await ref.read(qsoCaptureProvider.notifier).startRecordingQso(mode: mode);
}

class _RecordSetupSummary extends ConsumerWidget {
  const _RecordSetupSummary({required this.mode});

  final TranscriptionMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final radio = ref.watch(vrn76StatusProvider).value;
    final isRadio = radio?.selected == true;
    final String status;
    final String help;
    if (mode == TranscriptionMode.recordOnly) {
      status = l.setupCanUse;
      help = l.setupLocalAudio;
    } else if (mode == TranscriptionMode.localAfterQso) {
      final localStatus = ref.watch(_localModelStatusProvider);
      status = localStatus.when(
        data: (value) => _deviceSetupLabel(l, value, mode),
        error: (_, _) => l.setupLoadFailed,
        loading: () => l.setupDeviceLoading,
      );
      help = l.setupDeviceHelp;
    } else if (mode == TranscriptionMode.afterQso && isRadio) {
      status = l.setupCanUse;
      help = l.setupRadioAfter;
    } else {
      final live = mode == TranscriptionMode.streaming;
      final task = live
          ? ModelAssignmentTask.transcriptionStreaming
          : ModelAssignmentTask.transcription;
      final config = ref.watch(_taskConfigurationProvider(task));
      status = _cloudSetupStatus(l, config);
      help = _setupTaskHelp(l, task);
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppLayout.smallGap),
      child: _SettingsPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppLayout.smallGap,
          children: [
            Text(status, style: Theme.of(context).textTheme.appMetadata),
            if (mode == TranscriptionMode.streaming && isRadio)
              Wrap(
                spacing: AppLayout.smallGap,
                runSpacing: 4,
                children: [
                  Text(
                    _radioLinked(radio)
                        ? l.setupRadioLinked
                        : l.setupRadioDisconnected,
                  ),
                  Text(
                    radio!.allowRealtime && _radioLinked(radio)
                        ? l.setupRadioAuthorized
                        : l.setupRadioNotAuthorized,
                  ),
                ],
              ),
            Text(help, style: Theme.of(context).textTheme.appSupporting),
          ],
        ),
      ),
    );
  }
}
