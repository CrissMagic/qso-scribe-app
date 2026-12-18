part of 'screens.dart';

enum _ReportKind { station, month, year }

class _ReportPanel extends StatefulWidget {
  const _ReportPanel({
    required this.book,
    required this.filter,
    required this.sessions,
  });
  final MapLogbook book;
  final MapFilter filter;
  final Map<String, StationSession> sessions;

  @override
  State<_ReportPanel> createState() => _ReportPanelState();
}

class _ReportPanelState extends State<_ReportPanel> {
  _ReportKind _kind = _ReportKind.station;
  String _session = '';
  DateTime? _period;
  bool _hideCoordinates = true;
  bool _hideCalls = false;
  bool _busy = false;
  String? _feedback;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final book = widget.book;
    final filter = widget.filter;
    final options = _periodOptions(_kind);
    final current = book.summarize(filter);
    final anchor =
        current.logs.lastOrNull?.localTime ?? book.contacts.last.localTime;
    final period =
        _period ??
        (_kind == _ReportKind.month
            ? DateTime(anchor.year, anchor.month)
            : DateTime(anchor.year));
    final sessions = _mapSessionChoices(book.contacts);
    final summary = _kind == _ReportKind.station && _session.isEmpty
        ? current
        : MapSummary(
            book.contacts.where((log) {
              if (!filter.matches(log, applyPeriod: false)) return false;
              return switch (_kind) {
                _ReportKind.station => log.log.stationSessionId == _session,
                _ReportKind.month =>
                  log.localTime.year == period.year &&
                      log.localTime.month == period.month,
                _ReportKind.year => log.localTime.year == period.year,
              };
            }),
          );
    final scope = switch (_kind) {
      _ReportKind.station =>
        _session.isEmpty
            ? _mapPeriodLabel(context, filter)
            : l10n.qsoMapThisSession,
      _ReportKind.month => DateFormat.yMMMM(l10n.localeName).format(period),
      _ReportKind.year => DateFormat.y(l10n.localeName).format(period),
    };
    final title = _kindLabel(l10n, _kind);
    final document = _reportText(
      context,
      summary,
      title,
      scope,
      hideCoordinates: _hideCoordinates,
      hideCalls: _hideCalls,
    );
    return _MapSheet(
      title: l10n.qsoMapReport,
      subtitle: _feedback ?? l10n.qsoMapReportHint,
      actions: [
        OutlinedButton(
          onPressed: _busy || summary.logs.isEmpty
              ? null
              : () => _deliver(document, false),
          child: Text(l10n.qsoMapSaveReport),
        ),
        FilledButton.icon(
          onPressed: _busy || summary.logs.isEmpty
              ? null
              : () => _deliver(document, true),
          icon: const Icon(Icons.share_outlined, size: 17),
          label: Text(l10n.qsoMapShare),
        ),
      ],
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final kind in _ReportKind.values)
              ChoiceChip(
                key: ValueKey(kind),
                label: Text(_kindLabel(l10n, kind)),
                selected: _kind == kind,
                onSelected: _busy
                    ? null
                    : (_) => setState(() {
                        _kind = kind;
                        _period = null;
                        _feedback = null;
                      }),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_kind == _ReportKind.station && sessions.isNotEmpty)
          _MapDropdown<String>(
            label: l10n.qsoMapTime,
            value: _session,
            options: {
              '': l10n.qsoMapCurrentFilter,
              for (final id in sessions.keys)
                id: _mapSessionLabel(context, id, widget.sessions, sessions),
            },
            onChanged: (selection) => setState(() {
              _session = selection ?? '';
              _feedback = null;
            }),
          ),
        if (_kind != _ReportKind.station)
          _MapDropdown<DateTime>(
            label: l10n.qsoMapTime,
            value: period,
            options: {
              for (final date in options)
                date:
                    (_kind == _ReportKind.month
                            ? DateFormat.yMMMM(l10n.localeName)
                            : DateFormat.y(l10n.localeName))
                        .format(date),
            },
            onChanged: (value) => setState(() {
              _period = value;
              _feedback = null;
            }),
          ),
        _ReportMetrics(summary: summary),
        const SizedBox(height: 16),
        Text(l10n.qsoMapPrivacy, style: theme.textTheme.appCompactTitle),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.qsoMapHideCoordinates),
          subtitle: Text(
            _hideCoordinates ? l10n.qsoMapFourGrid : l10n.qsoMapShowCoordinates,
          ),
          value: _hideCoordinates,
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _hideCoordinates = value;
                  _feedback = null;
                }),
        ),
        const Divider(height: 1),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.qsoMapHideCalls),
          value: _hideCalls,
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _hideCalls = value;
                  _feedback = null;
                }),
        ),
        const Divider(height: 1),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              document,
              key: const ValueKey('qso-report-preview'),
            ),
          ),
        ),
      ],
    );
  }

  List<DateTime> _periodOptions(_ReportKind kind) {
    if (kind == _ReportKind.station) return const [];
    return {
      for (final log in widget.book.contacts)
        DateTime(
          log.localTime.year,
          kind == _ReportKind.month ? log.localTime.month : 1,
        ),
    }.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> _deliver(String document, bool share) async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    Directory? transfer;
    try {
      if (share) {
        await const MethodChannel(
          'qso_scribe/map_report',
        ).invokeMethod<void>('share', document);
      } else if (Platform.isAndroid) {
        transfer = await (await getTemporaryDirectory()).createTemp(
          'qso-report-',
        );
        final file = File(p.join(transfer.path, 'report.txt'));
        await file.writeAsString(document, flush: true);
        final saved = await const MethodChannel('qso_scribe/local_backup')
            .invokeMethod<bool>('saveReport', {
              'path': file.path,
              'name': 'qso-${_kind.name}-report.txt',
              'limit': await file.length(),
            });
        if (mounted && saved == true) _feedback = l10n.qsoMapReportSaved;
      } else {
        final saved = await FilePicker.platform.saveFile(
          fileName: 'qso-${_kind.name}-report.txt',
          bytes: Uint8List.fromList(utf8.encode(document)),
        );
        if (mounted && saved != null) _feedback = l10n.qsoMapReportSaved;
      }
    } catch (_) {
      if (mounted) _feedback = l10n.qsoMapReportFailed;
    } finally {
      if (transfer != null) {
        try {
          await transfer.delete(recursive: true);
        } on FileSystemException {
          // The temporary file remains in the private app cache.
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }
}

String _kindLabel(AppLocalizations l10n, _ReportKind kind) => switch (kind) {
  _ReportKind.station => l10n.qsoMapStationReport,
  _ReportKind.month => l10n.qsoMapMonthReport,
  _ReportKind.year => l10n.qsoMapYearReport,
};

class _ReportMetrics extends StatelessWidget {
  const _ReportMetrics({required this.summary});
  final MapSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final large =
            MediaQuery.textScalerOf(context).scale(14) > 18 ||
            constraints.maxWidth < 274;
        final width = large
            ? constraints.maxWidth
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (label, value) in [
              (l10n.qsoMapConfirmed, '${summary.logs.length}'),
              (
                'DXCC',
                summary.entities.isEmpty && summary.missingEntities > 0
                    ? '—'
                    : '${summary.entities.length}',
              ),
              (l10n.qsoMapFirst, '${summary.firstCalls.length}'),
              (l10n.qsoMapBusiest, _reportHours(summary.busiest)),
            ])
              SizedBox(
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.appSupporting),
                        Text(
                          value,
                          style: theme.textTheme.appMetricValue.appTabular,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

String _reportHours((int, int)? busiest) {
  if (busiest == null) return '—';
  final (hour, _) = busiest;
  return '${hour.toString().padLeft(2, '0')}:00–${(hour + 3).toString().padLeft(2, '0')}:00';
}

String _reportText(
  BuildContext context,
  MapSummary summary,
  String title,
  String scope, {
  required bool hideCoordinates,
  required bool hideCalls,
}) {
  final l10n = context.l10n;
  final farthest = summary.farthest;
  final callPattern = RegExp(r'^[A-Z0-9]+(?:/[A-Z0-9]+)*$');
  final calls = summary.logs
      .map((log) => log.call)
      .where(callPattern.hasMatch)
      .toSet();
  final first = summary.logs.firstOrNull;
  final last = summary.logs.lastOrNull;
  final entityCodes = summary.entities.toList()..sort();
  final originGrids =
      summary.logs.map((log) => log.origin?.grid).nonNulls.toSet().toList()
        ..sort();
  final grids = summary.grids.toList()..sort();
  final zones = summary.logs
      .map((log) => log.localTime.timeZoneOffset)
      .toSet()
      .map((zone) {
        final hours = zone.inHours.abs().toString().padLeft(2, '0');
        final minutes = (zone.inMinutes.abs() % 60).toString().padLeft(2, '0');
        return 'UTC${zone.isNegative ? '−' : '+'}$hours:$minutes';
      })
      .join(' / ');
  return [
    title,
    scope,
    if (first != null && last != null)
      '${_mapDateTime(context, first.localTime)} – ${_mapDateTime(context, last.localTime)}',
    '',
    l10n.qsoMapReportTotals(
      summary.logs.length,
      summary.firstCalls.length,
      grids.length,
      summary.newGrids.length,
    ),
    l10n.qsoMapEntityEvidence(
      entityCodes.length,
      entityCodes.isEmpty ? '—' : entityCodes.join(', '),
      summary.missingEntities,
    ),
    l10n.qsoMapRemoteGrids(grids.isEmpty ? '—' : grids.join(', ')),
    l10n.qsoMapOriginSource(
      l10n.qsoMapFourGrid,
      originGrids.isEmpty ? '—' : originGrids.join(', '),
    ),
    if (summary.unknown.isNotEmpty)
      l10n.qsoMapUnknownCount(summary.unknown.length),
    if (farthest != null)
      '${l10n.qsoMapFarthest} · ${_mapDistance(context, farthest)}'
          '${hideCalls || !calls.contains(farthest.call) ? '' : ' · ${farthest.call}'}',
    if (summary.busiest case final busiest?)
      l10n.qsoMapHoursEvidence(_reportHours(busiest), zones, busiest.$2),
    if (!hideCalls && calls.isNotEmpty) l10n.qsoMapCallList(calls.join(', ')),
    if (!hideCoordinates) ...[
      for (final (label, points) in [
        (
          l10n.qsoMapOrigin,
          summary.logs
              .map((log) => log.origin?.coordinates?.coordinates)
              .nonNulls
              .toSet(),
        ),
        (
          l10n.qsoMapContactLocation,
          summary.logs
              .map((log) => log.contact?.coordinates?.coordinates)
              .nonNulls
              .toSet(),
        ),
      ])
        if (points.isNotEmpty) '$label · ${points.join(' / ')}',
    ],
  ].join('\n');
}
