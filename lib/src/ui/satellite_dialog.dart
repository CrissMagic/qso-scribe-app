part of 'screens.dart';

List<String> _satelliteLabels(AppLocalizations l10n, SatelliteContact contact) {
  String describe(SatelliteLink link) => [
    if (link.frequency.isNotEmpty) '${link.frequency} MHz',
    if (link.effectiveBand.isNotEmpty) link.effectiveBand,
    if (link.mode.isNotEmpty) link.mode,
    if (link.submode.isNotEmpty && link.submode != link.mode) link.submode,
  ].join(' · ');

  return [
    contact.name.isEmpty ? l10n.satelliteQso : contact.name,
    l10n.satelliteDirectionValue(
      l10n.satelliteUplink,
      describe(contact.uplink).isEmpty
          ? l10n.satelliteUnknown
          : describe(contact.uplink),
    ),
    l10n.satelliteDirectionValue(
      l10n.satelliteDownlink,
      describe(contact.downlink).isEmpty
          ? l10n.satelliteUnknown
          : describe(contact.downlink),
    ),
  ];
}

class _SatelliteDialog extends StatefulWidget {
  const _SatelliteDialog({
    this.initial,
    this.station = false,
    this.allowOrdinary = false,
  });

  final SatelliteContact? initial;
  final bool station;
  final bool allowOrdinary;

  @override
  State<_SatelliteDialog> createState() => _SatelliteDialogState();
}

class _SatelliteDialogState extends State<_SatelliteDialog> {
  final _form = GlobalKey<FormState>();
  late final _initial = widget.initial ?? const SatelliteContact();
  late String _name = _initial.name;
  late SatelliteLink _uplink = _initial.uplink;
  late SatelliteLink _downlink = _initial.downlink;

  Widget _link(
    AppLocalizations l10n,
    String label,
    SatelliteLink initial,
    ValueChanged<SatelliteLink> onSave,
  ) {
    final displayedMode = initial.submode.isEmpty
        ? initial.mode
        : initial.submode;
    var frequency = initial.frequency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppLayout.smallGap,
      children: [
        Text(label, style: Theme.of(context).textTheme.appCompactTitle),
        TextFormField(
          initialValue: initial.frequency,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.frequency,
            suffixText: 'MHz',
            helperText: initial.frequency.isEmpty && initial.band.isNotEmpty
                ? initial.band
                : null,
            errorMaxLines: 3,
          ),
          validator: (value) => SatelliteLink.acceptsFrequency(value!.trim())
              ? null
              : l10n.adifInvalidFrequency,
          onSaved: (value) => frequency = value!.trim(),
        ),
        TextFormField(
          initialValue: displayedMode,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: InputDecoration(labelText: l10n.mode, errorMaxLines: 3),
          validator: (value) {
            final mode = value!.trim().toUpperCase();
            return mode.isEmpty || SatelliteLink.modePattern.hasMatch(mode)
                ? null
                : l10n.adifInvalidMode;
          },
          onSaved: (value) {
            final mode = value!.trim().toUpperCase();
            onSave(
              SatelliteLink(
                frequency: canonicalAdifFrequency(frequency),
                band: frequency == initial.frequency ? initial.band : '',
                mode: mode == displayedMode ? initial.mode : mode,
                submode: mode == displayedMode ? initial.submode : '',
              ),
            );
          },
        ),
      ],
    );
  }

  void _finish() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    final result = SatelliteContact(
      name: _name,
      uplink: _uplink,
      downlink: _downlink,
      bandCode:
          _uplink.effectiveBand == _initial.uplink.effectiveBand &&
              _downlink.effectiveBand == _initial.downlink.effectiveBand
          ? _initial.bandCode
          : '',
      edited: !widget.station,
    );
    Navigator.pop(context, (satellite: result));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _AppDialog(
      title: Text(l10n.satelliteQso),
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppLayout.groupGap,
          children: [
            Text(l10n.satelliteOptional),
            TextFormField(
              initialValue: _initial.name,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.satelliteName,
                errorMaxLines: 3,
              ),
              validator: (value) =>
                  value == _initial.name ||
                      SatelliteContact.namePattern.hasMatch(value!.trim())
                  ? null
                  : l10n.satelliteInvalidName,
              onSaved: (value) => _name = value!.trim(),
            ),
            _link(
              l10n,
              l10n.satelliteUplink,
              _initial.uplink,
              (value) => _uplink = value,
            ),
            _link(
              l10n,
              l10n.satelliteDownlink,
              _initial.downlink,
              (value) => _downlink = value,
            ),
            if (widget.allowOrdinary && widget.initial != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, (satellite: null)),
                  child: Text(l10n.fieldOrdinary),
                ),
              ),
          ],
        ),
      ),
      actionPair: AppActionPair(
        secondaryLabel: MaterialLocalizations.of(context).cancelButtonLabel,
        onSecondary: () => Navigator.pop(context),
        primaryLabel: l10n.save,
        onPrimary: _finish,
      ),
    );
  }
}
