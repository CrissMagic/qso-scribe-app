import '../domain/app_models.dart';
import 'adif_codec.dart';

class AdifImportMatch {
  const AdifImportMatch(this.qso, {required this.identical, this.fileRow});

  final QsoDraft qso;
  final bool identical;
  final int? fileRow;
}

class AdifImportRow {
  AdifImportRow(this.record, Iterable<AdifImportMatch> matches)
    : matches = List.unmodifiable(matches);

  final AdifRecord record;
  final List<AdifImportMatch> matches;

  bool get canImport =>
      record.qso != null && !matches.any((match) => match.identical);
}

class AdifImportPreview {
  AdifImportPreview(Iterable<AdifImportRow> rows)
    : rows = List.unmodifiable(rows);

  final List<AdifImportRow> rows;
}

class AdifPreviewChanged implements Exception {
  const AdifPreviewChanged(this.preview);

  final AdifImportPreview preview;
}

AdifImportPreview compareAdifRecords(
  Iterable<AdifRecord> records,
  Iterable<QsoDraft> existing,
) {
  final byFingerprint = <String, List<_Candidate>>{};
  final byMinute = <(String, int), List<_Candidate>>{};

  void index(_Candidate candidate) {
    for (final hash in candidate.fingerprints) {
      (byFingerprint[hash] ??= []).add(candidate);
    }
    final minute = candidate.callAndMinute;
    if (minute != null) (byMinute[minute] ??= []).add(candidate);
  }

  for (final qso in existing) {
    index(_Candidate(qso));
  }
  final rows = <AdifImportRow>[];
  for (final record in records) {
    final qso = record.qso;
    if (qso == null) {
      rows.add(AdifImportRow(record, const []));
      continue;
    }
    final candidate = _Candidate(qso, fileRow: record.number);
    final exact = byFingerprint[candidate.fingerprint] ?? const [];
    final matches = [
      for (final prior in exact) prior.asMatch(identical: true),
      for (final prior
          in byMinute[candidate.callAndMinute] ?? const <_Candidate>[])
        if (!prior.fingerprints.contains(candidate.fingerprint) &&
            prior.overlaps(candidate))
          prior.asMatch(identical: false),
    ];
    rows.add(AdifImportRow(record, matches));
    // One representative suffices for identical rows inside the file.
    if (exact.isEmpty) index(candidate);
  }
  return AdifImportPreview(rows);
}

class _Candidate {
  _Candidate(this.qso, {this.fileRow}) : fingerprint = adifFingerprint(qso);

  final QsoDraft qso;
  final int? fileRow;
  final String fingerprint;
  late final DateTime? time = qso.dateTime.value?.toUtc();

  Set<String> get fingerprints => {
    fingerprint,
    if (qso.adifDetails case final details?) details.sourceFingerprint,
  };

  (String, int)? get callAndMinute => time == null
      ? null
      : (
          qso.callsign.value.trim().toUpperCase(),
          (time!.millisecondsSinceEpoch / Duration.millisecondsPerMinute)
              .floor(),
        );

  bool get minutePrecision => qso.adifDetails?.minutePrecision == true;

  bool overlaps(_Candidate other) {
    final satellite = qso.satellite;
    final otherSatellite = other.qso.satellite;
    if ((satellite == null) != (otherSatellite == null)) return false;
    if (satellite != null && otherSatellite != null) {
      bool differs(String a, String b) =>
          a.isNotEmpty && b.isNotEmpty && a.toUpperCase() != b.toUpperCase();
      if (differs(satellite.name, otherSatellite.name) ||
          differs(
            satellite.downlink.effectiveBand,
            otherSatellite.downlink.effectiveBand,
          ) ||
          differs(satellite.downlink.mode, otherSatellite.downlink.mode)) {
        return false;
      }
    }
    // Candidates share a UTC minute. Exact timestamps within it are distinct.
    if (!minutePrecision &&
        !other.minutePrecision &&
        time!.second != other.time!.second) {
      return false;
    }
    final band = effectiveAdifBand(qso);
    final otherBand = effectiveAdifBand(other.qso);
    if (band.isNotEmpty && otherBand.isNotEmpty && band != otherBand) {
      return false;
    }
    if (band.isEmpty || otherBand.isEmpty) {
      final freq = canonicalAdifFrequency(qso.frequency.value);
      final otherFreq = canonicalAdifFrequency(other.qso.frequency.value);
      if (freq.isNotEmpty && otherFreq.isNotEmpty && freq != otherFreq) {
        return false;
      }
    }
    final (mode, submode) = _adifMode(qso);
    final (otherMode, otherSubmode) = _adifMode(other.qso);
    if (submode != null && otherSubmode != null && submode != otherSubmode) {
      return false;
    }
    return mode == otherMode || mode == otherSubmode || otherMode == submode;
  }

  AdifImportMatch asMatch({required bool identical}) =>
      AdifImportMatch(qso, identical: identical, fileRow: fileRow);
}

(String, String?) _adifMode(QsoDraft qso) {
  final mode = qso.mode.value.trim().toUpperCase();
  final submode = qso.radioSubmode;
  if (submode == null && (mode == 'USB' || mode == 'LSB')) return ('SSB', mode);
  return (mode, submode);
}
