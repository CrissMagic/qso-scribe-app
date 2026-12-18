part of 'screens.dart';

final _localBackupProvider = Provider<LocalBackupService>(
  (ref) => LocalBackupService(
    ref.watch(appDatabaseProvider),
    getApplicationDocumentsDirectory,
  ),
);

class _LocalBackupScreen extends ConsumerStatefulWidget {
  const _LocalBackupScreen();

  @override
  ConsumerState<_LocalBackupScreen> createState() => _LocalBackupScreenState();
}

class _LocalBackupScreenState extends ConsumerState<_LocalBackupScreen> {
  static const _channel = MethodChannel('qso_scribe/local_backup');
  BackupPreview? _preview;
  Directory? _selection;
  String? _message;
  bool _busy = false;
  bool _restoreSettings = true;

  @override
  void dispose() {
    unawaited(_clearSelection());
    super.dispose();
  }

  Future<Directory> _newTransfer() async =>
      (await getTemporaryDirectory()).createTemp('qso-backup-');

  Future<void> _clearSelection() async {
    final selected = _selection;
    _selection = null;
    _preview = null;
    if (selected != null) await _deleteTemporary(selected);
  }

  Future<void> _deleteTemporary(Directory directory) async {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // Android can clear abandoned transfer files from the app cache.
    }
  }

  Future<void> _createBackup() async {
    final l10n = context.l10n;
    Directory? transfer;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      transfer = await _newTransfer();
      final file = File(p.join(transfer.path, 'export.qsobak'));
      await ref.read(_localBackupProvider).write(file);
      final now = DateTime.now();
      final name =
          'qso-scribe-${now.toIso8601String().split('T').first}.qsobak';
      final saved = await _channel.invokeMethod<bool>('save', {
        'path': file.path,
        'name': name,
        'limit': LocalBackupService.maxBytes,
      });
      if (saved == true) _message = l10n.backupSaved;
    } catch (_) {
      _message = l10n.backupWriteFailed;
    } finally {
      if (transfer != null) await _deleteTemporary(transfer);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectBackup() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _clearSelection();
      final transfer = _selection = await _newTransfer();
      final file = File(p.join(transfer.path, 'restore.qsobak'));
      final selected = await _channel.invokeMethod<bool>('open', {
        'path': file.path,
        'limit': LocalBackupService.maxBytes,
      });
      if (selected == true) {
        _preview = await ref.read(_localBackupProvider).inspect(file);
      } else {
        await _clearSelection();
      }
    } catch (_) {
      await _clearSelection();
      _message = l10n.backupInvalid;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final l10n = context.l10n;
    final preview = _preview;
    if (_busy || preview == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await ref
          .read(_localBackupProvider)
          .restore(preview, restoreSettings: _restoreSettings);
      ref.invalidate(qsoLogProvider);
      ref.invalidate(importJobsProvider);
      ref.invalidate(localDataSummaryProvider);
      ref.invalidate(stationSessionsProvider);
      if (_restoreSettings) {
        ref.invalidate(appSettingsProvider);
        ref.invalidate(stationEquipmentProvider);
      }
      await _clearSelection();
      _message = l10n.backupRestored(result.added, result.skipped);
    } catch (_) {
      _message = l10n.backupRestoreFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.localBackup)),
        body: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            Text(l10n.backupScope),
            const SizedBox(height: AppLayout.groupGap),
            Text(l10n.backupPrivacy),
            const SizedBox(height: AppLayout.sectionGap),
            if (_busy) const LinearProgressIndicator(),
            if (_message case final message?)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppLayout.groupGap,
                ),
                child: Semantics(liveRegion: true, child: Text(message)),
              ),
            if (_preview case final preview?) ...[
              _CardSection(
                title: l10n.backupPreview,
                children: [
                  Text(_formatLocalDateTime(preview.createdAt.toLocal())),
                  Text(
                    l10n.backupContents(
                      preview.logs,
                      preview.transcripts,
                      preview.audioFiles,
                    ),
                  ),
                  Text(l10n.backupDuplicates(preview.existingLogs)),
                  if (preview.missingAudio > 0)
                    Text(l10n.backupMissingAudio(preview.missingAudio)),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.backupRestoreSettings),
                    subtitle: Text(l10n.backupRestoreSettingsDetail),
                    value: _restoreSettings,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _restoreSettings = value!),
                  ),
                ],
              ),
              const SizedBox(height: AppLayout.groupGap),
              FilledButton.icon(
                onPressed: _busy ? null : _restoreBackup,
                icon: const Icon(Icons.restore),
                label: Text(l10n.backupConfirmRestore),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _message = null;
                          unawaited(_clearSelection());
                        });
                      },
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: _busy ? null : _createBackup,
                icon: const Icon(Icons.save_alt),
                label: Text(l10n.backupCreate),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _selectBackup,
                icon: const Icon(Icons.folder_open),
                label: Text(l10n.backupChoose),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
