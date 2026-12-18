import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/adif_codec.dart';
import '../domain/app_models.dart';
import '../domain/qrz_upload.dart';
import '../services/qrz_batch_upload.dart';
import '../state/app_state.dart';
import 'app_action_pair.dart';
import 'theme.dart';

class QrzBatchScreen extends ConsumerStatefulWidget {
  const QrzBatchScreen({super.key, required this.ids, this.single = false});

  final List<String> ids;
  final bool single;

  @override
  ConsumerState<QrzBatchScreen> createState() => _QrzBatchScreenState();
}

class _QrzBatchScreenState extends ConsumerState<QrzBatchScreen> {
  late Future<List<QrzUploadCandidate>> _candidates;
  final _selected = <String>{};
  List<QrzUploadCandidate>? _preview;
  List<QrzBatchRow>? _results;
  bool _running = false;
  bool _stop = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _candidates = _load();
  }

  Future<List<QrzUploadCandidate>> _load() async {
    final logs = ref.read(qsoRepositoryProvider);
    final uploads = ref.read(logbookUploadRepositoryProvider);
    final qsos = widget.single
        ? [?await logs.findQso(widget.ids.single)]
        : await logs.listQsos();
    final byId = {for (final qso in qsos) qso.id: qso};
    final sync = await uploads.listUploads(ExternalLogbook.qrz);
    final candidates = [
      for (final id in widget.ids)
        if (byId[id] case final qso?) QrzUploadCandidate(qso, sync[id]),
    ];
    if (mounted && widget.single) {
      final eligible = candidates
          .where((candidate) => candidate.block == null)
          .toList();
      if (eligible.isNotEmpty) setState(() => _preview = eligible);
    }
    return candidates;
  }

  void _reset() {
    setState(() {
      _selected.clear();
      _preview = null;
      _results = null;
      _notice = null;
      _candidates = _load();
    });
  }

  Future<void> _send(List<QrzUploadCandidate> preview) async {
    if (_running || !identical(_preview, preview)) return;
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsRepositoryProvider);
    final batch = QrzBatchUpload(
      ref.read(logbookUploadRepositoryProvider),
      ref.read(qrzLogbookUploadServiceProvider),
    );
    setState(() {
      _running = true;
      _stop = false;
      _notice = null;
    });
    try {
      final key = await settings.loadQrzApiKey();
      if (!mounted) return;
      if (key.trim().isEmpty) {
        setState(() => _notice = l10n.qrzBatchKeyMissing);
        return;
      }
      final results = [
        ...?_results,
        if (_results == null)
          for (final candidate in preview)
            QrzBatchRow(candidate, QrzBatchProgress.queued),
      ];
      final indices = {
        for (final (index, row) in results.indexed) row.candidate.qso.id: index,
      };
      setState(() {
        for (final candidate in preview) {
          results[indices[candidate.qso.id]!] = QrzBatchRow(
            candidate,
            QrzBatchProgress.queued,
          );
        }
        _preview = null;
        _results = results;
      });
      await batch.send(
        preview: preview,
        apiKey: key,
        shouldStop: () => !mounted || _stop,
        onProgress: (index, row) {
          if (!mounted) return;
          setState(() => results[indices[preview[index].qso.id]!] = row);
          final id = row.candidate.qso.id;
          if (row.progress == QrzBatchProgress.finished && id != null) {
            ref.invalidate(qrzUploadProvider(id));
          }
        },
      );
    } on Exception {
      if (mounted) setState(() => _notice = l10n.qrzBatchLoadError);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preview = _preview;
    final results = _results;
    return PopScope(
      canPop: !_running,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.qrzBatchTitle)),
        body: SafeArea(
          child: preview != null
              ? _buildPreview(l10n, preview)
              : results != null
              ? _buildResults(l10n, results)
              : FutureBuilder(
                  key: ObjectKey(_candidates),
                  future: _candidates,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _layout(
                        heading: l10n.qrzBatchLoadError,
                        primaryLabel: l10n.retry,
                        onPrimary: _reset,
                      );
                    }
                    final candidates = snapshot.data;
                    if (candidates == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _buildSelection(l10n, candidates);
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildSelection(
    AppLocalizations l10n,
    List<QrzUploadCandidate> candidates,
  ) {
    final selection = candidates
        .where((candidate) => _selected.contains(candidate.qso.id))
        .toList();
    final selectable = candidates
        .where((candidate) => candidate.block == null)
        .map((candidate) => candidate.qso.id!)
        .toList();
    return _layout(
      heading: candidates.isEmpty
          ? l10n.qrzBatchNoRecords
          : widget.single
          ? l10n.qrzBatchUnavailable
          : l10n.qrzBatchSelect,
      description: widget.single
          ? null
          : l10n.qrzBatchSelected(selection.length),
      secondaryLabel: selectable.isEmpty ? null : l10n.qrzBatchSelectEligible,
      onSecondary: selection.length == selectable.length
          ? null
          : () => setState(() => _selected.addAll(selectable)),
      primaryLabel: candidates.isEmpty || widget.single
          ? null
          : l10n.qrzBatchPreview,
      onPrimary: selection.isEmpty
          ? null
          : () => setState(() => _preview = selection),
      count: candidates.length,
      item: (context, index) {
        final candidate = candidates[index];
        if (widget.single) {
          return _row(candidate, _candidateStatus(l10n, candidate));
        }
        final id = candidate.qso.id!;
        return Card(
          child: CheckboxListTile(
            value: _selected.contains(id),
            selected: _selected.contains(id),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsetsDirectional.only(
              end: AppLayout.gutter,
            ),
            onChanged: candidate.block == null
                ? (checked) => setState(() {
                    if (checked == true) {
                      _selected.add(id);
                    } else {
                      _selected.remove(id);
                    }
                  })
                : null,
            title: _logTitle(candidate.qso),
            subtitle: _logDetails(candidate, _candidateStatus(l10n, candidate)),
          ),
        );
      },
    );
  }

  Widget _buildPreview(
    AppLocalizations l10n,
    List<QrzUploadCandidate> preview,
  ) {
    return _layout(
      heading: l10n.qrzBatchPreview,
      description: l10n.qrzBatchConsent(preview.length),
      primaryLabel: l10n.qrzBatchConfirm,
      onPrimary: _running ? null : () => _send(preview),
      secondaryLabel: MaterialLocalizations.of(context).cancelButtonLabel,
      onSecondary: _running
          ? null
          : () => widget.single && _results == null
                ? Navigator.of(context).pop()
                : setState(() {
                    _notice = null;
                    _preview = null;
                  }),
      count: preview.length,
      item: (context, index) {
        final candidate = preview[index];
        return Card(
          child: ExpansionTile(
            title: _logTitle(candidate.qso),
            subtitle: _logDetails(candidate, l10n.qrzBatchViewAdif),
            childrenPadding: const EdgeInsets.all(AppLayout.gutter),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                toAdifRecord(candidate.qso),
                style: Theme.of(context).textTheme.appSupporting,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildResults(AppLocalizations l10n, List<QrzBatchRow> results) {
    final remaining = results
        .where(
          (row) =>
              row.progress == QrzBatchProgress.queued ||
              row.progress == QrzBatchProgress.sending,
        )
        .length;
    final retry = results
        .where((row) => row.canRetry)
        .map((row) => row.candidate)
        .toList();
    return _layout(
      heading: l10n.qrzBatchResults,
      description: l10n.qrzBatchProgress(
        results.length - remaining,
        results.length,
      ),
      primaryLabel: _running || retry.isEmpty ? null : l10n.qrzBatchRetry,
      onPrimary: () => setState(() => _preview = retry),
      secondaryLabel: _running
          ? (_stop ? l10n.qrzBatchStopping : l10n.qrzBatchStop)
          : (widget.single ? null : l10n.qrzBatchSelectMore),
      onSecondary: _running
          ? (_stop ? null : () => setState(() => _stop = true))
          : _reset,
      count: results.length,
      item: (context, index) {
        final row = results[index];
        final label = switch (row.progress) {
          QrzBatchProgress.queued => l10n.qrzBatchQueued,
          QrzBatchProgress.sending => l10n.qrzBatchSending,
          QrzBatchProgress.stopped => l10n.qrzBatchNotSent,
          QrzBatchProgress.localError => l10n.qrzBatchLocalError,
          QrzBatchProgress.finished => _candidateStatus(l10n, row.candidate),
        };
        return _row(row.candidate, label);
      },
    );
  }

  Widget _layout({
    required String heading,
    String? description,
    int count = 0,
    IndexedWidgetBuilder? item,
    String? primaryLabel,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView.builder(
            key: ValueKey(heading),
            padding: const EdgeInsets.all(AppLayout.gutter),
            itemCount: count + 1,
            itemBuilder: (context, index) => index == 0
                ? Padding(
                    padding: const EdgeInsets.only(bottom: AppLayout.groupGap),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(heading, style: theme.textTheme.appSectionTitle),
                        if (description != null) ...[
                          const SizedBox(height: AppLayout.smallGap),
                          Semantics(liveRegion: true, child: Text(description)),
                        ],
                        if (_notice case final notice?) ...[
                          const SizedBox(height: AppLayout.groupGap),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              notice,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(bottom: AppLayout.smallGap),
                    child: item!(context, index - 1),
                  ),
          ),
        ),
        if (primaryLabel != null || secondaryLabel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.gutter,
              AppLayout.smallGap,
              AppLayout.gutter,
              AppLayout.smallGap,
            ),
            child: switch ((secondaryLabel, primaryLabel)) {
              (final secondary?, final primary?) => LayoutBuilder(
                builder: (context, constraints) => OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: AppLayout.smallGap,
                  children: AppActionPair(
                    secondaryLabel: secondary,
                    onSecondary: onSecondary,
                    primaryLabel: primary,
                    onPrimary: onPrimary,
                    primaryHeight: AppLayout.primaryActionHeight,
                  ).build(context, constraints.maxWidth),
                ),
              ),
              (_, final primary?) => FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.primaryActionHeight),
                ),
                onPressed: onPrimary,
                child: Text(primary, textAlign: TextAlign.center),
              ),
              (final secondary?, _) => OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.controlHeight),
                ),
                onPressed: onSecondary,
                child: Text(secondary, textAlign: TextAlign.center),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
      ],
    );
  }

  Widget _row(QrzUploadCandidate candidate, String label) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppLayout.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _logTitle(candidate.qso),
          const SizedBox(height: AppLayout.smallGap),
          _logDetails(candidate, label),
        ],
      ),
    ),
  );

  Widget _logTitle(QsoDraft qso) => Text(
    qso.callsign.value.trim().isEmpty ? '—' : qso.callsign.value,
    style: Theme.of(context).textTheme.appItemTitle,
  );

  Widget _logDetails(QrzUploadCandidate candidate, String label) {
    final l10n = AppLocalizations.of(context);
    final qso = candidate.qso;
    final metadata = [
      if (qso.dateTime.value case final date?)
        "${DateFormat('yyyy-MM-dd HH:mm').format(date.toUtc())} UTC",
      qso.band.value,
      if (qso.frequency.value.isNotEmpty) '${qso.frequency.value} MHz',
      qso.mode.value,
    ].where((value) => value.isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (metadata.isNotEmpty) ...[
          Text(metadata, style: Theme.of(context).textTheme.appSupporting),
          const SizedBox(height: AppLayout.smallGap),
        ],
        Text(label, style: Theme.of(context).textTheme.appBody),
        if (candidate.sync case final sync?) ...[
          const SizedBox(height: AppLayout.smallGap),
          Text(
            qrzSyncTimeLabel(l10n, sync),
            style: Theme.of(context).textTheme.appSupporting,
          ),
        ],
      ],
    );
  }
}

