import 'dart:math' as math;

import 'qso_activation.dart';

enum QsoLocationSource { log, adif, station }

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  static GeoPoint? validated(double? lat, double? lon) {
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180) {
      return null;
    }
    return GeoPoint(lat, lon);
  }

  String get grid {
    final x = (wrapLongitude(longitude) + 180).toInt();
    final y = (latitude + 90).clamp(0, 179.9999999).toInt();
    return '${String.fromCharCode(65 + x ~/ 20)}'
        '${String.fromCharCode(65 + y ~/ 10)}${x % 20 ~/ 2}${y % 10}';
  }

  String get coordinates => '$latitude, $longitude';
}

final _maidenhead = RegExp(r'^[A-R]{2}[0-9]{2}(?:[A-X]{2}(?:[0-9]{2})?)?$');

String? normalizeGrid(String? text) {
  final grid = text?.trim().toUpperCase();
  return grid != null && _maidenhead.hasMatch(grid) ? grid : null;
}

GeoPoint gridSouthWest(String grid) => GeoPoint(
  (grid.codeUnitAt(1) - 65) * 10.0 + int.parse(grid[3]) - 90,
  (grid.codeUnitAt(0) - 65) * 20.0 + int.parse(grid[2]) * 2 - 180,
);

GeoPoint gridCenter(String grid) {
  final corner = gridSouthWest(grid);
  var latitude = corner.latitude;
  var longitude = corner.longitude;
  var height = 1.0;
  var width = 2.0;
  if (grid.length >= 6) {
    height /= 24;
    width /= 24;
    longitude += (grid.codeUnitAt(4) - 65) * width;
    latitude += (grid.codeUnitAt(5) - 65) * height;
  }
  if (grid.length == 8) {
    height /= 10;
    width /= 10;
    longitude += int.parse(grid[6]) * width;
    latitude += int.parse(grid[7]) * height;
  }
  return GeoPoint(latitude + height / 2, longitude + width / 2);
}

class QsoMapLocation {
  const QsoMapLocation({this.coordinates, this.locator, required this.source})
    : assert(coordinates != null || locator != null);

  final GeoPoint? coordinates;
  final String? locator;
  final QsoLocationSource source;

  bool get estimated => coordinates == null;
  GeoPoint get point => coordinates ?? gridCenter(locator!);
  String get grid => coordinates?.grid ?? locator!.substring(0, 4);
  String get input => coordinates?.coordinates ?? locator!;

  static QsoMapLocation? parse(
    String? text, {
    QsoLocationSource source = QsoLocationSource.log,
  }) {
    final locator = normalizeGrid(text);
    if (locator != null) {
      return QsoMapLocation(locator: locator, source: source);
    }
    final parts = text?.trim().split(',');
    if (parts?.length != 2) return null;
    final coordinates = GeoPoint.validated(
      double.tryParse(parts![0]),
      double.tryParse(parts[1]),
    );
    return coordinates == null
        ? null
        : QsoMapLocation(coordinates: coordinates, source: source);
  }

  Map<String, Object?> toJson() => {
    if (coordinates case final point?)
      'point': [point.latitude, point.longitude],
    if (locator != null) 'grid': locator,
    'source': source.name,
  };

  static QsoMapLocation? fromJson(Object? value) {
    if (value is! Map) return null;
    final point = value['point'];
    final coordinates = point is List && point.length == 2
        ? GeoPoint.validated(
            (point[0] as num?)?.toDouble(),
            (point[1] as num?)?.toDouble(),
          )
        : null;
    final locator = normalizeGrid(value['grid'] as String?);
    final source = QsoLocationSource.values.asNameMap()[value['source']];
    return (coordinates == null && locator == null) || source == null
        ? null
        : QsoMapLocation(
            coordinates: coordinates,
            locator: locator,
            source: source,
          );
  }
}

class QsoMapDetails {
  const QsoMapDetails({
    this.contact,
    this.origin,
    this.dxcc,
    this.activity,
    this.pota,
    this.sota,
    this.contactPota,
    this.contactSota,
    this.fieldProgram,
    this.activationNumber,
    this.stationCallsign,
    this.fieldActivityEdited = false,
  });

  factory QsoMapDetails.forActivation(StationActivation? activation) =>
      QsoMapDetails(
        pota: activation?.program == FieldProgram.pota
            ? activation!.reference
            : null,
        sota: activation?.program == FieldProgram.sota
            ? activation!.reference
            : null,
        fieldProgram: activation?.program,
        activationNumber: activation?.number,
        stationCallsign: activation?.callsign,
      );

  final QsoMapLocation? contact;
  final QsoMapLocation? origin;
  final int? dxcc;
  final String? activity;
  final String? pota;
  final String? sota;
  final String? contactPota;
  final String? contactSota;
  final FieldProgram? fieldProgram;
  final String? activationNumber;
  final String? stationCallsign;
  final bool fieldActivityEdited;

  bool get hasPota => pota != null || contactPota != null;
  bool get hasSota => sota != null || contactSota != null;

