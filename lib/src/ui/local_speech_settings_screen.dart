part of 'screens.dart';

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
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) setState(() => _action = null);
      }
    }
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
    final enabled =
        ref.watch(transcriptionModeProvider) == TranscriptionMode.localAfterQso;
    final recorder = ref.watch(recordingSessionProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.localAsrTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppLayout.gutter),
        children: [
          Text(l10n.localAsrSettingsHelp),
          const SizedBox(height: AppLayout.groupGap),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.localAsrEnable),
            subtitle: Text(l10n.localAsrRecordHelp),
            value: enabled,
            onChanged:
                !supported || recorder.isRecording || recorder.isProcessing
                ? null
                : (value) => ref
                      .read(appSettingsProvider.notifier)
                      .setTranscriptionMode(
                        value
                            ? TranscriptionMode.localAfterQso
                            : TranscriptionMode.afterQso,
                      ),
          ),
          const SizedBox(height: AppLayout.groupGap),
          _SettingsPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Whisper tiny Q5_1',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppLayout.smallGap),
                Text(l10n.localAsrRequirements(format.format(expected))),
                const SizedBox(height: AppLayout.smallGap),
                Text(
                  installed
                      ? l10n.localAsrInstalled(format.format(bytes))
                      : l10n.localAsrNotInstalled,
                ),
                if (!supported &&
                    (_status != null ||
                        !ref.watch(localSpeechServiceProvider).isAndroid))
                  Text(l10n.localAsrUnsupported),
                if (busy) ...[
                  const SizedBox(height: AppLayout.smallGap),
                  LinearProgressIndicator(
                    value: transferring ? received / expected : null,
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
                if (_error case final error?) Text(_errorLabel(context, error)),
                if (_completed case final action?)
                  Text(switch (action) {
                    'download' || 'import' => l10n.localAsrInstallSuccess,
                    'verify' => l10n.localAsrVerifySuccess,
                    _ => l10n.localAsrDeleteSuccess,
                  }),
                const SizedBox(height: AppLayout.smallGap),
                Wrap(
                  spacing: AppLayout.smallGap,
                  children: [
                    FilledButton.tonal(
                      onPressed: !supported || busy
                          ? null
                          : () => _manage('download'),
                      child: Text(l10n.localAsrDownload),
                    ),
                    OutlinedButton(
                      onPressed: !supported || busy
                          ? null
                          : () => _manage('import'),
                      child: Text(l10n.localAsrImport),
                    ),
                    if (installed) ...[
                      OutlinedButton(
                        onPressed: busy ? null : () => _manage('verify'),
                        child: Text(l10n.localAsrVerify),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => _manage('delete'),
                        child: Text(l10n.localAsrDelete),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