String _candidateStatus(AppLocalizations l10n, QrzUploadCandidate candidate) {
  if (candidate.block case final block?) {
    return qrzBlockLabel(
      l10n,
      block,
      imported: candidate.qso.adifDetails != null,
    );
  }
  return candidate.sync?.status == LogbookUploadStatus.failed
      ? l10n.qrzBatchFailed
      : l10n.qrzBatchReady;
}

String qrzBlockLabel(
  AppLocalizations l10n,
  QrzUploadBlock block, {
  required bool imported,
}) => switch (block) {
  QrzUploadBlock.needsConfirmation => l10n.confirmBeforeUpload,
  QrzUploadBlock.fmo => l10n.qrzBatchFmo,
  QrzUploadBlock.missingFields => l10n.requiredFieldsMissing,
  QrzUploadBlock.unreviewedFields => l10n.unreviewedFieldsRemain,
  QrzUploadBlock.invalidCallsign => l10n.invalidManualCallsign,
  QrzUploadBlock.invalidFrequency =>
    imported ? l10n.adifInvalidFrequency : l10n.invalidFrequency,
  QrzUploadBlock.alreadyUploaded => l10n.uploadSucceeded,
  QrzUploadBlock.locallyModified => l10n.logbookUploadStale,
  QrzUploadBlock.unknown => l10n.qrzUploadPendingUnknown,
  QrzUploadBlock.changed => l10n.qrzBatchChanged,
  QrzUploadBlock.removed => l10n.qrzBatchRemoved,
};

String qrzSyncTimeLabel(AppLocalizations l10n, LogbookUploadEntry sync) {
  final date = (sync.uploadedAt ?? sync.updatedAt).toLocal();
  final text = DateFormat('yyyy-MM-dd HH:mm').format(date);
  return sync.uploadedAt == null
      ? l10n.qrzBatchLastAttempt(text)
      : l10n.qrzBatchLastSync(text);
}
