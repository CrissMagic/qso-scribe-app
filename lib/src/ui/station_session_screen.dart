part of 'screens.dart';

Future<void> _keepRecordingScreenAwake(bool enabled) async {
  if (!Platform.isAndroid) return;
  try {
    await const MethodChannel(
      'qso_scribe/display',
    ).invokeMethod<void>('keepAwake', enabled);
  } on PlatformException {
    // Recording continues if the display flag cannot be changed.
  } on MissingPluginException {
    // The host has no Android activity.
  }
}

class _MicrophoneMeter extends ConsumerWidget {
  const _MicrophoneMeter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(microphoneLevelProvider).asData?.value ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.microphoneInput),
        const SizedBox(height: AppLayout.smallGap),
        ExcludeSemantics(
          child: LinearProgressIndicator(value: level, minHeight: 8),
        ),
      ],
    );
  }
}

class _StationSessionScreen extends StatelessWidget {
  const _StationSessionScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.stationMode)),
    body: const _StationSessionBody(),
  );
}

class _StationSessionBody extends ConsumerStatefulWidget {
  const _StationSessionBody();

  @override
  ConsumerState<_StationSessionBody> createState() =>
      _StationSessionBodyState();
}

class _StationSessionBodyState extends ConsumerState<_StationSessionBody> {
  StationParameters _parameters = const StationParameters();
  bool _cloud = false;
  bool? _realtime;
  bool _busy = false;

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) {
        final message =
            error is StateError &&
                error.message.toString().startsWith('contest_')
            ? _contestError(context, error)
            : context.l10n.recordingStorageError;
        showTopNotice(context, message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(stationSessionsProvider);
    final active = sessions.value
        ?.where((item) => item.endedAt == null)
        .firstOrNull;
    final recorder = ref.watch(recordingSessionProvider);
    final current = ref.watch(stationCaptureProvider);
    final recording = recorder.isRecording && current != null;
    final localAsr =
        ref.watch(transcriptionModeProvider) == TranscriptionMode.localAfterQso;
    final disabled = _busy || recorder.isProcessing;
    final parameters = active?.parameters ?? _parameters;
    final contest = parameters.contest;
    final staged = parameters.hasTemplate;
    final l10n = context.l10n;
    final capture = ref.read(stationCaptureProvider.notifier);
    final live = ref.watch(stationLiveProvider)?.capture;
    final radio = ref.watch(vrn76StatusProvider).value?.selected == true;
    final realtimeRequested =
        contest == null &&
        !localAsr &&
        (_realtime ?? capture.usesRealtime(active?.id));
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppLayout.gutter),
              children: [
                if (sessions.hasError)
                  OutlinedButton(
                    onPressed: () => ref.invalidate(stationSessionsProvider),
                    child: Text(l10n.retry),
                  )
                else if (!sessions.hasValue)
                  const LinearProgressIndicator(),
                OutlinedButton.icon(
                  onPressed:
                      disabled ||
                          !sessions.hasValue ||
                          (active == null && staged)
                      ? null
                      : () async {
                          await _openCockpit(
                            context,
                            QsoCockpit(
                              stationMode: true,
                              stationParameters: parameters,
                              allowCloud:
                                  contest == null &&
                                  !localAsr &&
                                  (active?.allowCloud ?? _cloud),
                              realtime: localAsr ? false : _realtime,
                            ),
                          );
                          if (mounted && active != null && staged) {
                            final sessions = await ref.read(
                              stationSessionsProvider.future,
                            );
                            if (mounted &&
                                sessions.every(
                                  (session) => session.endedAt != null,
                                )) {
                              setState(
                                () => _parameters = parameters.withScenario(),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.fullscreen),
                  label: Text(l10n.cockpitTitle),
                ),
                _StatusPanel(
                  session: recorder,
                  finalizing: false,
                  localFallback:
                      radio &&
                      live?.recognitionStatus ==
                          LiveRecognitionStatus.unavailable,
                ),
                _Vrn76Action(realtimeRequested: realtimeRequested),
                const _Vrn76Readings(),
                if (radio &&
                    (realtimeRequested || live?.warningMessage != null))
                  _Vrn76RealtimeNotice(warning: live?.warningMessage),
                if (recording && !radio) ...[
                  const SizedBox(height: AppLayout.groupGap),
                  const _MicrophoneMeter(),
                ],
                if (recorder.errorMessage case final error?)
                  Text(_errorLabel(context, error)),
                if (live != null &&
                    (realtimeRequested || live.transcriptSegments.isNotEmpty))
                  _TranscriptCard(
                    segments: live.transcriptSegments,
                    otherCallsign: live.currentDraft.callsign.value,
                    status: live.recognitionStatus,
                    warning: radio ? null : live.warningMessage,
                    recording: recording,
                    microphoneDenied: _microphoneDenied(recorder),
                  ),
                const SizedBox(height: AppLayout.groupGap),
                Text(
                  recording ? l10n.stationCurrent : l10n.stationParameters,
                  style: Theme.of(context).textTheme.appSectionTitle,
                ),
                _StationParametersSummary(
                  parameters: current?.parameters ?? parameters,
                ),
                if (radio &&
                    (current?.parameters ?? parameters).satellite != null)
                  Text(l10n.satelliteManualRadio),
                if (contest != null)
                  Text(
                    '${contest.year} CQ WPX SSB · ${contest.callsign} · ${l10n.contestSingle}',
                  ),
                if (recording &&
                    contest != null &&
                    live?.currentDraft.contestExchange != null)
                  _LiveContestButton(
                    station: active!,
                    draft: live!.currentDraft,
                    capture: capture,
                    enabled: !disabled,
                  ),
                if (parameters.activation case final activation?)
                  Text(
                    [
                      activation.program.label,
                      _fieldActivitySummary(
                        l10n,
                        QsoMapDetails.forActivation(activation),
                      ),
                    ].where((value) => value.isNotEmpty).join(' · '),
                  ),
                if (recording && parameters.activation != null)
                  if (ref.watch(stationLiveProvider)?.capture.currentDraft
                      case final draft?)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        onPressed: disabled
                            ? null
                            : () => _run(
                                () => _editCurrentFieldActivity(
                                  context,
                                  capture,
                                  draft,
                                ),
                              ),
                        icon: const Icon(Icons.landscape_outlined),
                        label: Text(l10n.fieldEditActivity),
                      ),
                    ),
                if (recording &&
                    jsonEncode(current.parameters) !=
                        jsonEncode(parameters)) ...[
                  Text(l10n.stationNextParameters),
                  _StationParametersSummary(parameters: parameters),
                ],
                Wrap(
                  spacing: AppLayout.smallGap,
                  children: [
                    OutlinedButton(
                      onPressed: disabled
                          ? null
                          : () => _changeParameters(active, pick: false),
                      child: Text(l10n.editField),
                    ),
                    if (parameters.satellite == null)
                      OutlinedButton(
                        onPressed: disabled
                            ? null
                            : () => _changeParameters(active, pick: true),
                        child: Text(l10n.stationPick),
                      ),
                    if (active == null)
                      OutlinedButton(
                        onPressed: disabled || !sessions.hasValue
                            ? null
                            : _selectActivity,
                        child: Text(l10n.fieldTemplate),
                      ),
                    if (contest == null &&
                        parameters.activation == null &&
                        (active == null || parameters.satellite != null))
                      OutlinedButton.icon(
                        onPressed: disabled || !sessions.hasValue
                            ? null
                            : () => _selectSatellite(active),
                        icon: const Icon(Icons.satellite_alt_outlined),
                        label: Text(l10n.satelliteQso),
                      ),
                    if (active == null)
                      OutlinedButton(
                        onPressed: disabled || !sessions.hasValue
                            ? null
                            : _selectContest,
                        child: Text(l10n.contestSetup),
                      ),
                    if (active == null && contest != null)
                      TextButton(
                        onPressed: disabled
                            ? null
                            : () => setState(
                                () => _parameters = _parameters.withScenario(),
                              ),
                        child: Text(l10n.contestClear),
                      ),
                  ],
                ),
                if (localAsr && contest == null) Text(l10n.localAsrRecordHelp),
                if (active == null && !localAsr && contest == null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.stationCloud),
                    subtitle: Text(l10n.stationCloudDetail),
                    value: _cloud,
                    onChanged: disabled
                        ? null
                        : (value) => setState(() => _cloud = value),
                  )
                else if (active != null) ...[
                  Text(
                    !localAsr && active.allowCloud
                        ? l10n.stationCloud
                        : l10n.stationLocal,
                  ),
                  _StationProgress(session: active),
                  if (!recording)
                    OutlinedButton.icon(
                      onPressed: disabled ? null : () => _end(active),
                      icon: const Icon(Icons.stop),
                      label: Text(l10n.stationEnd),
                    ),
                ],
                if (contest == null &&
                    !localAsr &&
                    !recording &&
                    (active?.allowCloud ?? _cloud))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.cockpitStationLive),
                    subtitle: Text(l10n.cockpitStationLiveDetail),
                    value: _realtime ?? capture.usesRealtime(active?.id),
                    onChanged: disabled
                        ? null
                        : (value) => setState(() => _realtime = value),
                  ),
                if (!recording) ...[
                  for (final previous
                      in sessions.value ?? const <StationSession>[])
                    if (previous.endedAt != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          previous.parameters.displayName.isEmpty
                              ? l10n.stationReview
                              : previous.parameters.displayName,
                        ),
                        subtitle: Text(
                          _formatDateTime(previous.startedAt.toLocal()),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _review(previous),
                      ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(AppLayout.smallGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!recording && active != null && staged)
                  OutlinedButton.icon(
                    onPressed: disabled
                        ? null
                        : () => _run(() => _enterManual(active)),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l10n.manualQso),
                  ),
                if (recording && active != null)
                  if (contest != null)
                    OutlinedButton.icon(
                      onPressed: disabled
                          ? null
                          : () => _run(() => capture.finishSegment(active)),
                      icon: const Icon(Icons.pause),
                      label: Text(l10n.contestPause),
                    ),
                if (recording && active != null)
                  OutlinedButton.icon(
                    onPressed: disabled ? null : () => _end(active),
                    icon: const Icon(Icons.stop),
                    label: Text(l10n.stationEnd),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(
                      AppLayout.recordingActionHeight,
                    ),
                  ),
                  onPressed: disabled || !sessions.hasValue
                      ? null
                      : () => _run(() async {
                          if (active == null && staged) {
                            await ref
                                .read(stationRepositoryProvider)
                                .start(
                                  parameters,
                                  allowCloud:
                                      contest == null && !localAsr && _cloud,
                                );
                            ref.invalidate(stationSessionsProvider);
                          } else if (active != null && recording) {
                            unawaited(HapticFeedback.selectionClick());
                            await capture.next(active);
                          } else {
                            final target =
                                active ??
                                await ref
                                    .read(stationRepositoryProvider)
                                    .start(
                                      parameters,
                                      allowCloud: !localAsr && _cloud,
                                    );
                            ref.invalidate(stationSessionsProvider);
                            await capture.start(target, realtime: _realtime);
                          }
                        }),
                  icon: Icon(
                    recording
                        ? Icons.skip_next
                        : active == null && staged
                        ? Icons.flag_outlined
                        : Icons.mic,
                  ),
                  label: Text(
                    recording
                        ? l10n.stationNext
                        : active == null
                        ? contest != null
                              ? l10n.contestStart
                              : parameters.satellite != null
                              ? l10n.satelliteStartSession
                              : staged
                              ? l10n.fieldStartSession
                              : l10n.stationStart
                        : l10n.stationResume,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _end(StationSession station) => _run(() async {
    if (!await _confirmStationEnd(context) || !mounted) return;
    await ref.read(stationCaptureProvider.notifier).end(station);
    if (!mounted) return;
    setState(() => _parameters = station.parameters.withScenario());
    await _review(station);
  });

  Future<void> _review(StationSession station) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) => station.parameters.contest != null
              ? _ContestReviewScreen(station)
              : Scaffold(
                  appBar: AppBar(title: Text(context.l10n.stationReview)),
                  body: ListView(
                    padding: const EdgeInsets.all(AppLayout.gutter),
                    children: [
                      _StationProgress(session: station, review: true),
                    ],
                  ),
                ),
        ),
      );

  Future<void> _selectActivity() async {
    final result = await showDialog<({StationActivation? activation})>(
      context: context,
      builder: (_) => _ActivationSettingsDialog(
        initial: _parameters.activation,
        callsign: ref.read(callsignProvider),
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _parameters = _parameters.withActivation(result.activation));
  }

  Future<void> _selectSatellite(StationSession? session) async {
    final current = session?.parameters ?? _parameters;
    final result = await showDialog<({SatelliteContact? satellite})>(
      context: context,
      builder: (_) => _SatelliteDialog(
        initial: current.satellite,
        station: true,
        allowOrdinary: session == null,
      ),
    );
    if (!mounted || result == null) return;
    final updated = current.withScenario(satellite: result.satellite);
    if (session == null) {
      setState(() => _parameters = updated);
    } else {
      await _run(() async {
        await ref
            .read(stationRepositoryProvider)
            .updateParameters(session.id, updated);
        ref.invalidate(stationSessionsProvider);
      });
    }
  }

  Future<void> _selectContest() async {
    final contest = await Navigator.of(context).push<WpxContest>(
      MaterialPageRoute(
        builder: (_) => _ContestSetupScreen(
          initial: _parameters.contest,
          callsign: ref.read(callsignProvider),
        ),
      ),
    );
    if (!mounted || contest == null) return;
    setState(() => _parameters = _parameters.withScenario(contest: contest));
  }

  Future<void> _enterManual(StationSession station) async {
    var draft = station.newContact(
      ref.read(recordingClockProvider)(),
      manual: true,
    );
    if (draft.contestExchange != null) {
      final serial = await ref
          .read(qsoRepositoryProvider)
          .nextContestSerial(station.id);
      if (!mounted) return;
      draft = draft.copyWith(contestExchange: ContestExchange(sent: serial));
    }
    final band = effectiveAdifBand(draft);
    await Navigator.of(context).push<LogStatus>(
      MaterialPageRoute(
        builder: (_) => QsoReviewScreen(
          draft: band.isEmpty
              ? draft
              : draft.copyWith(band: QsoField(value: band, reviewed: true)),
        ),
      ),
    );
  }

  Future<void> _changeParameters(
    StationSession? session, {
    required bool pick,
  }) async {
    final current = session?.parameters ?? _parameters;
    final value = pick
        ? await Navigator.of(context).push<StationParameters>(
            MaterialPageRoute(
              builder: (_) => const _StationProfilesScreen(pick: true),
            ),
          )
        : await Navigator.of(context).push<StationParameters>(
            MaterialPageRoute(
              builder: (_) => _StationProfileForm(initial: current),
            ),
          );
    if (!mounted || value == null) return;
    final updated = pick
        ? current.apply(value)
        : value.withScenario(
            activation: current.activation,
            contest: current.contest,
            satellite: current.satellite,
          );
    if (session == null) {
      setState(() => _parameters = updated);
    } else {
      await _run(() async {
        await ref
            .read(stationRepositoryProvider)
            .updateParameters(session.id, updated);
        ref.invalidate(stationSessionsProvider);
      });
    }
  }
}

