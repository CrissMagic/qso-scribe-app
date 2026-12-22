part of 'screens.dart';

class _ContestSetupScreen extends StatefulWidget {
  const _ContestSetupScreen({required this.initial, required this.callsign});

  final WpxContest? initial;
  final String callsign;

  @override
  State<_ContestSetupScreen> createState() => _ContestSetupScreenState();
}

class _ContestSetupScreenState extends State<_ContestSetupScreen> {
  final _form = GlobalKey<FormState>();
  late int _year = widget.initial?.year ?? 2027;
  late String _call = widget.initial?.callsign ?? widget.callsign;
  late String _location = widget.initial?.location ?? '';
  late ContestPower? _power = widget.initial?.power;
  late bool? _assisted = widget.initial?.assisted;
  late String _band = widget.initial?.categoryBand ?? 'all';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.contestSetup)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            Text(
              'CQ WPX SSB',
              style: Theme.of(context).textTheme.appSectionTitle,
            ),
            Text(l10n.contestSingle),
            const SizedBox(height: AppLayout.groupGap),
            DropdownButtonFormField<int>(
              decoration: InputDecoration(labelText: l10n.contestEdition),
              isExpanded: true,
              initialValue: _year,
              items: const [
                DropdownMenuItem(
                  value: 2026,
                  child: Text('2026-03-28 / 29 UTC'),
                ),
                DropdownMenuItem(
                  value: 2027,
                  child: Text('2027-03-27 / 28 UTC'),
                ),
              ],
              onChanged: (year) => setState(() => _year = year!),
            ),
            if (_year == 2027)
              Padding(
                padding: const EdgeInsets.only(top: AppLayout.smallGap),
                child: Text(l10n.contestProvisionalRules),
              ),
            const SizedBox(height: AppLayout.groupGap),
            TextFormField(
              initialValue: _call,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l10n.contestOwnCall),
              onChanged: (text) => _call = text.trim().toUpperCase(),
              validator: (_) =>
                  WpxContest.validCall(_call) ? null : l10n.contestCallIssue,
            ),
            const SizedBox(height: AppLayout.groupGap),
            TextFormField(
              initialValue: _location,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l10n.contestLocation),
              onChanged: (text) => _location = text.trim().toUpperCase(),
              validator: (_) => WpxContest.validLocation(_location)
                  ? null
                  : l10n.contestLocationHelp,
            ),
            Padding(
              padding: const EdgeInsets.only(top: AppLayout.smallGap),
              child: Text(l10n.contestLocationHelp),
            ),
            const SizedBox(height: AppLayout.groupGap),
            DropdownButtonFormField<ContestPower>(
              initialValue: _power,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.contestPower),
              items: const [
                DropdownMenuItem(
                  value: ContestPower.high,
                  child: Text('HIGH · ≤ 1500 W'),
                ),
                DropdownMenuItem(
                  value: ContestPower.low,
                  child: Text('LOW · ≤ 100 W'),
                ),
                DropdownMenuItem(
                  value: ContestPower.qrp,
                  child: Text('QRP · ≤ 5 W'),
                ),
              ],
              onChanged: (value) => _power = value,
              validator: (value) =>
                  value == null ? l10n.contestSelectCategory : null,
            ),
            const SizedBox(height: AppLayout.groupGap),
            DropdownButtonFormField<bool>(
              initialValue: _assisted,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.contestAssistance),
              items: [
                DropdownMenuItem(
                  value: false,
                  child: Text(l10n.contestUnassisted),
                ),
                DropdownMenuItem(
                  value: true,
                  child: Text(l10n.contestAssisted),
                ),
              ],
              onChanged: (value) => _assisted = value,
              validator: (value) =>
                  value == null ? l10n.contestSelectCategory : null,
            ),
            const SizedBox(height: AppLayout.groupGap),
            DropdownButtonFormField<String>(
              initialValue: _band,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.contestCategoryBand),
              items: [
                DropdownMenuItem(value: 'all', child: Text(l10n.all)),
                for (final band in wpxBands.keys)
                  DropdownMenuItem(value: band, child: Text(band)),
              ],
              onChanged: (value) => _band = value!,
            ),
            const SizedBox(height: AppLayout.groupGap),
            FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                Navigator.of(context).pop(
                  WpxContest(
                    year: _year,
                    callsign: _call,
                    location: _location,
                    power: _power!,
                    assisted: _assisted!,
                    categoryBand: _band,
                  ),
                );
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}

