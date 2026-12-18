part of 'screens.dart';

enum _MapView { world, region, grid }

typedef _GeoBounds = ({double west, double east, double south, double north});

const _world = (west: -180.0, east: 180.0, south: -58.0, north: 82.0);
const _eastAsia = (west: 96.0, east: 155.0, south: -10.0, north: 52.0);

bool _inBounds(GeoPoint point, _GeoBounds bounds) {
  final middle = (bounds.west + bounds.east) / 2;
  final longitude = middle + wrapLongitude(point.longitude - middle);
  return longitude >= bounds.west &&
      longitude <= bounds.east &&
      point.latitude >= bounds.south &&
      point.latitude <= bounds.north;
}

_GeoBounds _boundsFor(_MapView view, GeoPoint? focus, {bool eastAsia = false}) {
  if (view == _MapView.world || focus == null) return _world;
  if (view == _MapView.region) {
    if (eastAsia) return _eastAsia;
    final lat = focus.latitude.clamp(-63.0, 63.0);
    return (
      west: focus.longitude - 29,
      east: focus.longitude + 30,
      south: lat - 27,
      north: lat + 27,
    );
  }
  final corner = gridSouthWest(focus.grid);
  final south = (corner.latitude - 10).clamp(-90.0, 72.0);
  return (
    west: corner.longitude - 6,
    east: corner.longitude + 10,
    south: south,
    north: south + 18,
  );
}

class _MapProjection {
  _MapProjection(this.bounds, this.size);

  final _GeoBounds bounds;
  final Size size;
  late final double middle = (bounds.west + bounds.east) / 2;
  late final double vertical =
      (_mercator(bounds.north) + _mercator(bounds.south)) / 2;
  late final double scale = math.min(
    size.width / (bounds.east - bounds.west),
    size.height / (_mercator(bounds.north) - _mercator(bounds.south)),
  );

  static double _mercator(double latitude) =>
      math.log(
        math.tan(math.pi / 4 + latitude.clamp(-89.0, 89.0) * math.pi / 360),
      ) *
      180 /
      math.pi;

  Offset project(GeoPoint point) =>
      raw(point.latitude, middle + wrapLongitude(point.longitude - middle));

  Offset raw(double latitude, double longitude) => Offset(
    (longitude - middle) * scale + size.width / 2,
    (vertical - _mercator(latitude)) * scale + size.height / 2,
  );
}

typedef _MapPolygon = ({List<List<GeoPoint>> rings, _GeoBounds bounds});

List<_MapPolygon> _decodeMapPolygons(String source) {
  return (jsonDecode(source) as List).map((polygon) {
    var west = 180.0, east = -180.0, south = 90.0, north = -90.0;
    final rings = <List<GeoPoint>>[];
    for (final ring in polygon as List) {
      rings.add([
        for (final [num lon, num lat] in ring as List)
          GeoPoint(lat.toDouble(), lon.toDouble()),
      ]);
    }
    for (final point in rings.first) {
      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);
    }
    return (
      rings: rings,
      bounds: (west: west, east: east, south: south, north: north),
    );
  }).toList();
}

final _mapOutlinesProvider = FutureProvider<List<_MapPolygon>>((ref) async {
  final source = await rootBundle.loadString(
    'assets/maps/natural-earth-50m.json',
  );
  return compute(_decodeMapPolygons, source);
});

class _MapPalette {
  _MapPalette(ThemeData theme)
    : water = theme.brightness == Brightness.dark
          ? const Color(0xff0c1d28)
          : const Color(0xffe6eff0),
      land = theme.brightness == Brightness.dark
          ? const Color(0xff1b3031)
          : const Color(0xffd6e2d8),
      border = theme.brightness == Brightness.dark
          ? const Color(0xff38524f)
          : const Color(0xffa8bdb2),
      guides = theme.brightness == Brightness.dark
          ? const Color(0xff254049)
          : const Color(0xffbdcfd0),
      estimate = theme.brightness == Brightness.dark
          ? const Color(0xfffbbf24)
          : const Color(0xffb45309),
      colors = theme.colorScheme;

