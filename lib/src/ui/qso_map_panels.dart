part of 'screens.dart';

Future<T?> _showMapSheet<T>(BuildContext context, Widget panel) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => panel,
    );

class _MapSheet extends StatelessWidget {
  const _MapSheet({
    required this.title,
    required this.children,
    this.subtitle,
    this.actions = const [],
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.appSectionTitle),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              subtitle!,
                              style: theme.textTheme.appSupporting.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            if (actions.isNotEmpty) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Theme(
                  data: theme.copyWith(
                    filledButtonTheme: FilledButtonThemeData(
                      style: theme.filledButtonTheme.style?.copyWith(
                        minimumSize: _mapActionSize,
                      ),
                    ),
                    outlinedButtonTheme: OutlinedButtonThemeData(
                      style: theme.outlinedButtonTheme.style?.copyWith(
                        minimumSize: _mapActionSize,
                      ),
                    ),
                    textButtonTheme: TextButtonThemeData(
                      style: theme.textButtonTheme.style?.copyWith(
                        minimumSize: _mapActionSize,
                      ),
                    ),
                  ),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    overflowSpacing: 4,
                    children: actions,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _mapActionSize = WidgetStatePropertyAll(
  Size(48, AppLayout.controlHeight),
);

class _FilterPanel extends StatefulWidget {
  const _FilterPanel({
    required this.book,
    required this.initial,
    required this.sessions,
  });
  final MapLogbook book;
  final MapFilter initial;
  final Map<String, StationSession> sessions;

  @override
  State<_FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<_FilterPanel> {
  late String? _activity = widget.initial.activity;
  late String? _band = widget.initial.band;
  late String? _mode = widget.initial.mode;
  late String? _device = widget.initial.device;
  late MapPeriod _period = widget.initial.period;
  late String? _session = widget.initial.sessionId;
  late DateTime? _start = widget.initial.start;
  late DateTime? _end = widget.initial.end;

  MapFilter get selection => MapFilter(
    activity: _activity,
    band: _band,
    mode: _mode,
    device: _device,
    period: _period,
    sessionId: _session,
    start: _start,
    end: _end,
  );

  void _reset() => setState(() {
    _activity = _band = _mode = _device = _session = null;
    _period = MapPeriod.all;
    _start = _end = null;
  });

  Widget _group(String label, List<Widget> options) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.appCompactTitle),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 0, children: options),
      ],
    ),
  );

  Widget _chip(String title, bool selected, VoidCallback? onTap) => ChoiceChip(
    label: Text(title),
    selected: selected,
    onSelected: onTap == null ? null : (_) => onTap(),
    showCheckmark: true,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    shape: const StadiumBorder(),
  );

  List<Widget> _options(
    Iterable<String> values,
    String? current,
    ValueChanged<String?> change,
  ) {
    final options = values.toSet().toList()..sort();
    return [
      _chip(
        context.l10n.all,
        current == null,
        () => setState(() => change(null)),
      ),
      for (final value in options)
        _chip(
          value.isEmpty ? context.l10n.qsoMapUnknown : value,
          current == value,
          () => setState(() => change(value)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final logs = widget.book.contacts;
    final count = logs.where(selection.matches).length;
    final sessions = _mapSessionChoices(logs);
    return _MapSheet(
      title: l10n.qsoMapFilters,
      subtitle: l10n.qsoMapFilterHint,
      actions: [
        TextButton(onPressed: _reset, child: Text(l10n.clearFilters)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(selection),
          child: Text(l10n.qsoMapApply(count)),
        ),
      ],
      children: [
        _group(
          l10n.qsoMapActivity,
          _options(
            logs.expand((log) => log.activities),
            _activity,
            (value) => _activity = value,
          ),
        ),
        _group(l10n.qsoMapTime, [
          if (sessions.isNotEmpty)
            _chip(
              l10n.qsoMapThisSession,
              _period == MapPeriod.session,
              () => setState(() {
                _period = MapPeriod.session;
                _session ??= widget.book.latestSession;
              }),
            ),
          _chip(
            l10n.qsoMapAllTime,
            _period == MapPeriod.all,
            () => setState(() => _period = MapPeriod.all),
          ),
          _chip(l10n.qsoMapDates, _period == MapPeriod.range, _pickDates),
        ]),
        if (_period == MapPeriod.session && sessions.isNotEmpty)
          _MapDropdown<String>(
            label: l10n.qsoMapThisSession,
            value: _session,
            options: {
              for (final id in sessions.keys)
                id: _mapSessionLabel(context, id, widget.sessions, sessions),
            },
            onChanged: (value) => setState(() => _session = value),
          ),
        if (_period == MapPeriod.range)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_mapPeriodLabel(context, selection)),
          ),
        _group(
          l10n.band,
          _options(
            logs.map((log) => log.band),
            _band,
            (value) => _band = value,
          ),
        ),
        _group(
          l10n.mode,
          _options(
            logs.map((log) => log.mode),
            _mode,
            (value) => _mode = value,
          ),
        ),
        _group(
          l10n.rig,
          _options(
            logs.map((log) => log.device),
            _device,
            (value) => _device = value,
          ),
        ),
      ],
    );
  }

  Future<void> _pickDates() async {
    final logs = widget.book.contacts;
    if (logs.isEmpty) return;
    final first = logs.first.localTime;
    final last = logs.last.localTime;
    final start = _start;
    final end = _end;
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(math.min(1900, first.year), 1, 1),
      lastDate: DateTime(math.max(DateTime.now().year, last.year), 12, 31),
      initialDateRange: start == null || end == null
          ? null
          : DateTimeRange(
              start: start,
              end: DateTime(end.year, end.month, end.day - 1),
            ),
    );
    if (mounted && selected != null) {
      setState(() {
        _period = MapPeriod.range;
        _start = selected.start;
        _end = DateTime(
          selected.end.year,
          selected.end.month,
          selected.end.day + 1,
        );
      });
    }
  }
}