String _contestIssueText(AppLocalizations l10n, CabrilloIssue issue) =>
    switch (issue) {
      CabrilloIssue.pendingReview => l10n.needsReview,
      CabrilloIssue.callsign => l10n.callsign,
      CabrilloIssue.dateTime => l10n.contestTimeIssue,
      CabrilloIssue.frequency => l10n.contestBandIssue,
      CabrilloIssue.mode => l10n.contestModeIssue,
      CabrilloIssue.sentReport => l10n.sentRst,
      CabrilloIssue.receivedReport => l10n.receivedRst,
      CabrilloIssue.sentSerial => l10n.contestSentSerial,
      CabrilloIssue.receivedSerial => l10n.contestReceivedSerial,
    };

String _contestError(BuildContext context, Object error) =>
    switch (error is StateError ? error.message : null) {
      'contest_serial_in_use' => context.l10n.contestSerialUsed,
      'contest_serial_limit' => context.l10n.contestSerialLimit,
      'contest_export_incomplete' => context.l10n.contestFixFields,
      _ => context.l10n.qsoSaveFailed,
    };

String _shortExchange(QsoField<String> report, int? serial) =>
    '${report.value.isEmpty ? '—' : report.value} / ${serial == null ? '—' : contestSerialText(serial)}';

class _ContestDuplicates extends ConsumerWidget {
  const _ContestDuplicates(this.draft, {this.link = true});

  final QsoDraft draft;
  final bool link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref
        .watch(stationRecordsProvider(draft.stationSessionId!))
        .value;
    final matches = wpxDuplicates(draft, rows ?? const []);
    if (matches.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.contestDuplicate,
          style: Theme.of(context).textTheme.appCompactTitle,
        ),
        for (final match in matches)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${match.callsign.value} · ${wpxBand(match)} · ${_shortExchange(match.sentRst, match.contestExchange?.sent)}',
            ),
            subtitle: Text(
              '${_formatDateTime((match.dateTime.value ?? match.recordedAt!).toUtc())} UTC',
            ),
            trailing: link ? const Icon(Icons.chevron_right) : null,
            onTap: link
                ? () => _openContestContact(context, ref, match.id!)
                : null,
          ),
      ],
    );
  }
}

Future<void> _openContestContact(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final draft = await ref.read(qsoRepositoryProvider).findQso(id);
  if (!context.mounted || draft == null) return;
  await Navigator.of(context).push<LogStatus>(
    MaterialPageRoute(builder: (_) => QsoReviewScreen(draft: draft)),
  );
}

class _ContestSerialInput extends StatelessWidget {
  const _ContestSerialInput({
    required this.sent,
    required this.initial,
    required this.onChanged,
    this.enabled = true,
  });

  final bool sent;
  final int? initial;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextFormField(
      initialValue: initial == null ? '' : contestSerialText(initial!),
      enabled: enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: InputDecoration(
        labelText: sent ? l10n.contestSentSerial : l10n.contestReceivedSerial,
      ),
      onChanged: onChanged,
    );
  }
}

class _LiveContestButton extends StatelessWidget {
  const _LiveContestButton({
    required this.station,
    required this.draft,
    required this.capture,
    required this.enabled,
  });

  final StationSession station;
  final QsoDraft draft;
  final StationCapture capture;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final exchange = draft.contestExchange!;
    final tx = _shortExchange(draft.sentRst, exchange.sent);
    final rx = _shortExchange(draft.receivedRst, exchange.received);
    Future<void> edit() => showDialog<void>(
      context: context,
      builder: (_) =>
          _LiveContestDialog(station: station, draft: draft, capture: capture),
    );
    return _CardSection(
      title: l10n.contestExchange,
      children: [
        Text(
          '${l10n.contestSent} · ${station.parameters.contest!.callsign} · $tx',
        ),
        Text(
          '${l10n.contestReceived} · ${draft.callsign.value.isEmpty ? '—' : draft.callsign.value} · $rx',
        ),
        OutlinedButton.icon(
          onPressed: enabled ? edit : null,
          icon: const Icon(Icons.edit_outlined),
          label: Text(l10n.contestEditExchange),
        ),
      ],
    );
  }
}

class _LiveContestDialog extends ConsumerStatefulWidget {
  const _LiveContestDialog({
    required this.station,
    required this.draft,
    required this.capture,
  });

  final StationSession station;
  final QsoDraft draft;
  final StationCapture capture;

  @override
  ConsumerState<_LiveContestDialog> createState() => _LiveContestDialogState();
}

