part of 'screens.dart';

class _QslTrackingDialog extends ConsumerStatefulWidget {
  const _QslTrackingDialog({required this.id, required this.callsign});

  final String id;
  final String callsign;

  @override
  ConsumerState<_QslTrackingDialog> createState() => _QslTrackingDialogState();
}

class _QslTrackingDialogState extends ConsumerState<_QslTrackingDialog> {
  late final _repository = QslTrackingRepository(ref.read(appDatabaseProvider));
  late Future<QslTracking> _tracking = _repository.find(widget.id);
  QslTracking? _edited;
  bool _saving = false;
  bool _stale = false;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    return FutureBuilder<QslTracking>(
      future: _tracking,
      builder: (context, snapshot) {
        final previous = snapshot.data;
        final next = _edited ?? previous;
        final enabled = !_saving && !_stale;
        return PopScope(
          canPop: !_saving,
          child: _AppDialog(
            title: Text(l10n.qslTracking),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppLayout.groupGap,
              children: [
                if (widget.callsign.isNotEmpty)
                  Text(
                    widget.callsign,
                    style: Theme.of(
                      context,
                    ).textTheme.appItemTitle.appMonospace,
                  ),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (next == null) ...[
                  Text(l10n.qslTrackingLoadFailed),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => _tracking = _repository.find(widget.id)),
                    child: Text(l10n.retry),
                  ),
                ] else ...[
                  DropdownButtonFormField<QslOutgoing>(
                    initialValue: next.outgoing,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.qslOutgoing),
                    items: [
                      for (final status in QslOutgoing.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(switch (status) {
                            QslOutgoing.unmarked => l10n.qslUnmarked,
                            QslOutgoing.pending => l10n.qslPending,
                            QslOutgoing.sent => l10n.qslSent,
                          }),
                        ),
                    ],
                    onChanged: enabled
                        ? (status) => setState(() {
                            _edited = (
                              outgoing: status!,
                              incoming: next.incoming,
                            );
                          })
                        : null,
                  ),
                  DropdownButtonFormField<QslIncoming>(
                    initialValue: next.incoming,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.qslIncoming),
                    items: [
                      for (final status in QslIncoming.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(switch (status) {
                            QslIncoming.unmarked => l10n.qslUnmarked,
                            QslIncoming.pending => l10n.qslPending,
                            QslIncoming.received => l10n.qslReceived,
                          }),
                        ),
                    ],
                    onChanged: enabled
                        ? (status) => setState(() {
                            _edited = (
                              outgoing: next.outgoing,
                              incoming: status!,
                            );
                          })
                        : null,
                  ),
                ],
                if (_failed) Text(l10n.qslTrackingSaveFailed),
                if (_stale) Text(l10n.qslTrackingChanged),
              ],
            ),
            actions: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(
                  _stale
                      ? material.closeButtonLabel
                      : material.cancelButtonLabel,
                ),
              ),
              if (previous != null && next != null && !_stale)
                FilledButton(
                  onPressed: enabled && next != previous
                      ? () => _save(previous, next)
                      : null,
                  child: Text(l10n.qslSaveTracking),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _save(QslTracking previous, QslTracking next) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final saved = await _repository.save(
        widget.id,
        previous: previous,
        next: next,
      );
      if (!mounted) return;
      if (saved) {
        Navigator.pop(context);
      } else {
        _stale = true;
      }
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
