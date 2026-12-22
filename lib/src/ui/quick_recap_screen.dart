part of 'screens.dart';

Future<LogStatus?> _openQuickRecap(
  BuildContext context, {
  QsoDraft? existingDraft,
  bool recordInSession = false,
}) {
  return Navigator.of(context).push<LogStatus>(
    MaterialPageRoute(
      builder: (_) => _QuickRecapScreen(
        existingDraft: existingDraft,
        recordInSession: recordInSession,
      ),
    ),
  );
}

class _QuickRecapScreen extends ConsumerStatefulWidget {
  const _QuickRecapScreen({this.existingDraft, required this.recordInSession});

  final QsoDraft? existingDraft;
  final bool recordInSession;

  @override
  ConsumerState<_QuickRecapScreen> createState() => _QuickRecapScreenState();
}

class _QuickRecapScreenState extends ConsumerState<_QuickRecapScreen> {
  bool get _radioTranscript =>
      widget.existingDraft?.vrn76Audio == true ||
      widget.existingDraft?.transcriptSegments.any(
            (turn) => turn.isRadioLane,
          ) ==
          true;

  late final _text = TextEditingController(
    text: _radioTranscript ? null : widget.existingDraft?.rawTranscript,
  );
  late final DateTime _defaultTime;
  bool _noContact = false;
  bool _reviewOpen = false;

  @override
  void initState() {
    super.initState();
    _defaultTime = DateTime.now();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _review() async {
    if (_reviewOpen) return;
    final draft = parseQuickRecap(
      _text.text,
      defaultTime: _defaultTime,
      ownCallsign: ref.read(callsignProvider),
      existingDraft: widget.existingDraft,
    );
    if (draft == null) {
      setState(() => _noContact = true);
      return;
    }
    FocusScope.of(context).unfocus();
    _reviewOpen = true;
    final saved = await Navigator.of(context).push<LogStatus>(
      MaterialPageRoute(
        builder: (_) => QsoReviewScreen(
          draft: draft,
          recordInSession: widget.recordInSession,
          isQuickRecap: true,
        ),
      ),
    );
    _reviewOpen = false;
    if (mounted && saved != null) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fromTranscript = widget.existingDraft != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quickRecap)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            Text(
              _radioTranscript
                  ? l10n.quickRecapRadioTranscriptHelp
                  : fromTranscript
                  ? l10n.quickRecapTranscriptHelp
                  : l10n.quickRecapHelp,
            ),
            const SizedBox(height: AppLayout.groupGap),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 8,
              maxLength: 4000,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                labelText: l10n.quickRecapInput,
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() => _noContact = false),
            ),
            if (!fromTranscript) Text(l10n.quickRecapExample),
            if (_radioTranscript) ...[
              Text(l10n.rawTranscript),
              Text(widget.existingDraft!.rawTranscript ?? ''),
            ],
            if (_noContact)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppLayout.smallGap),
                  child: Text(
                    l10n.quickRecapNoContact,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AppLayout.groupGap),
            FilledButton(
              onPressed: _text.text.trim().isEmpty ? null : _review,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(
                  AppLayout.primaryActionHeight,
                ),
              ),
              child: Text(l10n.quickRecapReview),
            ),
            if (!fromTranscript) ...[
              const SizedBox(height: AppLayout.groupGap),
              Text(
                l10n.quickRecapVoiceHelp,
                style: Theme.of(context).textTheme.appSupporting,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