  final Color water, land, border, guides, estimate;
  final ColorScheme colors;
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.polygons, this.bounds, this.palette);

  final List<_MapPolygon> polygons;
  final _GeoBounds bounds;
  final _MapPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final projection = _MapProjection(bounds, size);
    final fill = Paint()..color = palette.land;
    final border = Paint()
      ..color = palette.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = .55;
    final top = projection.raw(89, 0).dy;
    final bottom = projection.raw(-89, 0).dy;
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
    for (final polygon in polygons) {
      final extents = polygon.bounds;
      if (projection.raw(extents.north, 0).dy > size.height ||
          projection.raw(extents.south, 0).dy < 0) {
        continue;
      }
      for (final shift in [-360.0, 0.0, 360.0]) {
        if (projection.raw(0, extents.east + shift).dx < 0 ||
            projection.raw(0, extents.west + shift).dx > size.width) {
          continue;
        }
        final path = Path()..fillType = PathFillType.evenOdd;
        for (final ring in polygon.rings) {
          path.addPolygon([
            for (final point in ring)
              projection.raw(point.latitude, point.longitude + shift),
          ], true);
        }
        canvas.drawPath(path, fill);
        canvas.drawPath(path, border);
      }
    }
    final line = Paint()
      ..color = palette.guides.withValues(alpha: .55)
      ..strokeWidth = .7;
    final step = bounds == _world ? 60 : 10;
    for (
      var lon = (bounds.west / step).ceil() * step;
      lon <= bounds.east;
      lon += step
    ) {
      final x = projection.raw(0, lon.toDouble()).dx;
      canvas.drawLine(
        Offset(x, math.max(18, top)),
        Offset(x, math.min(size.height - 18, bottom)),
        line,
      );
    }
    for (var lat = -80; lat <= 80; lat += step ~/ 2) {
      final y = projection.raw(lat.toDouble(), 0).dy;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      oldDelegate.bounds != bounds ||
      oldDelegate.polygons != polygons ||
      oldDelegate.palette.land != palette.land;
}

class _FootprintPainter extends CustomPainter {
  const _FootprintPainter({
    required this.bounds,
    required this.palette,
    required this.stations,
    required this.summary,
    required this.grid,
    required this.origin,
    required this.originLabel,
    required this.textDirection,
    required this.showGrid,
  });

  final _GeoBounds bounds;
  final _MapPalette palette;
  final List<MapStation> stations;
  final MapSummary summary;
  final bool grid;
  final MapContact? origin;
  final String originLabel;
  final TextDirection textDirection;
  final bool showGrid;

