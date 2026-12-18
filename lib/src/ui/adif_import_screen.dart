part of 'screens.dart';

class _AdifImportScreen extends ConsumerStatefulWidget {
  const _AdifImportScreen({required this.filename, required this.preview});

  final String filename;
  final AdifImportPreview preview;

  @override
  ConsumerState<_AdifImportScreen> createState() => _AdifImportScreenState();
}

class _AdifImportScreenState extends ConsumerState<_AdifImportScreen> {
  late AdifImportPreview _preview = widget.preview;
  late Set<int> _selected = _newRows(_preview);
  bool _saving = false;
  String? _message;

  Set<int> _newRows(AdifImportPreview preview) => {
    for (final row in preview.rows)
      if (row.canImport && row.matches.isEmpty) row.record.number,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final added = <AdifImportRow>[];
    final duplicates = <AdifImportRow>[];
    final invalid = <AdifImportRow>[];
    for (final row in _preview.rows) {
      if (row.record.problem != null) {
        invalid.add(row);
      } else if (row.matches.isNotEmpty) {
        duplicates.add(row);
      } else {
        added.add(row);
      }
    }

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.adifPreview)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.filename,
                              style: Theme.of(context).textTheme.appItemTitle,
                            ),
                            const SizedBox(height: 8),
                            Text(l10n.adifPreviewDesc),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Chip(
                                  label: Text(l10n.adifNewCount(added.length)),
                                ),
                                Chip(
                                  label: Text(
                                    l10n.adifDuplicateCount(duplicates.length),
                                  ),
                                ),
                                Chip(
                                  label: Text(
                                    l10n.adifInvalidCount(invalid.length),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    ..._section(
                      context,
                      l10n.adifDuplicateCount(duplicates.length),
                      duplicates,
                    ),
                    ..._section(
                      context,
                      l10n.adifInvalidCount(invalid.length),
                      invalid,
                    ),
                    ..._section(
                      context,
                      l10n.adifNewCount(added.length),
                      added,
                    ),
                  ],
                ),
              ),
              if (_message case final message?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
              if (_saving)
                LinearProgressIndicator(semanticsLabel: l10n.processing),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel,
                      ),
                    ),
                    FilledButton(
                      onPressed: _saving || _selected.isEmpty ? null : _commit,
                      child: Text(l10n.adifConfirm(_selected.length)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<AdifImportRow> rows,
  ) {
    if (rows.isEmpty) return const [];
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            title,
            style: Theme.of(context).textTheme.appSectionTitle,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) => _row(context, rows[index]),
        ),
      ),
    ];
  }

  Widget _row(BuildContext context, AdifImportRow row) {
    final l10n = context.l10n;
    final record = row.record;
    final title = l10n.adifRow(
      record.number,
      record.callsign.isEmpty ? '—' : record.callsign,
    );
    final qso = record.qso;
    if (qso == null) {
      return Card(
        child: ListTile(
          title: Text(title),
          subtitle: Text(_problem(l10n, record.problem!)),
        ),
      );
    }
    final identical = !row.canImport;
    final reason = identical
        ? l10n.adifExactMatch
        : row.matches.isNotEmpty
        ? l10n.adifPossibleMatch
        : qso.status == LogStatus.needsReview
        ? l10n.adifNeedsReview
        : l10n.adifReady;
    final subtitle = Text('${_contactSummary(context, qso)}\n$reason');
    void select(bool? selected) {
      setState(() {
        if (selected == true) {
          _selected.add(record.number);
        } else {
          _selected.remove(record.number);
        }
      });
    }

    if (row.matches.isEmpty) {
      return Card(
        child: CheckboxListTile(
          title: Text(title),
          subtitle: subtitle,
          value: _selected.contains(record.number),
          onChanged: _saving ? null : select,
        ),
      );
    }
    return Card(
      child: ExpansionTile(
        key: PageStorageKey('adif-${record.number}'),
        title: Text(title),
        subtitle: subtitle,
        children: [
          ListTile(
            title: Text(l10n.adifIncoming),
            subtitle: Text(_contactDetails(context, qso)),
          ),
          for (final match in row.matches)
            ListTile(
              title: Text(
                match.fileRow == null
                    ? l10n.adifExisting
                    : l10n.adifRow(match.fileRow!, match.qso.callsign.value),
              ),
              subtitle: Text(_contactDetails(context, match.qso)),
            ),
          if (!identical)
            CheckboxListTile(
              title: Text(l10n.adifKeepSeparate),
              subtitle: qso.status == LogStatus.needsReview
                  ? Text(l10n.adifNeedsReview)
                  : null,
              value: _selected.contains(record.number),
              onChanged: _saving ? null : select,
            ),
        ],
      ),
    );
  }

  Future<void> _commit() async {
    if (_saving || _selected.isEmpty) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final count = await ref
          .read(qsoRepositoryProvider)
          .importAdif(_preview, _selected);
      if (!mounted) return;
      ref.invalidate(qsoLogProvider);
      ref.invalidate(localDataSummaryProvider);
      Navigator.of(context).pop(count);
    } on AdifPreviewChanged catch (changed) {
      if (!mounted) return;
      setState(() {
        _preview = changed.preview;
        _selected = _newRows(_preview);
        _message = context.l10n.adifPreviewChanged;
      });
    } catch (_) {
      if (mounted) setState(() => _message = context.l10n.adifSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

String _problem(AppLocalizations l10n, AdifProblem reason) => switch (reason) {
  AdifProblem.malformedField => l10n.adifMalformedField,
  AdifProblem.repeatedField => l10n.adifRepeatedField,
  AdifProblem.missingEndOfRecord => l10n.adifMissingEndOfRecord,
  AdifProblem.invalidCallsign => l10n.adifInvalidCallsign,
  AdifProblem.invalidDate => l10n.adifInvalidDate,
  AdifProblem.invalidTime => l10n.adifInvalidTime,
  AdifProblem.invalidBand => l10n.adifInvalidBand,
  AdifProblem.invalidFrequency => l10n.adifInvalidFrequency,
  AdifProblem.bandFrequencyMismatch => l10n.adifBandFrequencyMismatch,
  AdifProblem.missingBandOrFrequency => l10n.adifMissingBandOrFrequency,
  AdifProblem.invalidMode => l10n.adifInvalidMode,
};
