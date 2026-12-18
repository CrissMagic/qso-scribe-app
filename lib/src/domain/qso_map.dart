import 'app_models.dart';
import 'qso_geography.dart';
import 'qso_radio.dart';

enum MapPeriod { all, session, range }

class MapFilter {
  const MapFilter({
    this.activity,
    this.band,
    this.mode,
    this.device,
    this.period = MapPeriod.all,
    this.sessionId,
    this.start,
    this.end,
  });

  final String? activity;
  final String? band;
  final String? mode;
  final String? device;
  final MapPeriod period;
  final String? sessionId;
  final DateTime? start;
  final DateTime? end;

  bool matches(MapContact contact, {bool applyPeriod = true}) =>
      (activity == null || contact.activities.contains(activity)) &&
      (band == null || contact.band == band) &&
      (mode == null || contact.mode == mode) &&
      (device == null || contact.device == device) &&
      (!applyPeriod ||
          switch (period) {
            MapPeriod.all => true,
            MapPeriod.session => contact.log.stationSessionId == sessionId,
            MapPeriod.range =>
              !contact.time.isBefore(start!) && contact.time.isBefore(end!),
          });
}

class MapContact {
  MapContact(this.log, this.time, this.localTime);

  final QsoDraft log;
  final DateTime time;
  final DateTime localTime;
  bool firstCall = false;
  bool firstGrid = false;

  late final String call = log.callsign.value.trim().toUpperCase();
  late final String band = effectiveAdifBand(log);
  late final String mode = (log.adifDetails?.submode ?? log.mode.value)
      .trim()
      .toUpperCase();
  late final String device = log.rig?.value.trim() ?? '';
  late final Set<String> activities = {
    if (log.mapDetails.pota != null) 'POTA',
    if (log.mapDetails.sota != null) 'SOTA',
    ?log.mapDetails.activity,
    if (log.mapDetails.activity == null &&
        log.mapDetails.pota == null &&
        log.mapDetails.sota == null)
      '',
  };
  QsoMapLocation? get contact => log.mapDetails.contact;
  late final QsoMapLocation? origin =
      log.mapDetails.origin ??
      QsoMapLocation.parse(
        log.stationLocation,
        source: QsoLocationSource.station,
      );
  late final double? distanceKm = origin == null || contact == null
      ? null
      : greatCircleKm(origin!.point, contact!.point);
  bool get estimated => contact?.estimated == true || origin?.estimated == true;
}

class MapStation {
  MapStation(List<MapContact> matches)
    : logs = List.unmodifiable(matches),
      location = matches.first.contact;

  final List<MapContact> logs;
  final QsoMapLocation? location;

  String get call => logs.first.call;
  bool get firstCall => logs.any((log) => log.firstCall);
}

class MapLogbook {
  factory MapLogbook(
    Iterable<QsoDraft> logs, {
    DateTime Function(DateTime)? localize,
  }) {
    final contacts =
        [
          for (final log in logs)
            if ((log.status == LogStatus.confirmed ||
                    log.status == LogStatus.exported) &&
                log.id != null &&
                log.callsign.value.trim().isNotEmpty)
              if (log.dateTime.value case final time?)
                MapContact(log, time, localize?.call(time) ?? time.toLocal()),
        ]..sort((a, b) {
          final time = a.time.compareTo(b.time);
          return time == 0 ? a.log.id!.compareTo(b.log.id!) : time;
        });
    final calls = <String>{};
    final grids = <String>{};
    for (final contact in contacts) {
      contact.firstCall = calls.add(contact.call);
      if (contact.contact?.grid case final grid?) {
        contact.firstGrid = grids.add(grid);
      }
    }
    return MapLogbook._(List.unmodifiable(contacts));
  }

  const MapLogbook._(this.contacts);

  final List<MapContact> contacts;
  String? get latestSession => contacts.reversed
      .map((row) => row.log.stationSessionId)
      .nonNulls
      .firstOrNull;

  MapSummary summarize(MapFilter filter) =>
      MapSummary(contacts.where(filter.matches));
}

class MapSummary {
  MapSummary(Iterable<MapContact> selection)
    : logs = List.unmodifiable(selection);

  final List<MapContact> logs;
  late final List<MapContact> firstCalls = logs
      .where((log) => log.firstCall)
      .toList();
  late final Set<String> grids = logs
      .map((log) => log.contact?.grid)
      .nonNulls
      .toSet();
  late final Set<String> newGrids = {
    for (final log in logs)
      if (log.firstGrid) log.contact!.grid,
  };
  late final Set<int> entities = {
    for (final log in logs)
      if (log.log.mapDetails.dxcc case final code? when code > 0) code,
  };
  late final int missingEntities = logs
      .where((log) => log.log.mapDetails.dxcc == null)
      .length;
  late final MapContact? farthest = logs.fold<MapContact?>(null, (
    farthest,
    log,
  ) {
    final distance = log.distanceKm;
    return distance != null &&
            (farthest == null || distance > farthest.distanceKm!)
        ? log
        : farthest;
  });
  late final MapContact? lastOrigin = logs.reversed
      .where((log) => log.origin != null)
      .firstOrNull;
  late final (int hour, int count)? busiest = _busiest();
  late final List<MapStation> stations = _stations();
  late final List<MapStation> located = stations
      .where((station) => station.location != null)
      .toList();
  late final List<MapStation> unknown = stations
      .where((station) => station.location == null)
      .toList();

  (int, int)? _busiest() {
    if (logs.isEmpty) return null;
    final counts = List.filled(8, 0);
    for (final row in logs) {
      counts[row.localTime.hour ~/ 3]++;
    }
    var best = 0;
    for (var i = 1; i < counts.length; i++) {
      if (counts[i] > counts[best]) best = i;
    }
    return (best * 3, counts[best]);
  }

  List<MapStation> _stations() {
    final groups = <(String, double?, double?, bool?), List<MapContact>>{};
    for (final log in logs) {
      final location = log.contact;
      final point = location?.point;
      final key = (
        log.call,
        point?.latitude,
        point == null ? null : wrapLongitude(point.longitude),
        location?.estimated,
      );
      (groups[key] ??= []).add(log);
    }
    return groups.values.map(MapStation.new).toList();
  }
}
