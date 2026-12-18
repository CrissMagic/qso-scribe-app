part of 'screens.dart';

final _qslTrackingRepositoryProvider = Provider<QslTrackingRepository>(
  (ref) => QslTrackingRepository(ref.watch(appDatabaseProvider)),
);

final _qslTrackingProvider = FutureProvider.autoDispose
    .family<QslTracking, String>(
      (ref, id) => ref.watch(_qslTrackingRepositoryProvider).find(id),
    );

const _qslLocalFiles = MethodChannel('qso_scribe/local_backup');

Future<T> _withQslTransfer<T>(Future<T> Function(File) transfer) async {
  final directory = await (await getTemporaryDirectory()).createTemp('qsl-');
  try {
    return await transfer(File(p.join(directory.path, 'transfer')));
  } finally {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // Android may already have reclaimed the private cache.
    }
  }
}

Future<ui.Image?> _pickQslPhoto() async {
  if (Platform.isAndroid) {
    return _withQslTransfer((file) async {
      final selected = await _qslLocalFiles.invokeMethod<bool>('openQslImage', {
        'path': file.path,
        'limit': qslPhotoMaxBytes,
      });
      return selected == true ? await readQslPhoto(file) : null;
    });
  }
  final picked = await FilePicker.platform.pickFiles(type: FileType.image);
  final path = picked?.files.single.path;
  return path == null ? null : await readQslPhoto(File(path));
}

Future<bool> _saveQslImage(Uint8List bytes) async {
  const name = 'qsl-card.png';
  if (Platform.isAndroid) {
    return _withQslTransfer((file) async {
      await file.writeAsBytes(bytes, flush: true);
      return await _qslLocalFiles.invokeMethod<bool>('saveQsl', {
            'path': file.path,
            'name': name,
            'limit': bytes.length,
          }) ==
          true;
    });
  }
  return await FilePicker.platform.saveFile(
        fileName: name,
        type: FileType.custom,
        allowedExtensions: const ['png'],
        bytes: bytes,
      ) !=
      null;
}

class _QslScreen extends ConsumerStatefulWidget {
  const _QslScreen({required this.id});

  final String id;

  @override
  ConsumerState<_QslScreen> createState() => _QslScreenState();
}

class _QslScreenState extends ConsumerState<_QslScreen> {
  late Future<QsoDraft?> _log = _loadLog();

  Future<QsoDraft?> _loadLog() =>
      ref.read(qsoRepositoryProvider).findQso(widget.id);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qslTitle)),
      body: FutureBuilder(
        future: _log,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final log = snapshot.data;
          return SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.all(AppLayout.gutter),
              children: [
                if (snapshot.hasError)
                  _CardSection(
                    title: l10n.qslLoadFailed,
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _log = _loadLog()),
                        child: Text(l10n.retry),
                      ),
                    ],
                  )
                else if (log == null)
                  Text(l10n.qslLogGone)
                else ...[
                  _QslComposer(log: log),
                  const SizedBox(height: AppLayout.sectionGap),
                  _QslTrackingPanel(id: widget.id),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QslComposer extends ConsumerStatefulWidget {
  const _QslComposer({required this.log});

  final QsoDraft log;

  @override
  ConsumerState<_QslComposer> createState() => _QslComposerState();
}

class _QslComposerState extends ConsumerState<_QslComposer> {
  late final _localCall = TextEditingController(
    text:
        widget.log.mapDetails.stationCallsign ??
        widget.log.adifDetails?.stationCallsign ??
        ref.read(callsignProvider),
  );
  QslTemplate? _template;
  ui.Image? _photo;
  bool _picking = false;
  bool _photoFailed = false;

  @override
  void dispose() {
    _localCall.dispose();
    _photo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final log = widget.log;
    final missing = unresolvedQslFields(log);
    final template =
        _template ??
        (l10n.localeName.startsWith('zh') ? QslTemplate.zh : QslTemplate.en);
    if (!isQslLogConfirmed(log) || missing.isNotEmpty) {
      return _CardSection(
        title: l10n.qslCardHeading,
        children: [
          Text(
            isQslLogConfirmed(log)
                ? l10n.qslResolveFields
                : l10n.qslNeedsConfirmation,
          ),
          if (isQslLogConfirmed(log))
            Text(
              missing
                  .map((field) => _qslLabel(l10n, field))
                  .join(l10n.qslFieldSeparator),
            ),
          OutlinedButton(
            onPressed: () => Navigator.maybePop(context),
            child: Text(l10n.qslReturnToLog),
          ),
        ],
      );
    }
    final card = qslCardData(log, _localCall.text);
    return _CardSection(
      title: l10n.qslCardHeading,
      children: [
        Text('${l10n.qslContactCall} · ${log.callsign.value}'),
        const SizedBox(height: AppLayout.groupGap),
        TextField(
          controller: _localCall,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: l10n.qslLocalCall,
            helperText: log.mapDetails.stationCallsign != null
                ? l10n.fieldSavedCallsign
                : log.adifDetails?.stationCallsign == null
                ? l10n.qslVerifyLocalCall
                : l10n.qslAdifLocalCall,
            helperMaxLines: 3,
            errorText: card == null ? l10n.qslInvalidLocalCall : null,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: AppLayout.groupGap),
        DropdownButtonFormField<QslTemplate>(
          initialValue: template,
          decoration: InputDecoration(labelText: l10n.qslTemplate),
          items: [
            DropdownMenuItem(
              value: QslTemplate.zh,
              child: Text(l10n.qslChinese),
            ),
            DropdownMenuItem(
              value: QslTemplate.en,
              child: Text(l10n.qslEnglish),
            ),
          ],
          onChanged: (value) => setState(() => _template = value),
        ),
        const SizedBox(height: AppLayout.groupGap),
        Wrap(
          spacing: AppLayout.smallGap,
          runSpacing: AppLayout.smallGap,
          children: [
            OutlinedButton.icon(
              onPressed: _picking ? null : _choosePhoto,
              icon: const Icon(Icons.photo_outlined),
              label: Text(
                _photo == null ? l10n.qslChooseImage : l10n.qslChangeImage,
              ),
            ),
            if (_photo != null)
              TextButton(
                onPressed: _picking
                    ? null
                    : () => setState(() {
                        _photo!.dispose();
                        _photo = null;
                        _photoFailed = false;
                      }),
                child: Text(l10n.qslRemoveImage),
              ),
          ],
        ),
        if (_photo != null || _photoFailed) ...[
          const SizedBox(height: AppLayout.smallGap),
          if (_photo != null) Text(l10n.qslCropHint),
          if (_photoFailed) Text(l10n.qslImageFailed),
        ],
        const SizedBox(height: AppLayout.groupGap),
        FilledButton.icon(
          onPressed: _picking || card == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _QslPreview(
                      id: log.id!,
                      card: card,
                      template: template,
                      photo: _photo,
                    ),
                  ),
                ),
          icon: const Icon(Icons.preview_outlined),
          label: Text(l10n.qslOpenPreview),
        ),
      ],
    );
  }

  Future<void> _choosePhoto() async {
    setState(() {
      _picking = true;
      _photoFailed = false;
    });
    try {
      final image = await _pickQslPhoto();
      if (image == null) return;
      if (!mounted) {
        image.dispose();
        return;
      }
      _photo?.dispose();
      _photo = image;
    } catch (_) {
      _photoFailed = true;
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }
}