class _StationParametersSummary extends StatelessWidget {
  const _StationParametersSummary({required this.parameters});

  final StationParameters parameters;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final frequency = parameters.frequency;
    final mode = parameters.contactMode;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppLayout.smallGap),
      child: Wrap(
        spacing: AppLayout.groupGap,
        runSpacing: AppLayout.smallGap,
        children: [
          if (parameters.name.isNotEmpty) Text(parameters.name),
          if (parameters.satellite case final satellite?)
            for (final line in _satelliteLabels(l10n, satellite)) Text(line)
          else ...[
            Text(
              '${l10n.frequency} ${frequency.isEmpty ? '—' : '$frequency MHz'}',
            ),
            Text('${l10n.mode} ${mode.isEmpty ? '—' : mode}'),
          ],
          Text(
            '${l10n.power} ${parameters.power.isEmpty ? '—' : parameters.power}',
          ),
          Text(
            '${l10n.stationLocation} ${parameters.location.isEmpty ? '—' : parameters.location}',
          ),
        ],
      ),
    );
  }
}

class _StationProgress extends ConsumerWidget {
  const _StationProgress({required this.session, this.review = false});

  final StationSession session;
  final bool review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final recording = ref.watch(stationCaptureProvider) != null;
    final processing = ref.watch(stationQueueProvider);
    final provider = stationRecordsProvider(session.id);
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => OutlinedButton(
            onPressed: () => ref.invalidate(provider),
            child: Text(l10n.retry),
          ),
          data: (drafts) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppLayout.groupGap),
              Text('${l10n.stationCompleted} ${drafts.length}'),
              if (drafts.isEmpty) Text(l10n.stationNothing),
              if (review && session.parameters.hasTemplate && drafts.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ExportScreen(station: session),
                    ),
                  ),
                  icon: const Icon(Icons.file_download_outlined),
                  label: Text(l10n.fieldExportSession),
                ),
              for (final (index, draft) in drafts.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${index + 1}. ${draft.callsign.value.isEmpty ? l10n.stationUnknown : draft.callsign.value}',
                  ),
                  subtitle: Text(
                    [
                      if (draft.recordedAt case final time?)
                        _formatDateTime(time.toLocal()),
                      if (draft.satellite case final satellite?)
                        ..._satelliteLabels(l10n, satellite)
                      else ...[
                        if (draft.frequency.value.isNotEmpty)
                          '${draft.frequency.value} MHz',
                        if (draft.mode.value.isNotEmpty) draft.mode.value,
                      ],
                      if (draft.stationLocation?.isNotEmpty == true)
                        draft.stationLocation!,
                      if (_fieldActivitySummary(l10n, draft.mapDetails)
                          case final activity when activity.isNotEmpty)
                        activity,
                      if (draft.recordingInterrupted) l10n.interruptedRecording,
                      if (draft.audioPath == null &&
                          !draft.manualEntry &&
                          !draft.originalAudioDeleted)
                        l10n.stationNoAudio,
                      if (draft.id == processing)
                        l10n.stationProcessing
                      else
                        switch (draft.recordingStatus) {
                          RecordingStatus.queued => l10n.stationQueued,
                          RecordingStatus.processingCloud => l10n.processing,
                          RecordingStatus.finishingRealtime =>
                            l10n.stationProcessing,
                          RecordingStatus.failed =>
                            draft.errorMessage?.startsWith('local_asr_') == true
                                ? _errorLabel(context, draft.errorMessage!)
                                : l10n.recordingProcessingFailed,
                          RecordingStatus.pending => l10n.stationLocal,
                          _ => _statusLabel(context, draft.status),
                        },
                    ].join(' · '),
                  ),
                  onTap:
                      recording ||
                          draft.id == processing ||
                          draft.recordingStatus == RecordingStatus.queued ||
                          draft.recordingStatus ==
                              RecordingStatus.processingCloud ||
                          draft.recordingStatus ==
                              RecordingStatus.finishingRealtime
                      ? null
                      : () async {
                          final current = await ref
                              .read(qsoRepositoryProvider)
                              .findQso(draft.id!);
                          if (!context.mounted || current == null) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute<LogStatus>(
                              builder: (_) => QsoReviewScreen(draft: current),
                            ),
                          );
                        },
                  trailing:
                      !recording &&
                          draft.id != processing &&
                          draft.recordingStatus != RecordingStatus.queued &&
                          draft.recordingStatus !=
                              RecordingStatus.processingCloud &&
                          draft.recordingStatus !=
                              RecordingStatus.finishingRealtime &&
                          draft.recordingRange == null &&
                          ![
                            LogStatus.confirmed,
                            LogStatus.exported,
                          ].contains(draft.status)
                      ? PopupMenuButton<bool>(
                          tooltip: l10n.stationCorrect,
                          itemBuilder: (_) => [
                            if (index > 0 &&
                                drafts[index - 1].canJoinFollowing(draft))
                              PopupMenuItem(
                                value: true,
                                child: Text(l10n.stationJoin),
                              ),
                            PopupMenuItem(
                              value: false,
                              child: Text(l10n.stationDiscard),
                            ),
                          ],
                          onSelected: (join) => _correct(
                            context,
                            ref,
                            draft,
                            join ? drafts[index - 1] : null,
                          ),
                        )
                      : null,
                ),
            ],
          ),
        );
  }

  static Future<void> _correct(
    BuildContext context,
    WidgetRef ref,
    QsoDraft draft,
    QsoDraft? first,
  ) async {
    final l10n = context.l10n;
    final title = first == null ? l10n.stationDiscard : l10n.stationJoin;
    final message = first == null
        ? draft.contestExchange == null
              ? l10n.stationDiscardConfirm
              : l10n.contestDiscardConfirm
        : l10n.stationJoinConfirm;
    final consent = await showDialog<bool>(
      context: context,
      builder: (dialog) => _AppDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(title),
          ),
        ],
      ),
    );
    if (!context.mounted || consent != true) return;
    final repository = ref.read(qsoRepositoryProvider);
    final artifacts = ref.read(qsoArtifactServiceProvider);
    final log = ref.read(qsoLogProvider.notifier);
    try {
      if (first == null) {
        if (!await repository.discardStationSegment(draft)) {
          throw StateError('recording_changed');
        }
      } else {
        final root = await getApplicationDocumentsDirectory();
        final dir = await Directory(
          p.join(root.path, 'audio'),
        ).create(recursive: true);
        final output = File(
          p.join(dir.path, 'qso_${DateTime.now().microsecondsSinceEpoch}.wav'),
        );
        try {
          await joinCapturedWavs(
            File(first.audioPath!),
            File(draft.audioPath!),
            output,
          );
          await repository.joinStationSegments(first, draft, output.path);
        } catch (_) {
          await artifacts.deleteOwnedAudioFileIfExists(output.path);
          rethrow;
        }
        await artifacts.deleteOwnedAudioFileIfExists(first.audioPath!);
      }
      if (draft.audioPath case final path?) {
        await artifacts.deleteOwnedAudioFileIfExists(path);
      }
      await log.refresh();
      if (context.mounted) ref.invalidate(localDataSummaryProvider);
    } catch (_) {
      if (context.mounted) showTopNotice(context, l10n.recordingStorageError);
    }
  }
}

