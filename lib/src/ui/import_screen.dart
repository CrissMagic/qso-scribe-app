part of 'screens.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  bool _preparing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jobsState = ref.watch(importJobsProvider);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.import)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ActionCard(
              icon: Icons.inventory_2_outlined,
              title: l10n.adifImport,
              subtitle: l10n.adifImportDesc,
              onTap: _busy ? null : _openAdif,
            ),
            const SizedBox(height: 12),
            _ActionCard(
              icon: Icons.audio_file,
              title: l10n.importAudio,
              subtitle: l10n.importAudioDesc,
              onTap: _busy ? null : () => _runImport(_pickAudio),
            ),
            const SizedBox(height: 12),
            _ActionCard(
              icon: Icons.text_snippet,
              title: l10n.importText,
              subtitle: l10n.importTextDesc,
              onTap: _busy ? null : () => _runImport(_pasteText),
            ),
            if (_preparing) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(semanticsLabel: l10n.processing),
            ],
            const SizedBox(height: 24),
            Text(
              l10n.recentImports,
              style: Theme.of(context).textTheme.appSectionTitle,
            ),
            const SizedBox(height: 12),
            ...jobsState.when(
              data: (jobs) => [
                if (jobs.isEmpty)
                  _PlaceholderCard(
                    title: l10n.recentImports,
                    text: l10n.noImportJobs,
                    icon: Icons.info_outline,
                  ),
                for (final job in jobs) _ImportItem(job: job),
              ],
              error: (_, _) => [
                _PlaceholderCard(
                  title: l10n.failed,
                  text: l10n.importHistoryLoadFailed,
                  icon: Icons.error_outline,
                ),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => ref.invalidate(importJobsProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.retry),
                ),
              ],
              loading: () => const [Center(child: CircularProgressIndicator())],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAdif() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _preparing = true;
    });
    try {
      // Android document providers do not consistently register ADI MIME types.
      final result = await FilePicker.platform.pickFiles();
      final file = result?.files.single;
      final path = file?.path;
      if (!mounted || path == null) return;
      final bytes = await File(path).readAsBytes();
      final records = await compute(decodeAdif, bytes);
      if (!mounted) return;
      if (records.isEmpty) {
        _showImportResult(context.l10n.adifNoRecords);
        return;
      }
      final preview = await ref
          .read(qsoRepositoryProvider)
          .previewAdif(records);
      if (!mounted) return;
      final saved = await Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) =>
              _AdifImportScreen(filename: file!.name, preview: preview),
        ),
      );
      if (mounted && saved != null) {
        _showImportResult(context.l10n.adifImported(saved));
      }
    } on FormatException {
      if (mounted) _showImportResult(context.l10n.adifInvalidEncoding);
    } catch (_) {
      if (mounted) _showImportResult(context.l10n.adifReadFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _preparing = false;
        });
      }
    }
  }

  Future<ImportDraft?> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'wav',
        'm4a',
        'mp3',
        'pcm',
        'flac',
        'ogg',
        'opus',
        'aac',
        'amr',
        'webm',
      ],
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return null;
    final jobs = ref.read(importJobsProvider.notifier);
    final local = await jobs.shouldUseLocalAudioImport(path);
    if (!mounted) return null;
    final formatOk = local || await _validateImportFormat(context, ref, path);
    if (!formatOk || !mounted) return null;
    setState(() => _preparing = true);
    return jobs.prepareAudioImport(path, local: local);
  }

  Future<ImportDraft?> _pasteText() async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        return _AppDialog(
          title: Text(l10n.importText),
          content: TextField(
            controller: _text,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(labelText: l10n.rawTranscript),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            ValueListenableBuilder(
              valueListenable: _text,
              builder: (context, value, _) => FilledButton(
                onPressed: value.text.trim().isEmpty
                    ? null
                    : () => Navigator.of(context).pop(true),
                child: Text(l10n.import),
              ),
            ),
          ],
        );
      },
    );
    if (selected != true || !mounted) return null;
    setState(() => _preparing = true);
    final draft = await ref
        .read(importJobsProvider.notifier)
        .prepareTextImport(_text.text);
    if (mounted) _text.clear();
    return draft;
  }

  Future<void> _runImport(Future<ImportDraft?> Function() prepare) async {
    if (_busy) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => _busy = true);
    try {
      final importDraft = await prepare();
      if (importDraft == null || !mounted) return;
      setState(() => _preparing = false);
      final savedStatus = await Navigator.of(context).push(
        MaterialPageRoute<LogStatus>(
          builder: (_) => QsoReviewScreen(
            draft: importDraft.draft,
            importJobId: importDraft.jobId,
          ),
        ),
      );
      if (!mounted) return;
      final l10n = context.l10n;
      if (savedStatus == null) {
        try {
          await ref
              .read(importJobsProvider.notifier)
              .cancelReview(importDraft.jobId);
        } catch (_) {
          // A review with no linked QSO still reads as unsaved in history.
          if (mounted) ref.invalidate(importJobsProvider);
        }
        if (mounted) _showImportResult(l10n.importCancelled);
      } else {
        _showImportResult(l10n.qsoSavedAs(_statusLabel(context, savedStatus)));
      }
    } catch (_) {
      if (mounted) _showImportResult(context.l10n.importPreparationFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _preparing = false;
        });
      }
    }
  }

  void _showImportResult(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, size: 32),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _ImportItem extends StatelessWidget {
  const _ImportItem({required this.job});

  final ImportJob job;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fileName = job.sourcePath != null
        ? p.basename(job.sourcePath!)
        : l10n.importedText;
    final status = switch (job.status) {
      ImportJobStatus.completed when job.generatedQsoId?.isNotEmpty == true =>
        l10n.importSaved,
      ImportJobStatus.failed => l10n.importHistoryFailed,
      ImportJobStatus.cancelled => l10n.importCancelled,
      _ => l10n.importNotSaved,
    };
    return Card(
      child: ListTile(title: Text(fileName), subtitle: Text(status)),
    );
  }
}

Future<bool> _validateImportFormat(
  BuildContext context,
  WidgetRef ref,
  String audioPath,
) async {
  final ext = p.extension(audioPath).toLowerCase().replaceFirst('.', '');
  if (ext == 'pcm') return true;
  final assignments = await ref
      .read(modelAssignmentRepositoryProvider)
      .listAssignments();
  ModelAssignment? asrAssignment;
  for (final a in assignments) {
    if (a.task == ModelAssignmentTask.transcription) {
      asrAssignment = a;
      break;
    }
  }
  if (asrAssignment == null) return true;
  final connection = await ref
      .read(providerRepositoryProvider)
      .findConnection(asrAssignment.providerId);
  if (connection == null) return true;
  final descriptor = descriptorFor(AiProvider.fromKey(connection.type));
  final supported = descriptor.asr?.supportedFormats ?? const [];
  if (supported.isEmpty || supported.contains(ext)) return true;
  if (!context.mounted) return false;
  // 格式不匹配为硬性阻断：下游 _validateAudioFormat 会无条件抛错，
  // 故此处仅警告并阻止导入（不提供无法兑现的"继续"按钮）。
  await showDialog<void>(
    context: context,
    builder: (ctx) => _AppDialog(
      title: Text(ctx.l10n.audioFormatWarningTitle),
      content: Text(
        ctx.l10n.audioFormatWarningBody(
          descriptor.displayName,
          ext,
          supported.join(', '),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
        ),
      ],
    ),
  );
  return false;
}
