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