Map<String, DateTime> _mapSessionChoices(Iterable<MapContact> logs) => {
  for (final log in logs) ?log.log.stationSessionId: log.localTime,
};

String _mapSessionLabel(
  BuildContext context,
  String id,
  Map<String, StationSession> sessions,
  Map<String, DateTime> dates,
) {
  final name = sessions[id]?.parameters.displayName ?? '';
  final date = sessions[id]?.startedAt.toLocal() ?? dates[id]!;
  final time = DateFormat.yMMMd(context.l10n.localeName).add_Hm().format(date);
  return name.isEmpty ? time : '$name · $time';
}

class _MapDropdown<T> extends StatelessWidget {
  const _MapDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          isExpanded: true,
          value: options.containsKey(value) ? value : null,
          items: [
            for (final entry in options.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

class _StationPanel extends StatelessWidget {
  const _StationPanel({required this.station, this.selected});
  final MapStation station;
  final MapContact? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final reference =
        selected ??
        station.logs.where((log) => log.distanceKm != null).lastOrNull ??
        station.logs.last;
    final location = station.location;
    return _MapSheet(
      title: station.call,
      subtitle: reference.log.qth?.value,
      actions: [
        if (location != null)
          TextButton(
            onPressed: () => Navigator.of(
              context,
            ).pop<(QsoDraft?, GeoPoint?)>((null, location.point)),
            child: Text(l10n.qsoMapGrid),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.qsoMapDone),
        ),
      ],
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              reference.distanceKm == null
                  ? '—'
                  : _mapDistance(context, reference),
              style: theme.textTheme.appPageTitle.appTabular,
            ),
            if (station.firstCall)
              Chip(
                label: Text(l10n.qsoMapFirst),
                backgroundColor: theme.colorScheme.primaryContainer,
              ),
          ],
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              location == null
                  ? l10n.qsoMapUnknownHint
                  : [
                      '${location.grid} · ${_locationDescription(context, location)}',
                      if (reference.origin case final origin?)
                        l10n.qsoMapOriginSource(
                          _locationDescription(context, origin),
                          origin.grid,
                        )
                      else
                        l10n.qsoMapMissingOrigin,
                      if (reference.distanceKm != null)
                        l10n.qsoMapDistanceLog(
                          _mapDateTime(context, reference.localTime),
                        ),
                    ].join('\n'),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.qsoMapRelatedLogs(station.logs.length),
          style: theme.textTheme.appCompactTitle,
        ),
        for (final log in station.logs) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${_mapDateTime(context, log.localTime)} · ${log.band} ${log.mode}',
            ),
            subtitle: Text(
              [
                if (log.log.frequency.value.trim().isNotEmpty)
                  '${log.log.frequency.value} MHz',
                if (log.device.isNotEmpty) log.device,
                ...log.activities.where((activity) => activity.isNotEmpty),
                if (log.log.sentRst.value.isNotEmpty ||
                    log.log.receivedRst.value.isNotEmpty)
                  'RST ${log.log.sentRst.value} / ${log.log.receivedRst.value}',
                if (log.log.mapDetails.dxcc case final code?) 'DXCC $code',
                if (log.distanceKm != null) _mapDistance(context, log),
                if (log.firstCall) l10n.qsoMapFirst,
                if (log.firstGrid) l10n.qsoMapNewGrid,
              ].join(' · '),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).pop<(QsoDraft?, GeoPoint?)>((log.log, null)),
          ),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

