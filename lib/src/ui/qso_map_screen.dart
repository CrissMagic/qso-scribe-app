part of 'screens.dart';

class QsoMapScreen extends ConsumerStatefulWidget {
  const QsoMapScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<QsoMapScreen> createState() => _QsoMapScreenState();
}

class _QsoMapScreenState extends ConsumerState<QsoMapScreen> {
  MapFilter? _filter;
  _MapView _view = _MapView.world;
  GeoPoint? _regionFocus;
  GeoPoint? _gridFocus;
  bool _eastAsiaFocus = false;

  void _selectView(_MapView view) => setState(() => _view = view);

  void _apply(MapFilter filter) => setState(() {
    _filter = filter;
    _regionFocus = null;
    _gridFocus = null;
    _eastAsiaFocus = false;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final logs = ref.watch(qsoLogProvider);
    final sessions = {
      for (final session
          in ref.watch(stationSessionsProvider).asData?.value ??
              <StationSession>[])
        session.id: session,
    };
    final book = ref.watch(_mapLogbookProvider).asData?.value;
    final latest = book?.latestSession;
    final filter =
        _filter ??
        (latest == null
            ? const MapFilter()
            : MapFilter(period: MapPeriod.session, sessionId: latest));
    final summary = book?.summarize(filter);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: widget.onBack),
        title: Text(l10n.qsoMapTitle),
        actions: [
          IconButton(
            tooltip: l10n.qsoMapReport,
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: book == null || book.contacts.isEmpty
                ? null
                : () {
                    _showMapSheet<void>(
                      context,
                      _ReportPanel(
                        book: book,
                        filter: filter,
                        sessions: sessions,
                      ),
                    );
                  },
          ),
        ],
      ),
      body: logs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.qsoMapLoadFailed),
              TextButton(
                onPressed: () => ref.read(qsoLogProvider.notifier).refresh(),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (_) {
          if (book == null || summary == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final text = theme.textTheme;
          final large = MediaQuery.textScalerOf(context).scale(14) > 16.8;
          final station = sessions[filter.sessionId];
          final defaultFocus =
              summary.lastOrigin?.origin?.point ??
              summary.located.firstOrNull?.location?.point;
          final focus = switch (_view) {
            _MapView.world => null,
            _MapView.region => _regionFocus ?? defaultFocus,
            _MapView.grid => _gridFocus ?? defaultFocus,
          };
          final east =
              _eastAsiaFocus ||
              (_regionFocus == null &&
                  focus != null &&
                  _inBounds(focus, _eastAsia));

          return ListView(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.symmetric(
                    horizontal: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  station?.parameters.displayName.isNotEmpty ==
                                          true
                                      ? station!.parameters.displayName
                                      : _mapPeriodLabel(context, filter),
                                  style: text.appMetricValue.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _mapSummaryLine(context, summary),
                                  style: text.appSupporting.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (large)
                            IconButton.outlined(
                              tooltip: l10n.filter,
                              onPressed: () =>
                                  _openFilters(book, filter, sessions),
                              icon: const Icon(Icons.filter_list),
                            )
                          else
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: colors.onSurface,
                                side: BorderSide(color: colors.outlineVariant),
                              ),
                              onPressed: () =>
                                  _openFilters(book, filter, sessions),
                              icon: const Icon(Icons.filter_list, size: 18),
                              label: Text(l10n.filter),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (final view in _MapView.values)
                            Expanded(
                              child: _MapViewButton(
                                view: view,
                                selected: view == _view,
                                onTap: () => _selectView(view),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildMap(book, summary, focus, east, large),
                    if (summary.logs.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _metrics(summary, large),
                      if (summary.unknown.isNotEmpty)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          leading: const Icon(Icons.info_outline, size: 18),
                          title: Text(
                            l10n.qsoMapUnknownCount(summary.unknown.length),
                            style: text.appSupporting,
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => _showStations(
                            l10n.qsoMapUnknown,
                            summary.unknown,
                          ),
                        )
                      else
                        const SizedBox(height: 12),
                      Text(
                        summary.located.isNotEmpty && summary.farthest == null
                            ? l10n.qsoMapMissingOrigin
                            : _view == _MapView.grid
                            ? l10n.qsoMapGridNote
                            : l10n.qsoMapDistanceNote,
                        style: text.appSupporting.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMap(
    MapLogbook book,
    MapSummary summary,
    GeoPoint? focus,
    bool east,
    bool large,
  ) {
    final l10n = context.l10n;
    final outlines = ref.watch(_mapOutlinesProvider);
    final palette = _MapPalette(Theme.of(context));
    final bounds = _boundsFor(_view, focus, eastAsia: east);
    final stations = _view == _MapView.world
        ? summary.located
        : summary.located
              .where((station) => _inBounds(station.location!.point, bounds))
              .toList();
    return LayoutBuilder(
      builder: (context, limits) {
        final height = math.min(limits.maxWidth * (large ? .87 : .93), 390.0);
        final projection = _MapProjection(
          bounds,
          Size(limits.maxWidth - 2, height - 2),
        );
        final clusters = _worldClusters(stations, projection).toList();
        final collapsed = clusters.expand((group) => group.stations).toSet();
        final positions = <Offset, List<MapStation>>{};
        for (final station in stations) {
          if (collapsed.contains(station)) continue;
          final offset = projection.project(station.location!.point);
          (positions[offset] ??= []).add(station);
        }
        final markers = <Offset, MapStation>{};
        for (final entry in positions.entries) {
          if (entry.value.length == 1) {
            markers[entry.key] = entry.value.single;
          } else {
            clusters.add(
              _MapCluster(
                entry.value,
                entry.value.first.location!.point,
                listOnly: true,
              ),
            );
          }
        }
        final actions = <Offset, VoidCallback>{
          for (final entry in markers.entries)
            entry.key: () => _showStation(entry.value),
          for (final cluster in clusters)
            projection.project(cluster.focus): () => _openCluster(cluster),
        };
        final origins = <Offset, QsoMapLocation>{};
        for (final log in summary.logs.reversed) {
          if (log.origin case final origin?) {
            origins.putIfAbsent(projection.project(origin.point), () => origin);
          }
        }
        final cells = _view == _MapView.grid && focus != null
            ? _mapGridCells(projection, summary)
            : const <_MapGridCell>[];
        final viewport = Offset.zero & projection.size;
        final glyphs = [
          for (final point in origins.keys)
            _mapGlyphBounds(point, _originGlyphSize),
          for (final point in markers.keys)
            _mapGlyphBounds(point, _stationGlyphSize),
          for (final cluster in clusters)
            _mapGlyphBounds(
              projection.project(cluster.focus),
              _clusterGlyphSize,
            ),
        ];
        final labels = <_MapLabel>[
          for (final cell in cells)
            if ((cell.contacted || cell.highlighted) &&
                viewport.overlaps(cell.rect))
              (
                text: cell.grid,
                anchor: cell.rect,
                preferred: Alignment.topCenter,
                grid: true,
              ),
          if (summary.lastOrigin?.origin case final origin?)
            if (viewport.contains(projection.project(origin.point)))
              (
                text: l10n.qsoMapOriginMarker,
                anchor: _mapGlyphBounds(
                  projection.project(origin.point),
                  _originGlyphSize,
                ),
                preferred: Alignment.bottomLeft,
                grid: false,
              ),
          for (final cluster in clusters)
            if (cluster.east)
              (
                text: l10n.qsoMapEastAsia,
                anchor: _mapGlyphBounds(
                  projection.project(cluster.focus),
                  _clusterGlyphSize,
                ),
                preferred: Alignment.topCenter,
                grid: false,
              ),
          for (final entry in markers.entries)
            if (viewport.contains(entry.key))
              if (_view == _MapView.region)
                (
                  text: entry.value.call,
                  anchor: _mapGlyphBounds(entry.key, _stationGlyphSize),
                  preferred: Alignment.centerRight,
                  grid: false,
                )
              else if (_view == _MapView.world &&
                  entry.value.logs.contains(summary.farthest))
                (
                  text: '${entry.value.call} · ${l10n.qsoMapFarthest}',
                  anchor: _mapGlyphBounds(entry.key, _stationGlyphSize),
                  preferred: Alignment.topRight,
                  grid: false,
                ),
        ];
        VoidCallback nearestAction(Offset point, VoidCallback fallback) {
          var best = double.infinity;
          var action = fallback;
          for (final candidate in actions.entries) {
            final distance = (point - candidate.key).distanceSquared;
            if (distance < best) {
              best = distance;
              action = candidate.value;
            }
          }
          return action;
        }

        return Container(
          height: math.max(height, summary.located.isEmpty ? 256.0 : 0),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: palette.water,
            border: Border.all(color: palette.colors.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: summary.located.isEmpty
              ? _emptyMap(book, summary)
              : Stack(
                  children: [
                    if (outlines.asData?.value case final polygons?)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _OutlinePainter(polygons, bounds, palette),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _FootprintPainter(
                          bounds: bounds,
                          palette: palette,
                          stations: stations,
                          summary: summary,
                          origins: origins,
                          cells: cells,
                        ),
                      ),
                    ),
                    for (final entry in markers.entries)
                      _marker(
                        entry.value,
                        entry.key,
                        projection.size,
                        palette,
                        summary.farthest,
                        nearestAction: nearestAction,
                      ),
                    for (final cluster in clusters)
                      _clusterMarker(
                        cluster,
                        projection,
                        palette,
                        nearestAction,
                      ),
                    Positioned.fill(
                      child: CustomMultiChildLayout(
                        key: const ValueKey('qso-map-labels'),
                        delegate: _MapLabelLayout(labels, glyphs),
                        children: [
                          LayoutId(
                            id: _MapOverlay.caption,
                            child: _mapCaption(
                              summary,
                              stations,
                              palette,
                              east,
                            ),
                          ),
                          LayoutId(
                            id: _MapOverlay.north,
                            child: IgnorePointer(
                              child: ExcludeSemantics(
                                child: Text(
                                  'N\n↑',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .appMicroLabel
                                      .copyWith(height: 1.05),
                                ),
                              ),
                            ),
                          ),
                          if (_view != _MapView.grid ||
                              summary.logs.any((log) => log.estimated))
                            LayoutId(
                              id: _MapOverlay.legend,
                              child: IgnorePointer(
                                child: _MapLegend(palette: palette),
                              ),
                            ),
                          if (outlines.hasError)
                            LayoutId(
                              id: _MapOverlay.retry,
                              child: IconButton(
                                tooltip: l10n.qsoMapOutlineRetry,
                                onPressed: () =>
                                    ref.invalidate(_mapOutlinesProvider),
                                icon: const Icon(Icons.refresh),
                              ),
                            ),
                          for (final (index, label) in labels.indexed)
                            LayoutId(id: index, child: _MapLabelText(label)),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _mapCaption(
    MapSummary summary,
    List<MapStation> stations,
    _MapPalette palette,
    bool east,
  ) {
    final l10n = context.l10n;
    final label = switch (_view) {
      _MapView.world => l10n.qsoMapWorldCount(summary.located.length),
      _MapView.region => l10n.qsoMapVisibleCount(
        east
            ? '${l10n.qsoMapRegion} · ${l10n.qsoMapEastAsia}'
            : l10n.qsoMapRegion,
        stations.length,
        summary.located.length,
      ),
      _MapView.grid => l10n.qsoMapVisibleCount(
        l10n.qsoMapGrid,
        stations.length,
        summary.located.length,
      ),
    };
    return TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(48, 36),
        foregroundColor: palette.colors.onSurfaceVariant,
      ),
      icon: const Icon(Icons.location_on_outlined, size: 15),
      onPressed: () => _showStations(l10n.qsoMapLocated, stations),
      label: Text(label, style: Theme.of(context).textTheme.appMetadata),
    );
  }

  List<_MapCluster> _worldClusters(
    List<MapStation> stations,
    _MapProjection projection,
  ) {
    if (_view != _MapView.world) return const [];
    final asia = stations
        .where((station) => _inBounds(station.location!.point, _eastAsia))
        .toSet();
    final closeBy = <(int, int), List<MapStation>>{};
    for (final station in stations) {
      if (asia.length > 1 && asia.contains(station)) continue;
      final offset = projection.project(station.location!.point);
      final key = ((offset.dx / 25).floor(), (offset.dy / 25).floor());
      (closeBy[key] ??= []).add(station);
    }
    return [
      if (asia.length > 1)
        _MapCluster(asia.toList(), const GeoPoint(41, 138), east: true),
      for (final group in closeBy.values)
        if (group.length > 2 ||
            (group.length == 2 &&
                (projection.project(group.first.location!.point) -
                            projection.project(group.last.location!.point))
                        .distance <
                    10))
          _MapCluster(group, group.first.location!.point),
    ];
  }

  Widget _clusterMarker(
    _MapCluster cluster,
    _MapProjection projection,
    _MapPalette palette,
    _MapTapResolver nearestAction,
  ) {
    final l10n = context.l10n;
    final colors = palette.colors;
    final at = projection.project(cluster.focus);
    return _mapMarkerButton(
      location: at,
      size: projection.size,
      label: cluster.listOnly
          ? l10n.qsoMapCoincidentStations(cluster.stations.length)
          : l10n.qsoMapExpandCluster(cluster.stations.length),
      onTap: () => _openCluster(cluster),
      nearestAction: nearestAction,
      marker: Container(
        width: _clusterGlyphSize,
        height: _clusterGlyphSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          shape: BoxShape.circle,
          border: Border.all(color: colors.primary, width: 2),
        ),
        child: FittedBox(
          child: Text(
            '${cluster.stations.length}',
            style: TextStyle(
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  void _openCluster(_MapCluster cluster) {
    if (cluster.listOnly) {
      _showStations(context.l10n.qsoMapLocated, cluster.stations);
      return;
    }
    setState(() {
      _regionFocus = cluster.focus;
      _eastAsiaFocus = cluster.east;
      _view = _MapView.region;
    });
  }

  Widget _marker(
    MapStation station,
    Offset at,
    Size size,
    _MapPalette palette,
    MapContact? farthest, {
    required _MapTapResolver nearestAction,
  }) {
    final isFarthest = station.logs.contains(farthest);
    final estimates = station.location!.estimated;
    final color = estimates ? palette.estimate : palette.colors.primary;
    return _mapMarkerButton(
      location: at,
      size: size,
      label: context.l10n.qsoMapStationAction(
        station.call,
        station.logs.length,
      ),
      onTap: () => _showStation(station),
      nearestAction: nearestAction,
      marker: CustomPaint(
        size: const Size.square(_stationGlyphSize),
        painter: _StationMarker(
          color,
          palette.colors.surface,
          estimates,
          station.firstCall || isFarthest,
        ),
      ),
    );
  }

  Widget _mapMarkerButton({
    required Offset location,
    required Size size,
    required String label,
    required VoidCallback onTap,
    required _MapTapResolver nearestAction,
    required Widget marker,
  }) {
    // The glyph stays at the geographic position even at the edge of the map.
    final left = (location.dx - 24)
        .clamp(0.0, math.max(0.0, size.width - 48))
        .toDouble();
    final top = (location.dy - 24)
        .clamp(0.0, math.max(0.0, size.height - 48))
        .toDouble();
    VoidCallback? pointerAction;
    return Positioned(
      left: left,
      top: top,
      width: 48,
      height: 48,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          // Touch targets overlap in dense areas. Resolve against the visible
          // glyphs so a neighboring target cannot capture the wrong station.
          onTapDown: (details) => pointerAction = nearestAction(
            details.localPosition + Offset(left, top),
            onTap,
          ),
          onTapCancel: () => pointerAction = null,
          onTap: () {
            final action = pointerAction ?? onTap;
            pointerAction = null;
            action();
          },
          customBorder: const CircleBorder(),
          child: ExcludeSemantics(
            child: Transform.translate(
              offset: location - Offset(left + 24, top + 24),
              transformHitTests: false,
              child: Center(child: marker),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyMap(MapLogbook book, MapSummary summary) {
    final l10n = context.l10n;
    final empty = book.contacts.isEmpty;
    final noResults = summary.logs.isEmpty && !empty;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(empty ? Icons.history : Icons.location_off_outlined),
            const SizedBox(height: 8),
            Text(
              empty
                  ? l10n.qsoMapEmpty
                  : noResults
                  ? l10n.qsoMapNoResults
                  : l10n.qsoMapUnknown,
              style: Theme.of(context).textTheme.appSectionTitle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              empty
                  ? l10n.qsoMapEmptyHint
                  : noResults
                  ? l10n.qsoMapNoResultsHint
                  : l10n.qsoMapUnknownHint,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: empty
                  ? () {
                      final navigator = Navigator.of(context);
                      widget.onBack();
                      navigator.push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ImportScreen(),
                        ),
                      );
                    }
                  : noResults
                  ? () => _apply(const MapFilter())
                  : () => _showStations(l10n.qsoMapUnknown, summary.unknown),
              child: Text(
                empty
                    ? l10n.qsoMapBackToImport
                    : noResults
                    ? l10n.clearFilters
                    : l10n.qsoMapUnknownAction,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metrics(MapSummary summary, bool large) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final farthest = summary.farthest;
    final far = _MapMetric(
      title: l10n.qsoMapFarthest,
      value: farthest == null ? '—' : _mapDistance(context, farthest),
      detail: farthest == null
          ? l10n.qsoMapUnknown
          : '${farthest.call} · ${farthest.contact!.grid}',
      onTap: farthest == null
          ? null
          : () => _showStation(
              summary.stations.firstWhere(
                (station) => station.logs.contains(farthest),
              ),
              selected: farthest,
            ),
    );
    final first = _MapMetric(
      title: l10n.qsoMapFirst,
      value: '${summary.firstCalls.length}',
      unit: l10n.qsoMapStationUnit,
      detail: l10n.qsoMapFirstNote,
      onTap: () => _showStations(
        l10n.qsoMapFirst,
        summary.stations.where((station) => station.firstCall).toList(),
      ),
    );
    final grid = _MapMetric(
      title: l10n.qsoMapProgress,
      value: '${summary.grids.length}',
      unit: l10n.qsoMapGridUnit,
      detail: l10n.qsoMapNewGrids(summary.newGrids.length),
      positive: true,
      onTap: () => setState(() {
        _gridFocus = null;
        _view = _MapView.grid;
      }),
    );
    final divider = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 63,
        child: VerticalDivider(
          width: 1,
          thickness: 1,
          color: colors.outlineVariant,
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                far,
                Row(
                  children: [
                    Expanded(child: first),
                    divider,
                    Expanded(child: grid),
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: far),
                divider,
                Expanded(child: first),
                divider,
                Expanded(child: grid),
              ],
            ),
    );
  }

  Future<void> _openFilters(
    MapLogbook book,
    MapFilter filter,
    Map<String, StationSession> sessions,
  ) async {
    final next = await _showMapSheet<MapFilter>(
      context,
      _FilterPanel(book: book, initial: filter, sessions: sessions),
    );
    if (mounted && next != null) _apply(next);
  }

  void _showStations(String title, List<MapStation> stations) {
    _showMapSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => _MapSheet(
          title: title,
          children: [
            if (stations.isEmpty) Text(context.l10n.qsoMapNoResults),
            for (final station in stations)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(station.call),
                subtitle: Text(
                  station.location?.grid ?? context.l10n.qsoMapUnknown,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showStation(station);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showStation(MapStation station, {MapContact? selected}) async {
    final action = await _showMapSheet<(QsoDraft?, GeoPoint?)>(
      context,
      _StationPanel(station: station, selected: selected),
    );
    if (!mounted || action == null) return;
    final (draft, point) = action;
    if (draft != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => QsoReviewScreen(draft: draft)),
      );
    } else if (point != null) {
      setState(() {
        _gridFocus = point;
        _view = _MapView.grid;
      });
    }
  }
}

final _mapLogbookProvider = Provider<AsyncValue<MapLogbook>>(
  (ref) => ref.watch(qsoLogProvider).whenData(MapLogbook.new),
);

class _MapCluster {
  const _MapCluster(
    this.stations,
    this.focus, {
    this.east = false,
    this.listOnly = false,
  });
  final List<MapStation> stations;
  final GeoPoint focus;
  final bool east;
  final bool listOnly;
}

typedef _MapTapResolver =
    VoidCallback Function(Offset point, VoidCallback fallback);

class _MapViewButton extends StatelessWidget {
  const _MapViewButton({
    required this.view,
    required this.selected,
    required this.onTap,
  });
  final _MapView view;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final (label, icon) = switch (view) {
      _MapView.world => (l10n.qsoMapWorld, Icons.language),
      _MapView.region => (l10n.qsoMapRegion, Icons.map_outlined),
      _MapView.grid => (l10n.qsoMapGrid, Icons.grid_on),
    };
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: selected
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
          backgroundColor: selected
              ? colors.primaryContainer
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Wrap(
          spacing: 6,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 17),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _MapMetric extends StatelessWidget {
  const _MapMetric({
    required this.title,
    required this.value,
    required this.detail,
    required this.onTap,
    this.unit,
    this.positive = false,
  });
  final String title, value, detail;
  final String? unit;
  final VoidCallback? onTap;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 14, 7, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.appSupporting.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                text: value,
                children: [
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.appSupporting,
                    ),
                ],
              ),
              style: theme.textTheme.appMetricValue.appTabular,
            ),
            Text(
              detail,
              style: theme.textTheme.appMicroLabel.copyWith(
                color: positive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.palette});
  final _MapPalette palette;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = Theme.of(context).textTheme.appMicroLabel;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.colors.surface.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            Text.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(
                    text: '━ ',
                    style: TextStyle(color: palette.colors.primary),
                  ),
                  TextSpan(text: l10n.qsoMapLogLocation),
                ],
              ),
            ),
            Text.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(
                    text: '┄ ',
                    style: TextStyle(color: palette.estimate),
                  ),
                  TextSpan(text: l10n.qsoMapGridEstimate),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StationMarker extends CustomPainter {
  const _StationMarker(
    this.color,
    this.surface,
    this.estimated,
    this.highlight,
  );
  final Color color, surface;
  final bool estimated, highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final border = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    if (highlight) {
      canvas.drawCircle(
        center,
        10.5,
        Paint()
          ..color = color.withValues(alpha: .52)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    canvas.drawCircle(center, 7, Paint()..color = surface);
    if (estimated) {
      for (var i = 0; i < 6; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: 7),
          i * math.pi / 3,
          math.pi / 5,
          false,
          border,
        );
      }
    } else {
      canvas.drawCircle(center, 7, border);
    }
    canvas.drawCircle(center, 3.1, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StationMarker oldDelegate) =>
      color != oldDelegate.color ||
      surface != oldDelegate.surface ||
      estimated != oldDelegate.estimated ||
      highlight != oldDelegate.highlight;
}
