part of 'screens.dart';

Future<void> _editCurrentFieldActivity(
  BuildContext context,
  StationCapture capture,
  QsoDraft draft,
) async {
  final details = await showDialog<QsoMapDetails>(
    context: context,
    builder: (_) => _QsoActivityDialog(details: draft.mapDetails),
  );
  if (!context.mounted || details == null) return;
  try {
    if (!await capture.updateActivity(draft.id!, details) && context.mounted) {
      showTopNotice(context, context.l10n.fieldContactChanged);
    }
  } catch (_) {
    if (context.mounted) showTopNotice(context, context.l10n.qsoSaveFailed);
  }
}

String? _optionalFieldActivityText(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

String _fieldReferenceLabel(
  AppLocalizations l10n,
  FieldProgram program,
  bool own,
) => own
    ? l10n.fieldOwnReference(program.label)
    : l10n.fieldContactReference(program.label);

class _ActivationSettingsDialog extends StatefulWidget {
  const _ActivationSettingsDialog({
    required this.initial,
    required this.callsign,
  });

  final StationActivation? initial;
  final String callsign;

  @override
  State<_ActivationSettingsDialog> createState() =>
      _ActivationSettingsDialogState();
}

class _ActivationSettingsDialogState extends State<_ActivationSettingsDialog> {
  final _form = GlobalKey<FormState>();
  late FieldProgram? _program = widget.initial?.program;
  late String _reference = widget.initial?.reference ?? '';
  late String _number = widget.initial?.number ?? '';
  late String _callsign = widget.initial?.callsign ?? widget.callsign;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = _program;
    return _AppDialog(
      title: Text(l10n.fieldTemplate),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppLayout.groupGap,
          children: [
            DropdownButtonFormField<String>(
              initialValue: program?.name ?? '',
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.fieldTemplate),
              items: [
                DropdownMenuItem(value: '', child: Text(l10n.fieldOrdinary)),
                for (final option in FieldProgram.values)
                  DropdownMenuItem(
                    value: option.name,
                    child: Text(option.label),
                  ),
              ],
              onChanged: (value) => setState(() {
                final program = FieldProgram.values.asNameMap()[value];
                if (_program == program) return;
                _program = program;
                _reference = '';
                _number = '';
              }),
            ),
            if (program != null) ...[
              _FieldReferenceInput(
                key: ValueKey(program),
                program: program,
                initial: _reference,
                own: true,
                help: l10n.fieldHunterHelp,
                onChanged: (value) => _reference = value,
              ),
              TextFormField(
                key: ValueKey(('number', program)),
                initialValue: _number,
                decoration: InputDecoration(
                  labelText: l10n.fieldActivationNumber,
                  helperText: l10n.fieldActivationNumberHelp,
                  helperMaxLines: 3,
                ),
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                onChanged: (value) => _number = value,
              ),
              TextFormField(
                initialValue: _callsign,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.stationCallsign),
                onChanged: (value) => _callsign = value,
                validator: (value) {
                  final call = value?.trim() ?? '';
                  return call.isEmpty || isValidManualCallsign(call)
                      ? null
                      : l10n.invalidManualCallsign;
                },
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
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (
              activation: program == null
                  ? null
                  : StationActivation(
                      program,
                      reference: _optionalFieldActivityText(
                        program.normalizeReference(_reference),
                      ),
                      number: _optionalFieldActivityText(_number),
                      callsign: _optionalFieldActivityText(
                        _callsign.toUpperCase(),
                      ),
                    ),
            ));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _FieldReferenceInput extends StatelessWidget {
  const _FieldReferenceInput({
    super.key,
    required this.program,
    required this.initial,
    required this.own,
    required this.onChanged,
    this.help,
    this.error,
  });

  final FieldProgram program;
  final String initial;
  final bool own;
  final ValueChanged<String> onChanged;
  final String? help;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextFormField(
      initialValue: initial,
      textCapitalization: TextCapitalization.characters,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: _fieldReferenceLabel(l10n, program, own),
        hintText: program.example,
        helperText: help,
        helperMaxLines: 3,
        errorText: error,
        errorMaxLines: 3,
      ),
      onChanged: onChanged,
      validator: (value) =>
          value == initial || program.acceptsReference(value ?? '')
          ? null
          : l10n.fieldInvalidReference(program.label, program.example),
    );
  }
}

class _QsoActivityDialog extends StatefulWidget {
  const _QsoActivityDialog({required this.details});

  final QsoMapDetails details;

  @override
  State<_QsoActivityDialog> createState() => _QsoActivityDialogState();
}

class _QsoActivityDialogState extends State<_QsoActivityDialog> {
  final _form = GlobalKey<FormState>();
  late final _references = <(FieldProgram, bool), String>{
    (FieldProgram.pota, true): widget.details.pota ?? '',
    (FieldProgram.pota, false): widget.details.contactPota ?? '',
    (FieldProgram.sota, true): widget.details.sota ?? '',
    (FieldProgram.sota, false): widget.details.contactSota ?? '',
  };
  late String _number = widget.details.activationNumber ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preferred = widget.details.fieldProgram;
    String? ref(FieldProgram program, bool own) => _optionalFieldActivityText(
      program.normalizeReference(_references[(program, own)]!),
    );
    return _AppDialog(
      title: Text(l10n.fieldQsoActivity),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppLayout.groupGap,
          children: [
            for (final program in [
              ?preferred,
              ...FieldProgram.values.where((program) => program != preferred),
            ])
              for (final own in [true, false])
                _FieldReferenceInput(
                  program: program,
                  initial: _references[(program, own)]!,
                  own: own,
                  onChanged: (value) => _references[(program, own)] = value,
                ),
            TextFormField(
              initialValue: _number,
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: InputDecoration(
                labelText: l10n.fieldActivationNumber,
              ),
              onChanged: (value) => _number = value,
            ),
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
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              widget.details.withFieldActivity(
                pota: ref(FieldProgram.pota, true),
                sota: ref(FieldProgram.sota, true),
                contactPota: ref(FieldProgram.pota, false),
                contactSota: ref(FieldProgram.sota, false),
                activationNumber: _optionalFieldActivityText(_number),
              ),
            );
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

String _fieldActivitySummary(AppLocalizations l10n, QsoMapDetails details) => [
  if (details.pota case final value?)
    '${l10n.fieldOwnReference('POTA')} $value',
  if (details.contactPota case final value?)
    '${l10n.fieldContactReference('POTA')} $value',
  if (details.sota case final value?)
    '${l10n.fieldOwnReference('SOTA')} $value',
  if (details.contactSota case final value?)
    '${l10n.fieldContactReference('SOTA')} $value',
  if (details.activationNumber case final value?)
    '${l10n.fieldActivationNumber} $value',
].join(' · ');
