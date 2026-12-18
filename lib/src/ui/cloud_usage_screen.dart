part of 'screens.dart';

class TokenUsageScreen extends ConsumerStatefulWidget {
  const TokenUsageScreen({super.key});

  @override
  ConsumerState<TokenUsageScreen> createState() => _TokenUsageScreenState();
}

class _TokenUsageScreenState extends ConsumerState<TokenUsageScreen> {
  UsagePeriod _period = UsagePeriod.thisMonth;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final usage = ref.watch(tokenUsageListProvider);
    final budgets = ref.watch(cloudBudgetsProvider).asData?.value;
    final policy = ref.watch(cloudBackfillPolicyProvider).asData?.value;
    final network = ref.watch(cloudNetworkStatusProvider).asData?.value;
    final now = ref.read(recordingClockProvider)();
    final records = usage.value;
    final groups = <String, List<TokenUsageRecord>>{};
    if (records != null) {
      for (final record in _period.select(records, now)) {
        (groups[record.provider] ??= []).add(record);
      }
    }
    final estimates = records == null
        ? null
        : UsageTotals(UsagePeriod.thisMonth.select(records, now)).estimates;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.tokenUsage),
        actions: [
          IconButton(
            tooltip: strings.clearRecords,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: records?.isNotEmpty == true && !_saving
                ? _clearAll
                : null,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(strings.usageWifiOnly),
                  subtitle: Text(strings.usageWifiDesc),
                  value: policy?.wifiOnly ?? false,
                  onChanged: policy == null || _saving
                      ? null
                      : (value) => _save(() async {
                          await ref
                              .read(settingsRepositoryProvider)
                              .saveCloudBackfillWifiOnly(value);
                          if (mounted) {
                            ref.invalidate(cloudBackfillPolicyProvider);
                          }
                        }),
                ),
                SwitchListTile(
                  title: Text(strings.usagePause),
                  subtitle: Text(strings.usagePauseDesc),
                  value: policy?.paused ?? false,
                  onChanged: policy == null || _saving
                      ? null
                      : (value) => _save(() async {
                          await ref
                              .read(settingsRepositoryProvider)
                              .saveCloudBackfillPaused(value);
                          if (mounted) {
                            ref.invalidate(cloudBackfillPolicyProvider);
                          }
                        }),
                ),
                ListTile(
                  leading: const Icon(Icons.wifi),
                  title: Text(switch (network) {
                    CloudNetworkStatus.wifi => strings.usageNetworkWifi,
                    CloudNetworkStatus.connected => strings.usageNetworkOther,
                    CloudNetworkStatus.offline => strings.usageNetworkOffline,
                    _ => strings.usageNetworkUnknown,
                  }),
                ),
                if (ref.watch(cloudBackfillPolicyProvider).hasError)
                  ListTile(title: Text(strings.usageReadFailed)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.usageBudget,
                    style: Theme.of(context).textTheme.appSectionTitle,
                  ),
                  const SizedBox(height: 8),
                  if (budgets == null)
                    Text(
                      ref.watch(cloudBudgetsProvider).hasError
                          ? strings.usageReadFailed
                          : strings.usageValueUnknown,
                    )
                  else if (budgets.isEmpty)
                    Text(strings.usageBudgetNone)
                  else
                    for (final entry in budgets.entries) ...[
                      Text(
                        strings.usageBudgetProgress(switch (estimates?[entry
                            .key]) {
                          final double estimate => _money(entry.key, estimate),
                          null => strings.usageValueUnknown,
                        }, _money(entry.key, entry.value)),
                      ),
                      if (budgetReached(entry.value, estimates?[entry.key]))
                        Text(
                          strings.usageBudgetReached(
                            entry.key.name.toUpperCase(),
                          ),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  TextButton(
                    onPressed: budgets == null || _saving
                        ? null
                        : () => _editBudgets(budgets),
                    child: Text(strings.usageBudgetEdit),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<UsagePeriod>(
            initialValue: _period,
            isExpanded: true,
            decoration: InputDecoration(labelText: strings.usagePeriod),
            items: [
              for (final period in UsagePeriod.values)
                DropdownMenuItem(
                  value: period,
                  child: Text(switch (period) {
                    UsagePeriod.thisMonth => strings.usageMonth,
                    UsagePeriod.lastMonth => strings.usageLastMonth,
                    UsagePeriod.allTime => strings.usageAllTime,
                  }),
                ),
            ],
            onChanged: (period) {
              if (period != null) setState(() => _period = period);
            },
          ),
          const SizedBox(height: 8),
          Text(strings.usageEstimateNotice),
          const SizedBox(height: 8),
          Text(strings.usageCallSummary),
          const SizedBox(height: 12),
          if (records == null && usage.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (usage.hasError)
            Text(strings.usageReadFailed)
          else if (groups.isEmpty)
            Text(strings.usageNoData)
          else
            for (final entry in groups.entries) ...[
              _ProviderUsage(provider: entry.key, records: entry.value),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Future<void> _save(Future<void> Function() operation) async {
    setState(() => _saving = true);
    try {
      await operation();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.usageSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editBudgets(Map<UsageCurrency, double> current) async {
    final values = await showDialog<Map<UsageCurrency, double?>>(
      context: context,
      builder: (_) => _BudgetDialog(current: current),
    );
    if (values == null || !mounted) return;
    await _save(() async {
      await ref
          .read(settingsRepositoryProvider)
          .saveMonthlyCloudBudgets(values);
      if (mounted) ref.invalidate(cloudBudgetsProvider);
    });
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _AppDialog(
        title: Text(context.l10n.clearRecords),
        content: Text(context.l10n.clearRecordsConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            style: _dangerDialogAction(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.clearRecords),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _save(() async {
      await ref.read(tokenUsageRepositoryProvider).clearAll();
      if (mounted) ref.invalidate(tokenUsageListProvider);
    });
  }
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.current});

  final Map<UsageCurrency, double> current;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _form = GlobalKey<FormState>();
  final _amounts = <UsageCurrency, double?>{};

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return _AppDialog(
      title: Text(strings.usageBudget),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.usageBudgetHint),
            for (final currency in UsageCurrency.values) ...[
              const SizedBox(height: 12),
              TextFormField(
                decoration: InputDecoration(
                  labelText: currency.name.toUpperCase(),
                ),
                initialValue: widget.current[currency]?.toString(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) {
                  final entered = value?.trim() ?? '';
                  if (entered.isEmpty) return null;
                  final amount = _parse(entered);
                  return amount == null || !amount.isFinite || amount <= 0
                      ? strings.usageBudgetInvalid
                      : null;
                },
                onSaved: (value) => _amounts[currency] = _parse(value ?? ''),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              _form.currentState!.save();
              Navigator.pop(context, _amounts);
            }
          },
          child: Text(strings.save),
        ),
      ],
    );
  }

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));
}

class _ProviderUsage extends StatelessWidget {
  const _ProviderUsage({required this.provider, required this.records});

  final String provider;
  final List<TokenUsageRecord> records;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final groups = <(String, String, String?), List<TokenUsageRecord>>{};
    for (final record in records) {
      (groups[(record.taskType, record.model, record.priceScope)] ??= []).add(
        record,
      );
    }
    final providerId = AiProvider.fromKey(provider);
    return Card(
      child: ExpansionTile(
        title: Text(
          providerId == AiProvider.unknown
              ? provider
              : descriptorFor(providerId).displayName,
          style: Theme.of(context).textTheme.appSectionTitle,
        ),
        subtitle: _UsageSummary(records: records),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final group in groups.entries) ...[
            const Divider(),
            Text(switch (group.key.$1) {
              'afterRecording' => strings.usageAfterRecording,
              'realtime' => strings.usageRealtime,
              'backfill' => strings.usageBackfill,
              'structuring' => strings.usageStructure,
              'audioImport' => strings.usageAudioImport,
              'connectionCheck' => strings.usageConnectionCheck,
              _ => strings.usageLegacy,
            }, style: Theme.of(context).textTheme.appItemTitle),
            Text(group.key.$2, style: Theme.of(context).textTheme.appMetadata),
            _UsageSummary(records: group.value),
            _RateDetails(record: group.value.first),
          ],
        ],
      ),
    );
  }
}

