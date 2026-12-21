part of 'screens.dart';

const _localModelFile = 'ggml-tiny-q5_1.bin';
const _localModelSource =
    'https://huggingface.co/ggerganov/whisper.cpp/blob/'
    'c521a4b02f422512d734391fdf08bb08c0862f68/$_localModelFile';
const _localModelLicense =
    'https://github.com/openai/whisper/blob/main/LICENSE';
const _localEngineLicense =
    'https://github.com/ggml-org/whisper.cpp/blob/'
    '96ec4d9823e9d0211944172da35f9f29134af990/LICENSE';

class _LocalSpeechSettingsScreen extends ConsumerStatefulWidget {
  const _LocalSpeechSettingsScreen();

  @override
  ConsumerState<_LocalSpeechSettingsScreen> createState() =>
      _LocalSpeechSettingsScreenState();
}

class _LocalSpeechSettingsScreenState
    extends ConsumerState<_LocalSpeechSettingsScreen> {
  Map<String, Object?>? _status;
  String? _action;
  String? _error;
  String? _completed;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (!ref.read(localSpeechServiceProvider).isAndroid) return;
    unawaited(_refresh());
    _poll = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (_action != null || _status?['operation'] != null) {
        unawaited(_refresh());
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final status = await ref.read(localSpeechServiceProvider).modelStatus();
      if (mounted) setState(() => _status = status);
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.code);
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'local_asr_unsupported');
    }
  }

  Future<void> _manage(String action) async {
    if (_action != null) return;
    setState(() {
      _action = action;
      _error = null;
      _completed = null;
    });
    try {
      final done = await ref
          .read(localSpeechServiceProvider)
          .manageModel(action);
      if (mounted && done) setState(() => _completed = action);
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.code);
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'local_asr_unsupported');
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) {
          setState(() => _action = null);
          ref.invalidate(_localModelStatusProvider);
        }
      }
    }
  }

  Future<void> _copyDiagnostics() async {
    final status = _status;
    final error = _error ?? status?['transferError'];
    await Clipboard.setData(
      ClipboardData(
        text: [
          _localModelFile,
          'installed=${status?['installed'] == true}',
          'stage=${status?['transferStage'] ?? 'unknown'}',
          'http_status=${status?['httpStatus'] ?? 'unknown'}',
          'redirects=${status?['redirects'] ?? 0}',
          'received_bytes=${status?['receivedBytes'] ?? 0}',
          'error=${error ?? 'none'}',
        ].join('\n'),
      ),
    );
    if (mounted) showTopNotice(context, context.l10n.vrn76Copied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final supported = _status?['supported'] == true;
    final installed = _status?['installed'] == true;
    final running = _status?['operation'] as String?;
    final busy = _action != null || running != null;
    final transferring = running == 'download' || running == 'import';
    final expected = _status?['expectedBytes'] as int? ?? 32152673;
    final bytes = _status?['bytes'] as int? ?? 0;
    final received = _status?['receivedBytes'] as int? ?? 0;
    final format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    final mode = ref.watch(transcriptionModeProvider);
    final recorder = ref.watch(recordingSessionProvider);
    final locked = recorder.isRecording || recorder.isProcessing;
    final enable = installed && mode != TranscriptionMode.localAfterQso;
    final downloadFailed = _error?.startsWith('local_asr_download') == true;
    final canManage = supported && !busy && !locked;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deviceTranscription)),
      body: ListView(
        padding: AppLayout.settingsPagePadding,
        children: [
          Text(l10n.setupDeviceHelp),
          Text(l10n.setupLocalAudio),
          const SizedBox(height: AppLayout.groupGap),
          _SettingsPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppLayout.smallGap,
              children: [
                Text(switch ((_action, _status, downloadFailed)) {
                  ('verify', _, _) => l10n.setupDeviceVerify,
                  ('import', _, _) => l10n.setupDeviceImport,
                  (_, _, true) => l10n.setupDeviceFailed,
                  (_, final status?, _) => _deviceSetupLabel(
                    l10n,
                    status,
                    mode,
                  ),
                  _ when !ref.watch(localSpeechServiceProvider).isAndroid =>
                    l10n.localAsrUnsupported,
                  _ => l10n.setupDeviceLoading,
                }, style: Theme.of(context).textTheme.appItemTitle),
                if (supported && !installed)
                  Text(l10n.localAsrRequirements(format.format(expected))),
                if (busy) ...[
                  LinearProgressIndicator(
                    value: transferring
                        ? (received / expected).clamp(0.0, 1.0)
                        : null,
                  ),
                  if (transferring) ...[
                    Text(
                      l10n.localAsrProgress(
                        format.format(received),
                        format.format(expected),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref
                          .read(localSpeechServiceProvider)
                          .manageModel('cancel'),
                      child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel,
                      ),
                    ),
                  ],
                ],
                if (_error case final error?)
                  Text(
                    _errorLabel(context, error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (_completed case final action?)
                  Text(switch (action) {
                    'download' || 'import' => l10n.localAsrInstallSuccess,
                    'verify' => l10n.localAsrVerifySuccess,
                    _ => l10n.localAsrDeleteSuccess,
                  }),
                if (_status == null && _error != null)
                  TextButton(onPressed: _refresh, child: Text(l10n.retry)),
                if (supported)
                  Wrap(
                    spacing: AppLayout.smallGap,
                    runSpacing: AppLayout.smallGap,
                    children: [
                      if (!installed)
                        FilledButton(
                          onPressed: canManage
                              ? () => _manage('download')
                              : null,
                          child: Text(
                            downloadFailed ? l10n.retry : l10n.localAsrDownload,
                          ),
                        ),
                      if (enable)
                        FilledButton(
                          onPressed: canManage
                              ? () => _chooseRecordingMode(
                                  context,
                                  ref,
                                  TranscriptionMode.localAfterQso,
                                )
                              : null,
                          child: Text(l10n.setupEnableDevice),
                        ),
                      if (installed)
                        OutlinedButton(
                          onPressed: canManage ? () => _manage('verify') : null,
                          child: Text(l10n.localAsrVerify),
                        ),
                      OutlinedButton(
                        onPressed: canManage ? () => _manage('import') : null,
                        child: Text(l10n.localAsrImport),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (supported)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(l10n.setupAdvanced),
              children: [
                _SettingsPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppLayout.smallGap,
                    children: [
                      const Text(_localModelFile),
                      if (installed)
                        Text(l10n.localAsrInstalled(format.format(bytes))),
                      const _LocalSpeechSources(),
                      Wrap(
                        spacing: AppLayout.smallGap,
                        children: [
                          if (installed)
                            TextButton(
                              onPressed: canManage
                                  ? () => _manage('download')
                                  : null,
                              child: Text(l10n.localAsrDownloadAgain),
                            ),
                          if (_status?['transferStage'] != null ||
                              _error != null)
                            TextButton(
                              onPressed: _copyDiagnostics,
                              child: Text(l10n.localAsrCopyDiagnostics),
                            ),
                          if (installed)
                            TextButton(
                              onPressed: canManage
                                  ? () => _manage('delete')
                                  : null,
                              child: Text(l10n.localAsrDelete),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LocalSpeechSources extends StatelessWidget {
  const _LocalSpeechSources();

  Future<void> _open(BuildContext context, String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on PlatformException {
      // Keep the source and license summary available in the app.
    }
    if (context.mounted) {
      showTopNotice(context, context.l10n.localAsrLinkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: AppLayout.smallGap),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(l10n.localAsrSources),
      children: [
        Text(l10n.localAsrModelAttribution),
        const SizedBox(height: AppLayout.smallGap),
        Text(l10n.localAsrEngineAttribution),
        const SizedBox(height: AppLayout.smallGap),
        Text(l10n.localAsrManualImport(_localModelFile)),
        Wrap(
          spacing: AppLayout.smallGap,
          children: [
            TextButton(
              onPressed: () => _open(context, _localModelSource),
              child: Text(l10n.localAsrModelSource),
            ),
            TextButton(
              onPressed: () => _open(context, _localModelLicense),
              child: Text(l10n.localAsrModelLicense),
            ),
            TextButton(
              onPressed: () => _open(context, _localEngineLicense),
              child: Text(l10n.localAsrEngineLicense),
            ),
          ],
        ),
      ],
    );
  }
}
