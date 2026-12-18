import 'dart:convert';

import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_geography.dart';

// The approved prototype's 22 synthetic contacts, using device-local wall time.
// The original fixture treats US East and West as separate entities. Use the
// same real ADIF entity code (291) for both when looking at all 22 logs.
const _fixture = r'''[
["C01", "JA1DEMO", "2026-12-12T09:18", "20m", "SSB", "IC-705", "POTA", "14.250", "59 / 59", 35.6895, 139.6917, "日本 · 东京", 339],
["C02", "JA1DEMO", "2026-12-12T09:42", "15m", "SSB", "IC-705", "POTA", "21.280", "58 / 57", 35.6895, 139.6917, "日本 · 东京", 339],
["C03", "HL2DEMO", "2026-12-12T10:05", "20m", "SSB", "IC-705", "POTA", "14.240", "59 / 58", 37.5665, 126.978, "韩国 · 首尔", 137],
["C04", "BV2DEMO", "2026-12-12T10:26", "20m", "FT8", "IC-705", "POTA", "14.074", "-08 / -11", 25.033, 121.5654, "中国台湾 · 台北", 386],
["C05", "DU3DEMO", "2026-12-12T10:48", "15m", "SSB", "IC-705", "POTA", "21.310", "57 / 56", 14.5995, 120.9842, "菲律宾 · 马尼拉", 375],
["C06", "VK5DEMO", "2026-12-12T11:15", "20m", "FT8", "IC-705", "POTA", "14.074", "-10 / -12", -33.8688, 151.2093, "澳大利亚 · 悉尼", 150],
["C07", "9V1DEMO", "2026-12-12T13:02", "20m", "FT8", "KX3", "日常架台", "14.074", "-06 / -09", 1.3521, 103.8198, "新加坡", 381],
["C08", "G4DEMO", "2026-12-12T16:24", "20m", "SSB", "KX3", "SOTA", "14.180", "55 / 54", 51.5072, -0.1276, "英国 · 伦敦", 223],
["C09", "DL8DEMO", "2026-12-12T17:10", "20m", "FT8", "KX3", "SOTA", "14.074", "-13 / -15", 52.52, 13.405, "德国 · 柏林", 230],
["C10", "K1DEMO", "2026-12-12T19:32", "20m", "FT8", "KX3", "SOTA", "14.074", "-12 / -14", 40.7128, -74.006, "美国 · 纽约", 291],
["C11", "PU5DEMO", "2026-12-12T20:18", "20m", "FT8", "KX3", "SOTA", "14.074", "-09 / -16", -23.5505, -46.6333, "巴西 · 圣保罗", 108],
["C12", "R3DEMO", "2026-12-12T21:06", "20m", "SSB", "KX3", "SOTA", "14.220", "56 / 55", 55.5, 37.0, "俄罗斯 · KO85 网格", 54],
["C13", "VR2DEMO", "2026-12-12T21:26", "40m", "SSB", "IC-705", "POTA", "7.090", "59 / 57", null, null, "位置未知", 321],
["H01", "BV2DEMO", "2026-11-03T10:10", "20m", "FT8", "IC-705", "POTA", "14.074", "-07 / -08", 25.033, 121.5654, "中国台湾 · 台北", 386],
["H02", "VK5DEMO", "2026-11-03T11:20", "20m", "FT8", "IC-705", "POTA", "14.074", "-11 / -10", -33.8688, 151.2093, "澳大利亚 · 悉尼", 150],
["H03", "9V1DEMO", "2026-11-06T13:00", "20m", "FT8", "KX3", "日常架台", "14.074", "-05 / -08", 1.3521, 103.8198, "新加坡", 381],
["H04", "DL8DEMO", "2026-11-12T16:40", "20m", "CW", "KX3", "SOTA", "14.030", "579 / 569", 52.52, 13.405, "德国 · 柏林", 230],
["H05", "K1DEMO", "2026-11-12T19:10", "20m", "CW", "KX3", "SOTA", "14.030", "559 / 549", 40.7128, -74.006, "美国 · 纽约", 291],
["H06", "R3DEMO", "2026-11-15T20:30", "20m", "SSB", "KX3", "SOTA", "14.220", "55 / 55", 55.5, 37.0, "俄罗斯 · KO85 网格", 54],
["H07", "F5DEMO", "2026-11-18T17:25", "20m", "SSB", "KX3", "SOTA", "14.200", "57 / 56", 48.8566, 2.3522, "法国 · 巴黎", 227],
["H08", "W7DEMO", "2026-11-18T20:05", "20m", "FT8", "KX3", "SOTA", "14.074", "-14 / -12", 47.6062, -122.3321, "美国 · 西雅图", 291],
["H09", "VR2DEMO", "2026-11-20T21:00", "40m", "SSB", "IC-705", "POTA", "7.090", "58 / 57", null, null, "位置未知", 321]
]''';

List<QsoDraft> mapFixture() {
  const station = QsoMapLocation(
    coordinates: GeoPoint(22.5431, 114.0579),
    source: QsoLocationSource.log,
  );
  return [
    for (final row in jsonDecode(_fixture) as List)
      _contact(row as List, station),
  ];
}

QsoDraft _contact(List row, QsoMapLocation station) {
  final id = row[0] as String;
  final rst = (row[8] as String).split(' / ');
  final point = GeoPoint.validated(
    (row[9] as num?)?.toDouble(),
    (row[10] as num?)?.toDouble(),
  );
  final activity = row[6] as String;
  return QsoDraft(
    id: id,
    callsign: QsoField(value: row[1] as String),
    dateTime: QsoField(value: DateTime.parse(row[2] as String)),
    band: QsoField(value: row[3] as String),
    mode: QsoField(value: row[4] as String),
    rig: QsoField(value: row[5] as String),
    frequency: QsoField(value: row[7] as String),
    sentRst: QsoField(value: rst.first),
    receivedRst: QsoField(value: rst.last),
    qth: QsoField(value: row[11] as String),
    stationSessionId: id.startsWith('C') ? 'fixture-session' : null,
    status: LogStatus.confirmed,
    mapDetails: QsoMapDetails(
      contact: row[1] == 'R3DEMO'
          ? const QsoMapLocation(
              locator: 'KO85',
              source: QsoLocationSource.adif,
            )
          : point == null
          ? null
          : QsoMapLocation(coordinates: point, source: QsoLocationSource.log),
      origin: station,
      dxcc: row[12] as int,
      activity: activity,
    ),
  );
}