class _LiveContestDialogState extends ConsumerState<_LiveContestDialog> {
  late String _call = widget.draft.callsign.value;
  late String _sentReport = widget.draft.sentRst.value;
  late String _receivedReport = widget.draft.receivedRst.value;
  late int? _sentSerial = widget.draft.contestExchange!.sent;
  late int? _receivedSerial = widget.draft.contestExchange!.received;
  bool _invalidReceived = false;
  bool _busy = false;
  String? _error;

  QsoDraft get _edited => widget.draft.copyWith(
    callsign: QsoField(value: _call, reviewed: true, userEdited: true),
    sentRst: QsoField(value: _sentReport, reviewed: true, userEdited: true),
    receivedRst: QsoField(
      value: _receivedReport,
      reviewed: true,
      userEdited: true,
    ),
    contestExchange: ContestExchange(
      sent: _sentSerial,
      received: _receivedSerial,
      edited: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: _AppDialog(
        title: Text(l10n.contestEditExchange),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: _call,
                enabled: !_busy,
                textCapitalization: TextCapitalization.characters,
                onChanged: (value) =>
                    setState(() => _call = value.trim().toUpperCase()),
                decoration: InputDecoration(labelText: l10n.callsign),
              ),
              const SizedBox(height: AppLayout.groupGap),
              Text(
                '${l10n.contestSent} · ${widget.station.parameters.contest!.callsign}',
              ),
              const SizedBox(height: AppLayout.smallGap),
              _TwoColumnFields(
                left: _report(
                  l10n.sentRst,
                  _sentReport,
                  (value) => _sentReport = value,
                ),
                right: _ContestSerialInput(
                  sent: true,
                  initial: widget.draft.contestExchange!.sent,
                  enabled: !_busy,
                  onChanged: (text) => _sentSerial = parseContestSerial(text),
                ),
              ),
              const SizedBox(height: AppLayout.groupGap),
              Text(l10n.contestReceived),
              const SizedBox(height: AppLayout.smallGap),
              _TwoColumnFields(
                left: _report(
                  l10n.receivedRst,
                  _receivedReport,
                  (value) => _receivedReport = value,
                ),
                right: _ContestSerialInput(
                  sent: false,
                  initial: widget.draft.contestExchange!.received,
                  enabled: !_busy,
                  onChanged: (text) {
                    _receivedSerial = parseContestSerial(text);
                    _invalidReceived =
                        text.isNotEmpty && _receivedSerial == null;
                  },
                ),
              ),
              _ContestDuplicates(_edited, link: false),
              if (_error case final message?)
                Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _save(next: false),
            child: Text(l10n.save),
          ),
          FilledButton(
            onPressed: _busy ? null : () => _save(next: true),
            child: Text(l10n.contestSaveAndNext),
          ),
        ],
      ),
    );
  }

  Widget _report(
    String label,
    String initial,
    ValueChanged<String> onChanged,
  ) => TextFormField(
    initialValue: initial,
    enabled: !_busy,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(2),
    ],
    decoration: InputDecoration(labelText: label),
    onChanged: onChanged,
  );

  Future<void> _save({required bool next}) async {
    if (_busy) return;
    final l10n = context.l10n;
    if (_sentSerial == null || _invalidReceived) {
      setState(() => _error = l10n.contestSerialHelp);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.capture.updateContestExchange(_edited);
      if (!mounted) return;
      if (next) await widget.capture.next(widget.station);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = _contestError(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _ContestReviewScreen extends ConsumerWidget {
  const _ContestReviewScreen(this.session);

  final StationSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = stationRecordsProvider(session.id);
    final contest = session.parameters.contest!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.contestReview)),
      body: ref
          .watch(provider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: OutlinedButton(
                onPressed: () => ref.invalidate(provider),
                child: Text(l10n.retry),
              ),
            ),
            data: (rows) {
              final duplicates = wpxDuplicateIds(rows);
              final issues = {
                for (final draft in rows)
                  draft.id!: wpxIssues(draft, contest, checkReview: true),
              };
              final ready =
                  rows.isNotEmpty &&
                  issues.values.every((list) => list.isEmpty);
              return ListView(
                padding: const EdgeInsets.all(AppLayout.gutter),
                children: [
                  Text(
                    '${session.parameters.displayName} · ${contest.callsign}',
                  ),
                  const SizedBox(height: AppLayout.smallGap),
                  Text(l10n.contestReviewRule),
                  if (rows.isEmpty) Text(l10n.stationNothing),
                  const SizedBox(height: AppLayout.groupGap),
                  FilledButton.icon(
                    onPressed: !ready
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => _CabrilloPreviewScreen(session),
                            ),
                          ),
                    icon: const Icon(Icons.description_outlined),
                    label: Text(l10n.contestPreview),
                  ),
                  for (final (index, draft) in rows.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${index + 1}. ${draft.callsign.value.isEmpty ? l10n.stationUnknown : draft.callsign.value}',
                      ),
                      subtitle: Text(
                        [
                          '${_formatDateTime((draft.dateTime.value ?? draft.recordedAt!).toUtc())} UTC',
                          '${l10n.contestSent} ${_shortExchange(draft.sentRst, draft.contestExchange?.sent)}',
                          '${l10n.contestReceived} ${_shortExchange(draft.receivedRst, draft.contestExchange?.received)}',
                          if (duplicates.contains(draft.id))
                            l10n.contestDuplicate,
                          ...issues[draft.id]!.map(
                            (issue) => _contestIssueText(l10n, issue),
                          ),
                        ].join(' · '),
                      ),
                      trailing:
                          draft.status == LogStatus.confirmed ||
                              draft.status == LogStatus.exported ||
                              draft.recordingRange != null
                          ? const Icon(Icons.chevron_right)
                          : PopupMenuButton<bool>(
                              tooltip: l10n.stationCorrect,
                              onSelected: (_) => _StationProgress._correct(
                                context,
                                ref,
                                draft,
                                null,
                              ),
                              itemBuilder: (_) => [
                                PopupMenuItem<bool>(
                                  value: true,
                                  child: Text(l10n.stationDiscard),
                                ),
                              ],
                            ),
                      onTap: () => _openContestContact(context, ref, draft.id!),
                    ),
                ],
              );
            },
          ),
    );
  }
}