String _qslLabel(AppLocalizations l10n, QslField field) => switch (field) {
  QslField.localCall => l10n.qslLocalCall,
  QslField.contact => l10n.qslContactCall,
  QslField.utc => l10n.qslUtcDateTime,
  QslField.frequency => l10n.qslFrequency,
  QslField.mode => l10n.qslMode,
  QslField.sent => l10n.qslSentRst,
  QslField.received => l10n.qslReceivedRst,
};

class _QslPreview extends ConsumerStatefulWidget {
  const _QslPreview({
    required this.id,
    required this.card,
    required this.template,
    this.photo,
  });

  final String id;
  final QslCardData card;
  final QslTemplate template;
  final ui.Image? photo;

  @override
  ConsumerState<_QslPreview> createState() => _QslPreviewState();
}

class _QslPreviewState extends ConsumerState<_QslPreview> {
  late final Future<ui.Image?> _rendering = _render();
  ui.Image? _image;
  bool _verified = false;
  bool _saving = false;
  String? _notice;

  Future<ui.Image?> _render() async {
    final image = await renderQslCard(
      widget.card,
      widget.template,
      photo: widget.photo,
    );
    if (!mounted) {
      image.dispose();
      return null;
    }
    return _image = image;
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final card = widget.card;
    final values = <QslField, String>{
      QslField.localCall: card.localCall,
      QslField.contact: card.contact,
      QslField.utc: '${qslUtcDate(card)} ${qslUtcTime(card)}',
      QslField.frequency: '${card.frequency} MHz',
      QslField.mode: card.mode,
      QslField.sent: card.sent,
      QslField.received: card.received,
    };
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.qslOpenPreview)),
        body: FutureBuilder(
          future: _rendering,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(AppLayout.gutter),
                child: Text(l10n.qslRenderFailed),
              );
            }
            final image = snapshot.data;
            if (image == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.all(AppLayout.gutter),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 700),
                      child: AspectRatio(
                        aspectRatio: qslPixelWidth / qslPixelHeight,
                        child: RawImage(
                          key: const ValueKey('qsl-card-image'),
                          image: image,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppLayout.smallGap),
                  Text(
                    l10n.qslPrintSize,
                    style: Theme.of(context).textTheme.appSupporting,
                  ),
                  const SizedBox(height: AppLayout.groupGap),
                  _CardSection(
                    title: l10n.qslVerifyFields,
                    children: [
                      for (final entry in values.entries)
                        Text(
                          '${card.satellite && entry.key == QslField.frequency ? l10n.satelliteCardTx : _qslLabel(l10n, entry.key)} · ${entry.value}',
                        ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _verified,
                        onChanged: _saving
                            ? null
                            : (value) =>
                                  setState(() => _verified = value == true),
                        title: Text(l10n.qslVerified),
                      ),
                      FilledButton.icon(
                        onPressed: _verified && !_saving
                            ? () => _save(image)
                            : null,
                        icon: const Icon(Icons.save_alt),
                        label: Text(
                          _saving ? l10n.qslSaving : l10n.qslSaveImage,
                        ),
                      ),
                      if (_notice case final notice?) Text(notice),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _save(ui.Image image) async {
    final l10n = context.l10n;
    setState(() {
      _saving = true;
      _notice = null;
    });
    try {
      final log = await ref.read(qsoRepositoryProvider).findQso(widget.id);
      if (!mounted) return;
      if (log == null ||
          qslCardData(log, widget.card.localCall) != widget.card) {
        _verified = false;
        _notice = l10n.qslLogChanged;
        return;
      }
      final bytes = await encodeQslPng(image);
      if (!mounted) return;
      if (await _saveQslImage(bytes)) _notice = l10n.qslImageSaved;
    } catch (_) {
      _notice = l10n.qslSaveFailed;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

String _qslOutgoingLabel(AppLocalizations l10n, QslOutgoing status) =>
    switch (status) {
      QslOutgoing.unmarked => l10n.qslUnmarked,
      QslOutgoing.pending => l10n.qslPending,
      QslOutgoing.sent => l10n.qslSent,
    };

String _qslIncomingLabel(AppLocalizations l10n, QslIncoming status) =>
    switch (status) {
      QslIncoming.unmarked => l10n.qslUnmarked,
      QslIncoming.pending => l10n.qslPending,
      QslIncoming.received => l10n.qslReceived,
    };

class _QslTrackingPanel extends ConsumerWidget {
  const _QslTrackingPanel({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(_qslTrackingProvider(id));
    return _CardSection(
      title: l10n.qslTracking,
      children: [
        state.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.qslTrackingLoadFailed),
              OutlinedButton(
                onPressed: () => ref.invalidate(_qslTrackingProvider(id)),
                child: Text(l10n.retry),
              ),
            ],
          ),
          data: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppLayout.smallGap,
            children: [
              Text(
                '${l10n.qslOutgoing} · ${_qslOutgoingLabel(l10n, value.outgoing)}',
              ),
              Text(
                '${l10n.qslIncoming} · ${_qslIncomingLabel(l10n, value.incoming)}',
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final reload = await showDialog<bool>(
                    context: context,
                    builder: (_) => _QslTrackingDialog(id: id, previous: value),
                  );
                  if (context.mounted && reload == true) {
                    ref.invalidate(_qslTrackingProvider(id));
                  }
                },
                icon: const Icon(Icons.edit_outlined),
                label: Text(l10n.qslEditTracking),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QslTrackingDialog extends ConsumerStatefulWidget {
  const _QslTrackingDialog({required this.id, required this.previous});
  final String id;
  final QslTracking previous;

  @override
  ConsumerState<_QslTrackingDialog> createState() => _QslTrackingDialogState();
}

class _QslTrackingDialogState extends ConsumerState<_QslTrackingDialog> {
  late QslTracking _next = widget.previous;
  bool _saving = false;
  bool _stale = false;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: _AppDialog(
        title: Text(l10n.qslEditTracking),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppLayout.groupGap,
          children: [
            DropdownButtonFormField<QslOutgoing>(
              initialValue: _next.outgoing,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.qslOutgoing),
              items: [
                for (final status in QslOutgoing.values)
                  DropdownMenuItem(
                    value: status,
                    child: Text(_qslOutgoingLabel(l10n, status)),
                  ),
              ],
              onChanged: _stale || _saving
                  ? null
                  : (status) => setState(() {
                      _next = (outgoing: status!, incoming: _next.incoming);
                    }),
            ),
            DropdownButtonFormField<QslIncoming>(
              initialValue: _next.incoming,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.qslIncoming),
              items: [
                for (final status in QslIncoming.values)
                  DropdownMenuItem(
                    value: status,
                    child: Text(_qslIncomingLabel(l10n, status)),
                  ),
              ],
              onChanged: _stale || _saving
                  ? null
                  : (status) => setState(() {
                      _next = (outgoing: _next.outgoing, incoming: status!);
                    }),
            ),
            if (_failed) Text(l10n.qslTrackingSaveFailed),
            if (_stale) Text(l10n.qslTrackingChanged),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, _stale),
            child: Text(
              _stale ? material.closeButtonLabel : material.cancelButtonLabel,
            ),
          ),
          if (!_stale)
            FilledButton(
              onPressed: _saving || _next == widget.previous ? null : _save,
              child: Text(l10n.qslSaveTracking),
            ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final saved = await ref
          .read(_qslTrackingRepositoryProvider)
          .save(widget.id, previous: widget.previous, next: _next);
      if (!mounted) return;
      if (saved) {
        Navigator.pop(context, true);
      } else {
        _stale = true;
        ref.invalidate(_qslTrackingProvider(widget.id));
      }
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