String _locationDescription(BuildContext context, QsoMapLocation location) {
  final l10n = context.l10n;
  final source = switch (location.source) {
    QsoLocationSource.log => l10n.qsoMapLogLocation,
    QsoLocationSource.adif => 'ADIF',
    QsoLocationSource.station => l10n.stationLocation,
  };
  return location.estimated ? '$source · ${l10n.qsoMapGridEstimate}' : source;
}

String _mapDateTime(BuildContext context, DateTime time) =>
    DateFormat.yMMMd(context.l10n.localeName).add_Hm().format(time);

String _mapDistance(BuildContext context, MapContact log) {
  final distance = NumberFormat.decimalPattern(
    context.l10n.localeName,
  ).format(log.distanceKm!.round());
  return log.estimated
      ? context.l10n.qsoMapApproxDistance(distance)
      : '$distance km';
}

String _mapSummaryLine(BuildContext context, MapSummary summary) {
  final l10n = context.l10n;
  if (summary.logs.isEmpty) return l10n.qsoMapContacts(0);
  final first = summary.logs.first.localTime;
  final last = summary.logs.last.localTime;
  final date = DateFormat.MMMd(l10n.localeName);
  final time = DateFormat.Hm(l10n.localeName);
  final interval = DateUtils.isSameDay(first, last)
      ? '${date.format(first)} · ${time.format(first)}–${time.format(last)}'
      : '${date.format(first)}–${date.format(last)}';
  return '$interval · ${l10n.qsoMapContacts(summary.logs.length)}';
}

String _mapPeriodLabel(
  BuildContext context,
  MapFilter filter,
) => switch (filter.period) {
  MapPeriod.all => context.l10n.qsoMapAllTime,
  MapPeriod.session => context.l10n.qsoMapThisSession,
  MapPeriod.range =>
    '${DateFormat.yMMMd(context.l10n.localeName).format(filter.start!)} – '
        '${DateFormat.yMMMd(context.l10n.localeName).format(DateTime(filter.end!.year, filter.end!.month, filter.end!.day - 1))}',
};

class _MapDetailsDialog extends StatefulWidget {
  const _MapDetailsDialog({
    required this.details,
    required this.stationLocation,
  });
  final QsoMapDetails details;
  final String? stationLocation;

  @override
  State<_MapDetailsDialog> createState() => _MapDetailsDialogState();
}

class _MapDetailsDialogState extends State<_MapDetailsDialog> {
  final _form = GlobalKey<FormState>();
  late String _contact = widget.details.contact?.input ?? '';
  late String _origin = widget.details.origin?.input ?? '';
  late String _entity = widget.details.dxcc?.toString() ?? '';
  late String _activity = widget.details.activity ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inherited = QsoMapLocation.parse(widget.stationLocation);
    String? validateLocation(String? input) =>
        (input?.trim().isEmpty ?? true) || QsoMapLocation.parse(input) != null
        ? null
        : l10n.qsoMapInvalidLocation;
    return _AppDialog(
      title: Text(l10n.qsoMapLogFields),
      showClose: true,
      onClose: () => Navigator.of(context).pop(),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.qsoMapLocationHint),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _contact,
              decoration: InputDecoration(
                labelText: l10n.qsoMapContactLocation,
              ),
              onChanged: (value) => _contact = value,
              validator: validateLocation,
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _origin,
              decoration: InputDecoration(
                labelText: l10n.qsoMapOrigin,
                hintText: inherited?.input,
              ),
              onChanged: (value) => _origin = value,
              validator: validateLocation,
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _entity,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: InputDecoration(labelText: l10n.qsoMapDxccCode),
              onChanged: (value) => _entity = value,
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _activity,
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: InputDecoration(labelText: l10n.qsoMapActivity),
              onChanged: (value) => _activity = value,
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final activity = _activity.trim();
            Navigator.of(context).pop(
              QsoMapDetails(
                contact: _contact.trim() == widget.details.contact?.input
                    ? widget.details.contact
                    : QsoMapLocation.parse(_contact),
                origin: _origin.trim() == widget.details.origin?.input
                    ? widget.details.origin
                    : QsoMapLocation.parse(_origin),
                dxcc: int.tryParse(_entity),
                activity: ['POTA', 'SOTA'].contains(activity.toUpperCase())
                    ? activity.toUpperCase()
                    : activity.isEmpty
                    ? null
                    : activity,
                pota: widget.details.pota,
                sota: widget.details.sota,
                contactPota: widget.details.contactPota,
                contactSota: widget.details.contactSota,
                fieldProgram: widget.details.fieldProgram,
                activationNumber: widget.details.activationNumber,
                stationCallsign: widget.details.stationCallsign,
                fieldActivityEdited: widget.details.fieldActivityEdited,
              ),
            );
          },
          child: Text(l10n.qsoMapDone),
        ),
      ],
    );
  }
}