  QsoMapDetails withFieldActivity({
    required String? pota,
    required String? sota,
    required String? contactPota,
    required String? contactSota,
    required String? activationNumber,
  }) => QsoMapDetails(
    contact: contact,
    origin: origin,
    dxcc: dxcc,
    activity: activity,
    pota: pota,
    sota: sota,
    contactPota: contactPota,
    contactSota: contactSota,
    fieldProgram: fieldProgram,
    activationNumber: activationNumber,
    stationCallsign: stationCallsign,
    fieldActivityEdited: true,
  );

  QsoMapDetails forOtherContact() => QsoMapDetails(
    origin: origin,
    pota: pota,
    sota: sota,
    fieldProgram: fieldProgram,
    activationNumber: activationNumber,
    stationCallsign: stationCallsign,
  );

  bool get isEmpty =>
      contact == null &&
      origin == null &&
      dxcc == null &&
      activity == null &&
      !hasPota &&
      !hasSota &&
      fieldProgram == null &&
      activationNumber == null &&
      stationCallsign == null &&
      !fieldActivityEdited;

  Map<String, Object?> toJson() => {
    if (contact != null) 'contact': contact!.toJson(),
    if (origin != null) 'origin': origin!.toJson(),
    if (dxcc != null) 'dxcc': dxcc,
    if (activity != null) 'activity': activity,
    if (pota != null) 'pota': pota,
    if (sota != null) 'sota': sota,
    if (contactPota != null) 'contactPota': contactPota,
    if (contactSota != null) 'contactSota': contactSota,
    if (fieldProgram != null) 'fieldProgram': fieldProgram!.name,
    if (activationNumber != null) 'activationNumber': activationNumber,
    if (stationCallsign != null) 'stationCallsign': stationCallsign,
    if (fieldActivityEdited) 'fieldActivityEdited': true,
  };

  static QsoMapDetails fromJson(Object? value) => value is! Map
      ? const QsoMapDetails()
      : QsoMapDetails(
          contact: QsoMapLocation.fromJson(value['contact']),
          origin: QsoMapLocation.fromJson(value['origin']),
          dxcc: value['dxcc'] as int?,
          activity: value['activity'] as String?,
          pota: value['pota'] as String?,
          sota: value['sota'] as String?,
          contactPota: value['contactPota'] as String?,
          contactSota: value['contactSota'] as String?,
          fieldProgram: FieldProgram.values.asNameMap()[value['fieldProgram']],
          activationNumber: value['activationNumber'] as String?,
          stationCallsign: value['stationCallsign'] as String?,
          fieldActivityEdited: value['fieldActivityEdited'] == true,
        );
}

const earthRadiusKm = 6371.0088;
const _radians = math.pi / 180;

double wrapLongitude(double longitude) => (longitude + 180) % 360 - 180;

double greatCircleKm(GeoPoint from, GeoPoint to) {
  final a = from.latitude * _radians;
  final b = to.latitude * _radians;
  final lat = math.sin((b - a) / 2);
  final lon = math.sin(
    wrapLongitude(to.longitude - from.longitude) * _radians / 2,
  );
  final h = lat * lat + math.cos(a) * math.cos(b) * lon * lon;
  return 2 * earthRadiusKm * math.asin(math.sqrt(h.clamp(0, 1)));
}

List<GeoPoint> greatCirclePoints(GeoPoint from, GeoPoint to) {
  final a = _Vector.fromPoint(from);
  final b = _Vector.fromPoint(to);
  final dot = a.dot(b).clamp(-1, 1).toDouble();
  final angle = math.acos(dot);
  if (angle < 1e-8) return [from, to];
  var perpendicular = b.minusScaled(a, dot);
  if (perpendicular.length < 1e-10) {
    final axis = a.z.abs() < .9
        ? const _Vector(0, 0, 1)
        : const _Vector(1, 0, 0);
    perpendicular = axis.minusScaled(a, axis.dot(a));
  }
  final unit = perpendicular.scale(1 / perpendicular.length);
  final steps = (angle / (2 * _radians)).ceil();
  return [
    from,
    for (var i = 1; i < steps; i++)
      a
          .scale(math.cos(angle * i / steps))
          .minusScaled(unit, -math.sin(angle * i / steps))
          .point,
    to,
  ];
}

class _Vector {
  const _Vector(this.x, this.y, this.z);

  factory _Vector.fromPoint(GeoPoint point) {
    final lat = point.latitude * _radians;
    final lon = point.longitude * _radians;
    return _Vector(
      math.cos(lat) * math.cos(lon),
      math.cos(lat) * math.sin(lon),
      math.sin(lat),
    );
  }

  final double x;
  final double y;
  final double z;

  double dot(_Vector other) => x * other.x + y * other.y + z * other.z;
  double get length => math.sqrt(dot(this));
  _Vector scale(double factor) => _Vector(x * factor, y * factor, z * factor);
  _Vector minusScaled(_Vector other, double factor) =>
      _Vector(x - other.x * factor, y - other.y * factor, z - other.z * factor);
  GeoPoint get point => GeoPoint(
    math.atan2(z, math.sqrt(x * x + y * y)) / _radians,
    math.atan2(y, x) / _radians,
  );
}