class _CabrilloPreviewScreen extends ConsumerStatefulWidget {
  const _CabrilloPreviewScreen(this.session);

  final StationSession session;

  @override
  ConsumerState<_CabrilloPreviewScreen> createState() =>
      _CabrilloPreviewScreenState();
}

class _CabrilloPreviewScreenState
    extends ConsumerState<_CabrilloPreviewScreen> {
  bool _saving = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = ref.watch(stationRecordsProvider(widget.session.id)).value;
    String? preview;
    if (rows != null) {
      try {
        preview = writeWpxCabrillo(widget.session, rows);
      } on StateError {
        // The review may have changed since this route was opened.
      }
    }
    final content = preview;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.contestPreview)),
      body: ListView(
        padding: const EdgeInsets.all(AppLayout.gutter),
        children: [
          if (content == null)
            Text(l10n.contestFixFields)
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                content,
                style: Theme.of(context).textTheme.appMetadata.appMonospace,
              ),
            ),
          if (_message case final message?)
            Padding(
              padding: const EdgeInsets.only(top: AppLayout.smallGap),
              child: Text(message),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppLayout.gutter),
        child: FilledButton.icon(
          onPressed: _saving || content == null ? null : () => _save(content),
          icon: const Icon(Icons.file_download_outlined),
          label: Text(l10n.contestSaveLocal),
        ),
      ),
    );
  }

  Future<void> _save(String content) async {
    if (_saving) return;
    final l10n = context.l10n;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final session = widget.session;
      final latest = await ref
          .read(qsoRepositoryProvider)
          .stationRecordings(session.id);
      if (writeWpxCabrillo(session, latest) != content) {
        throw StateError('contest_export_incomplete');
      }
      final config = session.parameters.contest!;
      final call = config.callsign.replaceAll('/', '-');
      final name = 'CQ-WPX-SSB-${config.year}-$call.log';
      bool saved;
      if (Platform.isAndroid) {
        final transfer = await (await getTemporaryDirectory()).createTemp(
          'qso-cabrillo-',
        );
        try {
          final file = File(p.join(transfer.path, name));
          await file.writeAsString(content, encoding: ascii, flush: true);
          saved =
              await _logExportFiles.invokeMethod<bool>('save', {
                'name': name,
                'path': file.path,
                'limit': await file.length(),
              }) ??
              false;
        } finally {
          await transfer.delete(recursive: true);
        }
      } else {
        saved =
            await FilePicker.platform.saveFile(
              dialogTitle: l10n.contestSaveLocal,
              fileName: name,
              type: FileType.custom,
              allowedExtensions: ['log'],
              bytes: Uint8List.fromList(ascii.encode(content)),
            ) !=
            null;
      }
      if (mounted && saved) setState(() => _message = l10n.contestSaved);
    } catch (error) {
      if (mounted) setState(() => _message = _contestError(context, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
