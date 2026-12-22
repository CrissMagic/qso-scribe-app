enum ContestPower { high, low, qrp }

const wpxBands = {
  '160m': 1800,
  '80m': 3500,
  '40m': 7000,
  '20m': 14000,
  '15m': 21000,
  '10m': 28000,
};

const wpxYears = [2026, 2027];

class WpxContest {
  const WpxContest({
    required this.year,
    required this.callsign,
    required this.location,
    required this.power,
    required this.assisted,
    required this.categoryBand,
  });

  final int year;
  final String callsign;
  final String location;
  final ContestPower power;
  final bool assisted;
  final String categoryBand;

  DateTime get startsAt => DateTime.utc(year, 3, year == 2026 ? 28 : 27);
  DateTime get endsAt => startsAt.add(const Duration(days: 2));

  static final _call = RegExp(
    r'^(?=.*[A-Z])(?=.*[0-9])[A-Z0-9]+(?:/[A-Z0-9]+)*$',
  );
  static bool validCall(String value) =>
      value.length <= 13 && _call.hasMatch(value);

  // Codes accepted by the WPX sponsor (cqwpx.com/locations.htm).
  static final _locations =
      '''
DX CT EMA WMA MA VT NH RI ME ENY WNY NLI NNJ NNY SNJ NY NJ DE EPA MDC
WPA PA MD AL GA KY NC NFL SC SFL WCF TN VA FL AR LA MS NM NTX OK STX
WTX TX EB LAX ORG SB SCV SDG SF SJV SV CA AZ EWA ID MT NV OR UT WWA
WY WA MI OH WV IL IN WI CO IA KS MN MO NE ND SD NL MAR NS NB PE QC
ON ONE ONN ONS GTA GH MB SK AB BC NT NU YT TER AK PAC PR VI
'''
          .trim()
          .split(RegExp(r'\s+'))
          .toSet();

  static bool validLocation(String value) => _locations.contains(value);

  bool get isValid =>
      wpxYears.contains(year) &&
      validCall(callsign) &&
      validLocation(location) &&
      (categoryBand == 'all' || wpxBands.containsKey(categoryBand));

  Map<String, Object?> toJson() => {
    'year': year,
    'callsign': callsign,
    'location': location,
    'power': power.name,
    'assisted': assisted,
    'band': categoryBand,
  };

  static WpxContest? fromJson(Object? raw) {
    if (raw == null) return null;
    final json = raw as Map;
    final contest = WpxContest(
      year: json['year'] as int,
      callsign: json['callsign'] as String,
      location: json['location'] as String,
      power: ContestPower.values.byName(json['power'] as String),
      assisted: json['assisted'] as bool,
      categoryBand: json['band'] as String,
    );
    if (!contest.isValid) throw const FormatException('contest_categories');
    return contest;
  }
}

const maxContestSerial = 999999;

bool isContestSerial(int? value) =>
    value != null && value > 0 && value <= maxContestSerial;

int? parseContestSerial(String value) {
  if (!RegExp(r'^[0-9]{1,6}$').hasMatch(value.trim())) return null;
  final number = int.parse(value.trim());
  return isContestSerial(number) ? number : null;
}

String contestSerialText(int number) => number.toString().padLeft(3, '0');

bool validContestReport(String value) =>
    RegExp(r'^[1-5][1-9]$').hasMatch(value);

class ContestExchange {
  const ContestExchange({this.sent, this.received, this.edited = false});

  final int? sent;
  final int? received;
  final bool edited;

  Map<String, Object?> toJson() => {
    'sent': ?sent,
    'received': ?received,
    if (edited) 'edited': true,
  };

  static ContestExchange? fromJson(Object? raw) {
    if (raw == null) return null;
    final json = raw as Map;
    final sent = json['sent'] as int?;
    final received = json['received'] as int?;
    if ((sent != null && !isContestSerial(sent)) ||
        (received != null && !isContestSerial(received))) {
      throw const FormatException('contest_serial_invalid');
    }
    return ContestExchange(
      sent: sent,
      received: received,
      edited: json['edited'] == true,
    );
  }
}
