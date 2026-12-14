import 'app_models.dart';

enum UsagePeriod {
  thisMonth,
  lastMonth,
  allTime;

  Iterable<TokenUsageRecord> select(
    List<TokenUsageRecord> records,
    DateTime now,
  ) {
    if (this == allTime) return records;
    final local = now.toLocal();
    final monthOffset = this == thisMonth ? 0 : -1;
    final start = DateTime(local.year, local.month + monthOffset);
    final end = DateTime(local.year, local.month + monthOffset + 1);
    return records.where(
      (record) =>
          !record.createdAt.isBefore(start) && record.createdAt.isBefore(end),
    );
  }
}

enum UsageCurrency { usd, cny }

enum UsageRateUnit { minute, second, textTokens }

class UsageRate {
  const UsageRate(
    this.currency,
    this.unit,
    this.input,
    this.source, {
    this.output,
  });

  final UsageCurrency currency;
  final UsageRateUnit unit;
  final double input;
  final double? output;
  final String source;

  static UsageRate? forRecord(TokenUsageRecord record) {
    if (record.priceScope != 'official') return null;
    return switch ((record.provider, record.model, record.taskType)) {
      (
        'openai',
        'whisper-1',
        'afterRecording' || 'backfill' || 'audioImport',
      ) =>
        const UsageRate(
          UsageCurrency.usd,
          UsageRateUnit.minute,
          0.006,
          'https://developers.openai.com/api/docs/models/whisper-1',
        ),
      (
        'openai',
        'gpt-4o-mini' || 'gpt-4o-mini-2024-07-18',
        'structuring' || 'connectionCheck',
      ) =>
        const UsageRate(
          UsageCurrency.usd,
          UsageRateUnit.textTokens,
          0.15,
          'https://developers.openai.com/api/docs/models/gpt-4o-mini',
          output: 0.60,
        ),
      (
        'qwen',
        'qwen3-asr-flash',
        'afterRecording' || 'backfill' || 'audioImport',
      ) =>
        const UsageRate(
          UsageCurrency.cny,
          UsageRateUnit.second,
          0.00022,
          'https://help.aliyun.com/zh/model-studio/model-pricing',
        ),
      ('qwen', 'qwen3-asr-flash-realtime', 'realtime') => const UsageRate(
        UsageCurrency.cny,
        UsageRateUnit.second,
        0.00033,
        'https://help.aliyun.com/zh/model-studio/model-pricing',
      ),
      _ => null,
    };
  }

  double? estimate(TokenUsageRecord record) {
    if (record.outcome != CloudUsageOutcome.completed) return null;
    final audioMs = record.audioMs;
    final prompt = record.promptTokens;
    final completion = record.completionTokens;
    return switch (unit) {
      UsageRateUnit.minute when audioMs != null && audioMs > 0 =>
        audioMs * input / 60000,
      UsageRateUnit.second when audioMs != null && audioMs > 0 =>
        audioMs * input / 1000,
      UsageRateUnit.textTokens
          when prompt != null &&
              prompt > 0 &&
              completion != null &&
              completion >= 0 =>
        (prompt * input + completion * output!) / 1000000,
      _ => null,
    };
  }
}

class UsageTotals {
  UsageTotals(Iterable<TokenUsageRecord> records) {
    for (final record in records) {
      final rate = UsageRate.forRecord(record);
      final amount = rate?.estimate(record);
      if (amount == null) {
        unknownCosts++;
      } else {
        final currency = rate!.currency;
        estimates.update(
          currency,
          (total) => total + amount,
          ifAbsent: () => amount,
        );
      }
      if (record.taskType == CloudUsageKind.structuring.name ||
          record.taskType == CloudUsageKind.connectionCheck.name) {
        continue;
      }
      if (record.audioMs case final int measured) {
        audioMs = (audioMs ?? 0) + measured;
      } else {
        unknownDurations++;
      }
    }
  }

  final estimates = <UsageCurrency, double>{};
  int unknownCosts = 0;
  int unknownDurations = 0;
  int? audioMs;
}

String budgetMonth(DateTime now) {
  final local = now.toLocal();
  return '${local.year}-${local.month}';
}

bool budgetReached(double? limit, double? estimate) =>
    limit != null &&
    estimate != null &&
    (estimate >= limit || (limit - estimate).abs() <= limit * 1e-12);