  @override
  void paint(Canvas canvas, Size size) {
    final projection = _MapProjection(bounds, size);
    final paint = Paint()..strokeWidth = .75;
    final primary = palette.colors.primary;
    canvas.clipRect(Offset.zero & size);
    if (grid && showGrid) {
      final originGrid = origin?.origin?.grid;
      for (
        var lon = (bounds.west / 2).floor() * 2;
        lon < bounds.east;
        lon += 2
      ) {
        for (var lat = bounds.south.floor(); lat < bounds.north; lat++) {
          if (lat < -90 || lat >= 90) continue;
          final cell = GeoPoint(lat + .5, wrapLongitude(lon + 1));
          final rect = Rect.fromPoints(
            projection.raw(lat.toDouble(), lon.toDouble()),
            projection.raw(lat + 1, lon + 2),
          );
          final contacted = summary.grids.contains(cell.grid);
          final highlight =
              cell.grid == originGrid || summary.newGrids.contains(cell.grid);
          if (contacted || highlight) {
            paint.color = primary.withValues(alpha: highlight ? .21 : .10);
            paint.style = PaintingStyle.fill;
            canvas.drawRect(rect, paint);
            _mapLabel(
              canvas,
              cell.grid,
              rect.topCenter.translate(0, 1),
              textDirection,
              palette,
              fontSize: 8,
            );
          }
          paint.color = palette.guides;
          paint.style = PaintingStyle.stroke;
          canvas.drawRect(rect, paint);
        }
      }
    }
    final drawn = <(double, double, double, double, bool)>{};
    final contacts = stations.expand((station) => station.logs).toList();
    // Paint the farthest route last so it remains identifiable.
    final farthest = summary.farthest;
    if (farthest != null && contacts.remove(farthest)) contacts.add(farthest);
    for (final log in contacts) {
      final start = log.origin?.point;
      final end = log.contact?.point;
      if (start == null || end == null) continue;
      final isFarthest = log == farthest;
      final segment = (
        start.latitude,
        start.longitude,
        end.latitude,
        end.longitude,
        log.estimated,
      );
      if (!drawn.add(segment) && !isFarthest) continue;
      paint
        ..color = log.estimated
            ? palette.estimate
            : primary.withValues(alpha: isFarthest ? .95 : .56)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isFarthest ? 1.8 : 1.05;
      final path = _routePath(projection, greatCirclePoints(start, end));
      final line = log.estimated ? _dashedPath(path) : path;
      // Draw wrapped copies so the route continues at the opposite map edge.
      for (final shift in [-360.0, 0.0, 360.0]) {
        canvas.drawPath(line.shift(Offset(shift * projection.scale, 0)), paint);
      }
    }
    final originPoints = <(double, double)>{};
    for (final log in summary.logs.reversed) {
      final location = log.origin;
      if (location == null) continue;
      final point = location.point;
      if (!originPoints.add((point.latitude, point.longitude))) continue;
      final offset = projection.project(point);
      final color = location.estimated ? palette.estimate : primary;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: offset, width: 14, height: 14),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = color);
      canvas.drawRRect(
        rect,
        Paint()
          ..color = palette.colors.surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      final symbol = Paint()
        ..color = palette.colors.surface
        ..strokeWidth = 1;
      canvas.drawLine(offset.translate(-3, 3), offset.translate(3, -3), symbol);
      canvas.drawArc(
        Rect.fromCenter(center: offset.translate(-2, 2), width: 8, height: 8),
        -math.pi / 2,
        math.pi / 2,
        false,
        symbol..style = PaintingStyle.stroke,
      );
      if (log == origin && (Offset.zero & size).contains(offset)) {
        _mapLabel(
          canvas,
          originLabel,
          offset.translate(-20, 9),
          textDirection,
          palette,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FootprintPainter oldDelegate) =>
      oldDelegate.bounds != bounds ||
      oldDelegate.summary != summary ||
      oldDelegate.grid != grid ||
      oldDelegate.palette.land != palette.land;
}

Path _routePath(_MapProjection projection, List<GeoPoint> points) {
  var longitude =
      projection.middle +
      wrapLongitude(points.first.longitude - projection.middle);
  final route = Path()
    ..moveTo(
      projection.raw(points.first.latitude, longitude).dx,
      projection.raw(points.first.latitude, longitude).dy,
    );
  for (var i = 1; i < points.length; i++) {
    longitude += wrapLongitude(points[i].longitude - points[i - 1].longitude);
    final point = projection.raw(points[i].latitude, longitude);
    route.lineTo(point.dx, point.dy);
  }
  return route;
}

Path _dashedPath(Path path) {
  final dashed = Path();
  for (final metric in path.computeMetrics()) {
    for (var offset = 0.0; offset < metric.length; offset += 8) {
      dashed.addPath(
        metric.extractPath(offset, math.min(offset + 4.5, metric.length)),
        Offset.zero,
      );
    }
  }
  return dashed;
}

void _mapLabel(
  Canvas canvas,
  String label,
  Offset center,
  TextDirection direction,
  _MapPalette palette, {
  double fontSize = 10,
}) {
  final text = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: palette.colors.onSurface,
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        shadows: [Shadow(color: palette.colors.surface, blurRadius: 3)],
      ),
    ),
    maxLines: 1,
    textDirection: direction,
  )..layout();
  text.paint(canvas, center.translate(-text.width / 2, 0));
  text.dispose();
}