class _StationProfilesScreen extends ConsumerWidget {
  const _StationProfilesScreen({this.pick = false});

  final bool pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stationProfiles)),
      body: ref
          .watch(stationProfilesProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: OutlinedButton(
                onPressed: () => ref.invalidate(stationProfilesProvider),
                child: Text(l10n.retry),
              ),
            ),
            data: (profiles) => ListView(
              padding: const EdgeInsets.all(AppLayout.gutter),
              children: [
                OutlinedButton.icon(
                  onPressed: () => _edit(context, ref, profiles, null),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.stationAddProfile),
                ),
                for (final (index, profile) in profiles.indexed)
                  ListTile(
                    title: Text(profile.name),
                    subtitle: Text(
                      [
                        _stationProfileKindLabel(l10n, profile.kind),
                        if (profile.frequency.isNotEmpty)
                          '${profile.frequency} MHz',
                        if (profile.mode.isNotEmpty) profile.mode,
                        if (profile.location.isNotEmpty) profile.location,
                      ].join(' · '),
                    ),
                    onTap: pick
                        ? () => Navigator.of(context).pop(profile)
                        : () => _edit(context, ref, profiles, index),
                  ),
              ],
            ),
          ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    List<StationParameters> profiles,
    int? index,
  ) async {
    final edited = await Navigator.of(context).push<StationParameters>(
      MaterialPageRoute(
        builder: (_) => _StationProfileForm(
          initial: index == null ? const StationParameters() : profiles[index],
          named: true,
        ),
      ),
    );
    if (!context.mounted || edited == null) return;
    try {
      await ref.read(settingsRepositoryProvider).saveStationProfiles([
        for (final (position, profile) in profiles.indexed)
          position == index ? edited : profile,
        if (index == null) edited,
      ]);
      if (context.mounted) ref.invalidate(stationProfilesProvider);
      if (context.mounted && pick) Navigator.of(context).pop(edited);
    } catch (_) {
      if (context.mounted) {
        showTopNotice(context, context.l10n.recordingStorageError);
      }
    }
  }
}

