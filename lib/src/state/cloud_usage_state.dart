import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/cloud_usage.dart';
import 'app_state.dart';

final cloudBudgetsProvider = FutureProvider<Map<UsageCurrency, double>>(
  (ref) => ref.watch(settingsRepositoryProvider).loadMonthlyCloudBudgets(),
);

final cloudBudgetRemindersProvider = FutureProvider<List<UsageCurrency>>((
  ref,
) async {
  final limits = ref.watch(cloudBudgetsProvider).asData?.value;
  if (limits == null || limits.isEmpty) return const [];
  final recordsFuture = ref.watch(tokenUsageListProvider.future);
  final settings = ref.watch(settingsRepositoryProvider);
  final records = await recordsFuture;
  final shown = await settings.loadCloudBudgetReminders();
  if (!ref.mounted) return const [];
  final now = ref.read(recordingClockProvider)();
  final estimates = UsageTotals(
    UsagePeriod.thisMonth.select(records, now),
  ).estimates;
  return [
    for (final currency in limits.keys)
      if (shown[currency] != budgetMonth(now) &&
          budgetReached(limits[currency], estimates[currency]))
        currency,
  ];
});