class _UsageSummary extends StatelessWidget {
  const _UsageSummary({required this.records});

  final List<TokenUsageRecord> records;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final totals = UsageTotals(records);
    final unconfirmed = records
        .where(
          (record) =>
              record.outcome == CloudUsageOutcome.failed ||
              record.outcome == CloudUsageOutcome.submitted,
        )
        .length;
    final duration = totals.audioMs == null
        ? strings.usageValueUnknown
        : strings.usageSeconds(
            NumberFormat('0.###').format(totals.audioMs! / 1000),
          );
    final estimate = totals.estimates.isEmpty
        ? strings.usageValueUnknown
        : totals.estimates.entries
              .map((item) => _money(item.key, item.value))
              .join(' · ');
    final tokens = records
        .map((record) => record.totalTokens)
        .nonNulls
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${strings.usageCalls} · ${records.length}'),
        if (unconfirmed > 0) Text(strings.usageUnconfirmed('$unconfirmed')),
        if (totals.audioMs != null || totals.unknownDurations > 0)
          Text(
            '${strings.usageDuration} · ${totals.audioMs != null && totals.unknownDurations > 0 ? strings.usagePartialDuration(duration, '${totals.unknownDurations}') : duration}',
          ),
        if (tokens.length == records.length)
          Text(
            '${strings.totalTokens} · ${tokens.fold<int>(0, (sum, count) => sum + count)}',
          ),
        Text('${strings.usageEstimate} · $estimate'),
        if (totals.unknownCosts > 0)
          Text(strings.usagePartialCost('${totals.unknownCosts}')),
      ],
    );
  }
}

class _RateDetails extends StatelessWidget {
  const _RateDetails({required this.record});

  final TokenUsageRecord record;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final rate = UsageRate.forRecord(record);
    if (rate == null) return Text(strings.usageRateUnknown);
    final input = _money(rate.currency, rate.input);
    final terms = switch (rate.unit) {
      UsageRateUnit.minute => strings.usageRateMinute(input),
      UsageRateUnit.second => strings.usageRateSecond(input),
      UsageRateUnit.textTokens => strings.usageRateTokens(
        input,
        _money(rate.currency, rate.output!),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(terms),
        TextButton(
          onPressed: () async {
            await launchUrl(
              Uri.parse(rate.source),
              mode: LaunchMode.externalApplication,
            );
          },
          child: Text(strings.usageRateSource),
        ),
      ],
    );
  }
}

String _money(UsageCurrency currency, double amount) =>
    '${currency.name.toUpperCase()} ${NumberFormat('0.00######').format(amount)}';