String _stationProfileKindLabel(
  AppLocalizations l10n,
  StationProfileKind kind,
) => switch (kind) {
  StationProfileKind.preset => l10n.stationPreset,
  StationProfileKind.frequency => l10n.stationFavorite,
  StationProfileKind.repeater => l10n.stationRepeater,
};

class _StationProfileForm extends StatefulWidget {
  const _StationProfileForm({required this.initial, this.named = false});

  final StationParameters initial;
  final bool named;

  @override
  State<_StationProfileForm> createState() => _StationProfileFormState();
}

class _StationProfileFormState extends State<_StationProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.name);
  late final _frequency = TextEditingController(text: widget.initial.frequency);
  late final _power = TextEditingController(text: widget.initial.power);
  late final _location = TextEditingController(text: widget.initial.location);
  late String? _mode = _dropdownValue(widget.initial.mode);
  late StationProfileKind _kind = widget.initial.kind;

  @override
  void dispose() {
    _name.dispose();
    _frequency.dispose();
    _power.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stationParameters)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            if (widget.named) ...[
              DropdownButtonFormField<StationProfileKind>(
                initialValue: _kind,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.stationProfiles),
                items: [
                  for (final kind in StationProfileKind.values)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(_stationProfileKindLabel(l10n, kind)),
                    ),
                ],
                onChanged: (value) => setState(() => _kind = value!),
              ),
              const SizedBox(height: AppLayout.groupGap),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: l10n.displayName),
                validator: (value) => value?.trim().isNotEmpty == true
                    ? null
                    : l10n.providerRequiredFields,
              ),
              const SizedBox(height: AppLayout.groupGap),
            ],
            if (widget.initial.satellite == null) ...[
              TextFormField(
                controller: _frequency,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${l10n.frequency} (MHz)',
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty && _kind == StationProfileKind.preset) {
                    return null;
                  }
                  final rate = double.tryParse(text);
                  return rate != null && rate >= 0.1 && rate <= 30000
                      ? null
                      : l10n.invalidFrequency;
                },
              ),
              const SizedBox(height: AppLayout.groupGap),
              _ModeDropdown(value: _mode, onChanged: (value) => _mode = value),
              const SizedBox(height: AppLayout.groupGap),
            ],
            if (_kind == StationProfileKind.preset) ...[
              TextFormField(
                controller: _power,
                decoration: InputDecoration(labelText: l10n.power),
              ),
              const SizedBox(height: AppLayout.groupGap),
              TextFormField(
                controller: _location,
                decoration: InputDecoration(
                  labelText: l10n.stationLocation,
                  helperText: l10n.qsoMapStationLocationHint,
                  helperMaxLines: 3,
                ),
              ),
              const SizedBox(height: AppLayout.groupGap),
            ],
            FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                Navigator.of(context).pop(
                  StationParameters(
                    name: _name.text.trim(),
                    kind: _kind,
                    frequency: _frequency.text.trim(),
                    mode: _mode ?? '',
                    power: _kind == StationProfileKind.preset
                        ? _power.text.trim()
                        : '',
                    location: _kind == StationProfileKind.preset
                        ? _location.text.trim()
                        : '',
                  ),
                );
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
