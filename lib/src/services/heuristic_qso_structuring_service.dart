import '../domain/app_models.dart';
import 'qso_transcript_evidence.dart';

class HeuristicQsoStructuringService {
  const HeuristicQsoStructuringService();

  QsoDraft createDraftFromText({
    required String rawText,
    String? audioPath,
    DateTime? dateTime,
    LogStatus status = LogStatus.needsReview,
    Set<String> ignoredCallsigns = const {},
  }) {
    final transcriptText = _withoutOwnStationContext(rawText);
    final evidence = QsoTranscriptEvidence(
      transcriptTextTurns(transcriptText),
      ownIdentities: ignoredCallsigns,
    );
    final frequency = _extractFrequency(transcriptText);
    final band = _extractBand(transcriptText, frequency);
    final mode = _extractMode(transcriptText);
    final extractedDateTime = dateTime ?? _extractDateTime(transcriptText);

    return QsoDraft(
      callsign: evidence.field(QsoFieldKey.callsign),
      dateTime: QsoField(
        value: extractedDateTime,
        confidence: dateTime != null
            ? 1
            : extractedDateTime == null
            ? 0.2
            : 0.8,
        sourceText: dateTime != null || extractedDateTime == null
            ? null
            : _sourceExcerpt(transcriptText, ''),
      ),
      band: QsoField(
        value: band ?? '',
        confidence: band == null ? 0.2 : 0.8,
        sourceText: band == null ? null : _sourceExcerpt(transcriptText, band),
      ),
      frequency: QsoField(
        value: frequency ?? '',
        confidence: frequency == null ? 0.2 : 0.84,
        sourceText: frequency == null
            ? null
            : _sourceExcerpt(transcriptText, frequency),
      ),
      mode: QsoField(
        value: mode ?? '',
        confidence: mode == null ? 0.2 : 0.8,
        sourceText: mode == null ? null : _sourceExcerpt(transcriptText, mode),
      ),
      sentRst: evidence.field(QsoFieldKey.sentRst),
      receivedRst: evidence.field(QsoFieldKey.receivedRst),
      status: status,
      audioPath: audioPath,
      rawTranscript: transcriptText,
    );
  }

  String _withoutOwnStationContext(String text) {
    return text
        .split(RegExp(r'\r?\n'))
        .where((line) => !line.trimLeft().startsWith('[我方资料]'))
        .join('\n')
        .trim();
  }

  String _sourceExcerpt(String text, String value) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    final needle = value.trim().toLowerCase();
    final index = needle.isEmpty ? -1 : trimmed.toLowerCase().indexOf(needle);
    if (index < 0) {
      return trimmed.length <= 160 ? trimmed : '${trimmed.substring(0, 160)}…';
    }
    final start = (index - 32).clamp(0, trimmed.length);
    final end = (index + needle.length + 32).clamp(0, trimmed.length);
    return trimmed.substring(start, end);
  }

  String? _extractFrequency(String text) {
    final explicit = RegExp(
      r'\b(\d{1,5}(?:\.\d{1,6})?)\s*MHz\b',
      caseSensitive: false,
    ).allMatches(text);
    final decimals = RegExp(r'\b(\d{1,5}\.\d{2,6})\b').allMatches(text);
    for (final match in [...explicit, ...decimals]) {
      final value = match.group(1)!;
      final frequency = double.parse(value);
      if (frequency >= 0.1 && frequency <= 30000) return value;
    }
    return null;
  }

  String? _extractBand(String text, String? frequency) {
    final direct = RegExp(
      r'\b(160m|80m|40m|30m|20m|17m|15m|12m|10m|6m|2m|70cm)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (direct != null) {
      return direct.group(0)!.toLowerCase();
    }

    final mhz = double.tryParse(frequency ?? '');
    if (mhz == null) {
      return null;
    }
    if (mhz >= 14 && mhz < 15) return '20m';
    if (mhz >= 7 && mhz < 8) return '40m';
    if (mhz >= 21 && mhz < 22) return '15m';
    if (mhz >= 28 && mhz < 30) return '10m';
    if (mhz >= 50 && mhz < 54) return '6m';
    if (mhz >= 144 && mhz < 148) return '2m';
    if (mhz >= 430 && mhz < 450) return '70cm';
    return null;
  }

  String? _extractMode(String text) {
    final match = RegExp(
      r'\b(SSB|USB|LSB|CW|FM|AM|FT8|FT4|RTTY)\b',
      caseSensitive: false,
    ).firstMatch(text);
    final value = match?.group(0);
    if (value == null) {
      return null;
    }
    return switch (value.toUpperCase()) {
      'USB' || 'LSB' => 'SSB',
      _ => value.toUpperCase(),
    };
  }

  DateTime? _extractDateTime(String text) {
    final isoDate = RegExp(
      r'\b(20\d{2})[-/](0?[1-9]|1[0-2])[-/](0?[1-9]|[12]\d|3[01])(?:[ T](\d{1,2}):(\d{2}))?\b',
    ).firstMatch(text);
    if (isoDate == null) {
      return null;
    }
    final year = int.parse(isoDate.group(1)!);
    final month = int.parse(isoDate.group(2)!);
    final day = int.parse(isoDate.group(3)!);
    final hour = int.tryParse(isoDate.group(4) ?? '') ?? 0;
    final minute = int.tryParse(isoDate.group(5) ?? '') ?? 0;
    return DateTime(year, month, day, hour, minute);
  }
}
