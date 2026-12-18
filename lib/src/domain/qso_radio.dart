import 'app_models.dart';

String? suggestBandForFrequency(double mhz) {
  const table = <(double, double, String)>[
    (1.8, 2.0, '160m'),
    (3.5, 4.0, '80m'),
    (5.06, 5.45, '60m'),
    (7.0, 7.3, '40m'),
    (10.1, 10.2, '30m'),
    (14.0, 14.35, '20m'),
    (18.06, 18.17, '17m'),
    (21.0, 21.45, '15m'),
    (24.89, 24.99, '12m'),
    (28.0, 29.7, '10m'),
    (50.0, 54.0, '6m'),
    (70.0, 71.0, '4m'),
    (144.0, 148.0, '2m'),
    (430.0, 440.0, '70cm'),
  ];
  for (final (start, end, band) in table) {
    if (mhz >= start && mhz <= end) return band;
  }
  return null;
}

// ADIF 3.1.7 band enumeration, in MHz.
const _adifBands = <(double, double, String)>[
  (0.1357, 0.1378, '2190m'),
  (0.472, 0.479, '630m'),
  (0.501, 0.504, '560m'),
  (1.8, 2.0, '160m'),
  (3.5, 4.0, '80m'),
  (5.06, 5.45, '60m'),
  (7, 7.3, '40m'),
  (10.1, 10.15, '30m'),
  (14, 14.35, '20m'),
  (18.068, 18.168, '17m'),
  (21, 21.45, '15m'),
  (24.89, 24.99, '12m'),
  (28, 29.7, '10m'),
  (40, 45, '8m'),
  (50, 54, '6m'),
  (54.000001, 69.9, '5m'),
  (70, 71, '4m'),
  (144, 148, '2m'),
  (222, 225, '1.25m'),
  (420, 450, '70cm'),
  (902, 928, '33cm'),
  (1240, 1300, '23cm'),
  (2300, 2450, '13cm'),
  (3300, 3500, '9cm'),
  (5650, 5925, '6cm'),
  (10000, 10500, '3cm'),
  (24000, 24250, '1.25cm'),
  (47000, 47200, '6mm'),
  (75500, 81000, '4mm'),
  (119980, 123000, '2.5mm'),
  (134000, 149000, '2mm'),
  (241000, 250000, '1mm'),
  (300000, 7500000, 'submm'),
];

String? adifBandForFrequency(double mhz) {
  for (final (low, high, band) in _adifBands) {
    if (mhz >= low && mhz <= high) return band;
  }
  return null;
}

bool isEnumeratedAdifBand(String band) =>
    _adifBands.any((range) => range.$3 == band);

String effectiveAdifBand(QsoDraft qso) {
  final band = qso.band.value.trim().toLowerCase();
  if (band.isNotEmpty) return band;
  final mhz = double.tryParse(qso.frequency.value);
  return mhz == null ? '' : adifBandForFrequency(mhz) ?? '';
}
