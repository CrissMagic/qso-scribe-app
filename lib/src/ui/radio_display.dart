part of 'screens.dart';

typedef _Style = ({bool simulated, bool match});
final _styleProvider = AsyncNotifierProvider<_RadioStyle, _Style>(
  _RadioStyle.new,
);

class _RadioStyle extends AsyncNotifier<_Style> {
  @override
  Future<_Style> build() =>
      ref.watch(settingsRepositoryProvider).loadRadioStyle();

  Future<void> save(_Style style) async {
    await ref.read(settingsRepositoryProvider).saveRadioStyle(style);
    state = AsyncData(style);
  }
}

class _StylePicker extends ConsumerWidget {
  const _StylePicker();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final style = ref.watch(_styleProvider).value;
    Future<void> change({bool? simulated, bool? match}) async {
      if (style == null) return;
      try {
        await ref.read(_styleProvider.notifier).save((
          simulated: simulated ?? style.simulated,
          match: match ?? style.match,
        ));
      } catch (_) {
        if (context.mounted) showTopNotice(context, l.recordingStorageError);
      }
    }

    return _SettingsGroup(
      title: l.radioStyle,
      children: [
        RadioGroup<bool>(
          groupValue: style?.simulated,
          onChanged: (value) => change(simulated: value),
          child: Column(
            children: [
              RadioListTile(
                value: false,
                enabled: style != null,
                title: Text(l.radioBoard),
              ),
              RadioListTile(
                value: true,
                enabled: style != null,
                title: Text(l.radioSim),
                subtitle: Text(l.radioHint),
              ),
            ],
          ),
        ),
        if (style?.simulated == true)
          CheckboxListTile(
            value: style!.match,
            title: Text(l.radioMatch),
            onChanged: (value) => change(match: value),
          ),
      ],
    );
  }
}

class _RadioScreen extends StatelessWidget {
  const _RadioScreen({
    required this.status,
    required this.hidden,
    required this.match,
    required this.frequency,
  });
  final Vrn76Status? status;
  final Set<String> hidden;
  final bool match;
  final String frequency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final t = status?.tuning;
    final n76 = match && t?.template == RadioTemplate.n76;
    final battery = status?.battery;
    final signal = status?.signal;
    final side = !hidden.contains('side');
    final tuningVisible = !hidden.containsAll({
      'frequency',
      'name',
      'number',
      'side',
    });
    Widget line(String text, {bool big = false, Color? color}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        style:
            (big
                    ? theme.textTheme.appMetricValue
                    : theme.textTheme.appSupporting)
                .appTabular
                .copyWith(color: color, height: 1.22),
      ),
    );
    Widget channel(
      Vrn76Channel? ch,
      String? slot, {
      required bool selected,
      required bool rx,
    }) {
      final parts = [
        if (side && slot != null) slot,
        if (selected && (side || rx || t?.receiving != null)) l.vrn76Selected,
        if (rx) 'RX',
        if (!hidden.contains('number') && ch != null)
          ch.number == null ? l.vrn76Vfo : '#${ch.number}',
        if (!hidden.contains('name') && ch?.name != null) ch!.name!,
      ];
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: AppLayout.controlRadius,
          color: selected && n76
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (parts.isNotEmpty) line(parts.join('  ')),
            if (!hidden.contains('frequency'))
              line(ch == null ? '—' : '${ch.mhz} MHz', big: true)
            else if (ch == null || parts.isEmpty)
              line('—'),
          ],
        ),
      );
    }

    final dual = t?.dualWatch == true;
    final selected = t?.selectedSide;
    final rx = t?.receivingSide;
    final knownDual = dual && selected != null;
    final hasManual =
        frequency.trim().isNotEmpty && !hidden.contains('frequency');
    final controlMessage = status == null
        ? null
        : _vrn76ControlMessage(l, status!);
    return Column(
      spacing: 5,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(
          n76 ? 'N76 · ${l.radioSim}' : l.radioGeneric,
          color: theme.colorScheme.primary,
        ),
        if (status != null &&
            (!hidden.contains('signal') || !hidden.contains('battery')))
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              spacing: 6,
              children: [
                if (!hidden.contains('signal')) ...[
                  Semantics(
                    label: l.vrn76Signal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 2,
                      children: [
                        for (int i = 0; i < 5; i++)
                          Container(
                            width: 4,
                            height: 4 + i * 3.0,
                            color: signal != null && signal > i * 3
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                          ),
                      ],
                    ),
                  ),
                  line(signal == null ? '—' : '$signal/15'),
                ],
                if (!hidden.contains('battery')) ...[
                  Icon(
                    Icons.battery_std,
                    size: 16,
                    semanticLabel: l.vrn76Battery,
                  ),
                  line(
                    battery?.percent != null
                        ? '${battery!.percent}%'
                        : battery?.level != null
                        ? '${l.vrn76Level} ${battery!.level}'
                        : '—',
                  ),
                ],
              ],
            ),
          ),
        if (controlMessage != null &&
            (tuningVisible || !hidden.containsAll({'battery', 'signal'})))
          Text(controlMessage, style: theme.textTheme.appSupporting),
        if (t == null ||
            (t.selected == null && t.receiving == null && t.other == null)) ...[
          if (hasManual) ...[
            line(l.radioRecord),
            line('$frequency MHz', big: true),
          ],
        ] else if (tuningVisible) ...[
          if (side && dual)
            line(
              rx == null ? '${l.vrn76Dual} · ${l.vrn76RxUnknown}' : l.vrn76Dual,
            ),
          if (n76 && knownDual && side)
            for (final slot in ['A', 'B'])
              channel(
                slot == selected
                    ? t.selected
                    : slot == rx
                    ? t.receiving
                    : t.other,
                slot,
                selected: slot == selected,
                rx: slot == rx,
              )
          else ...[
            if (t.receiving != null && rx != selected)
              channel(t.receiving, rx, selected: false, rx: true),
            channel(
              t.selected,
              selected,
              selected: true,
              rx: t.receiving != null && rx == selected,
            ),
          ],
        ],
        if (status != null && !hidden.contains('updated'))
          line(
            '${l.vrn76Updated} ${t == null ? '—' : DateFormat.Hms().format(t.time.toLocal())}',
          ),
      ],
    );
  }
}
