import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/adif_codec.dart';
import '../data/adif_import.dart';
import '../data/local_backup_service.dart';
import '../data/qsl_tracking_repository.dart';
import '../domain/app_models.dart';
import '../domain/cabrillo.dart';
import '../domain/cloud_usage.dart';
import '../domain/filter_helpers.dart';
import '../domain/provider_catalog.dart';
import '../domain/qso_activation.dart';
import '../domain/qso_satellite.dart';
import '../domain/qso_contest.dart';
import '../domain/qso_radio.dart';
import '../domain/qso_geography.dart';
import '../domain/qso_map.dart';
import '../domain/qso_qsl.dart';
import '../domain/qrz_upload.dart';
import '../services/cloud_meter.dart';
import '../services/cloud_network.dart';
import '../services/qso_callsign_review.dart';
import '../services/qso_quick_recap.dart';
import '../services/qso_segment_review.dart';
import '../services/local_audio_playback_service.dart';
import '../services/review_audio_clip.dart';
import '../services/qso_transcript_evidence.dart';
import '../services/release_info_service.dart';
import '../services/record_audio_capture_service.dart';
import '../services/wav_audio.dart';
import '../services/vrn76/vrn76_control.dart'
    show Vrn76Channel, RadioTemplate, Vrn76Reading;
import '../services/vrn76/vrn76_receiver.dart';
import '../services/vrn76/vrn76_recording_health.dart';
import '../services/vrn76/radio_recording_evidence.dart'
    show orderRadioTranscript;
import '../services/vrn76/vrn76_counterparty.dart'
    show readCounterparty, radioReportedCallsign;
import '../domain/qso_spoken_values.dart' show callsignIdentities;
import '../state/app_state.dart';
import '../state/cloud_usage_state.dart';
import '../state/station_session_state.dart';
import 'app_action_pair.dart';
import 'band_colors.dart';
import 'qrz_batch_screen.dart';
import 'theme.dart';

part 'app_dialog.dart';
part 'import_screen.dart';
part 'adif_import_screen.dart';
part 'callsign_history_screen.dart';
part 'qso_callsign_review_screen.dart';
part 'cloud_usage_screen.dart';
part 'local_backup_screen.dart';
part 'local_speech_settings_screen.dart';
part 'model_settings_screens.dart';
part 'recording_setup_screen.dart';
part 'quick_recap_screen.dart';
part 'qso_segment_review_screen.dart';
part 'review_clip_controls.dart';
part 'station_session_screen.dart';
part 'field_activity_dialog.dart';
part 'satellite_dialog.dart';
part 'contest_screen.dart';
part 'qso_cockpit.dart';
part 'vrn76_controls.dart';
part 'vrn76_diagnostics.dart';
part 'radio_display.dart';
part 'qso_map_screen.dart';
part 'qso_map_canvas.dart';
part 'qso_map_labels.dart';
part 'qso_map_panels.dart';
part 'qso_map_report.dart';
part 'qsl_tracking_dialog.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

enum _ExportFormat { adif, csv, rawTranscript }

class FirstRunSetupScreen extends ConsumerStatefulWidget {
  const FirstRunSetupScreen({super.key});

  @override
  ConsumerState<FirstRunSetupScreen> createState() =>
      _FirstRunSetupScreenState();
}

class _FirstRunSetupScreenState extends ConsumerState<FirstRunSetupScreen> {
  final _callsignController = TextEditingController();
  bool _languageAutoDetected = false;

  @override
  void initState() {
    super.initState();
    // 根据系统语言自动设置默认语言
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoDetectLanguage();
    });
  }

  void _autoDetectLanguage() {
    if (_languageAutoDetected) return;
    _languageAutoDetected = true;
    final systemLocale = PlatformDispatcher.instance.locale;
    if (systemLocale.languageCode == 'zh') {
      ref.read(appSettingsProvider.notifier).setLocaleMode(AppLocaleMode.zh);
    }
  }

  @override
  void dispose() {
    _callsignController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localeMode = ref.watch(localeModeProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.firstRunTitle,
              style: Theme.of(context).textTheme.appPageTitle,
            ),
            const SizedBox(height: 8),
            Text(l10n.firstRunSubtitle),
            const SizedBox(height: AppLayout.groupGap),
            FilledButton(
              onPressed: () => _completeSetup(),
              child: Text(l10n.setupGoToRecord),
            ),
            const SizedBox(height: AppLayout.smallGap),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => const _RecordingSetupScreen(),
                ),
              ),
              icon: const Icon(Icons.settings_voice_outlined),
              label: Text(l10n.recordingSetup),
            ),
            const SizedBox(height: AppLayout.smallGap),
            Wrap(
              spacing: AppLayout.smallGap,
              children: [
                TextButton.icon(
                  onPressed: () => _openManualQso(context),
                  icon: const Icon(Icons.edit_note),
                  label: Text(l10n.manualQso),
                ),
                TextButton.icon(
                  onPressed: () => _openPractice(context),
                  icon: const Icon(Icons.school_outlined),
                  label: Text(l10n.stationPractice),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.sectionGap),
            _SectionTitle(title: l10n.callsignSetup),
            Text(l10n.callsignSetupDesc),
            const SizedBox(height: 12),
            TextField(
              controller: _callsignController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: l10n.yourCallsign,
                hintText: l10n.yourCallsignHint,
                prefixIcon: const Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 24),
            _SectionTitle(title: l10n.language),
            _ChoiceCard<AppLocaleMode>(
              value: AppLocaleMode.system,
              groupValue: localeMode,
              title: l10n.followSystem,
              subtitle: l10n.followSystemDesc,
              icon: Icons.language,
              onSelected: (value) =>
                  ref.read(appSettingsProvider.notifier).setLocaleMode(value),
            ),
            _ChoiceCard<AppLocaleMode>(
              value: AppLocaleMode.zh,
              groupValue: localeMode,
              title: l10n.simplifiedChinese,
              subtitle: l10n.simplifiedChineseDesc,
              icon: Icons.translate,
              onSelected: (value) =>
                  ref.read(appSettingsProvider.notifier).setLocaleMode(value),
            ),
            _ChoiceCard<AppLocaleMode>(
              value: AppLocaleMode.en,
              groupValue: localeMode,
              title: l10n.english,
              subtitle: l10n.englishDesc,
              icon: Icons.translate,
              onSelected: (value) =>
                  ref.read(appSettingsProvider.notifier).setLocaleMode(value),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _completeSetup(),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.completeSetup),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _completeSetup() async {
    try {
      final current = await ref.read(appSettingsProvider.future);
      final callsign = _callsignController.text.trim();
      await ref
          .read(appSettingsProvider.notifier)
          .updateSettings(
            callsign.isNotEmpty
                ? current.copyWith(callsign: callsign)
                : current,
          );
      await ref.read(setupCompletedProvider.notifier).complete();
    } catch (_) {
      if (mounted) showTopNotice(context, context.l10n.setupSaveFailed);
    }
  }
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;
  final _openedTabs = {0};
  bool _showQsoMap = false;
  bool _recordLocked = false;
  bool _startupUpdateCheckStarted = false;
  bool _showingBudget = false;
  final _shownBudgets = <(String, UsageCurrency)>{};
  late final AppLifecycleListener _cloudLifecycle;

  @override
  void initState() {
    super.initState();
    _cloudLifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(cloudBudgetRemindersProvider);
        unawaited(
          ref
              .read(stationQueueProvider.notifier)
              .drain()
              .catchError((Object _) {}),
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkUpdateOnStartup());
      if (mounted) unawaited(_showRecoveredRecordings());
    });
  }

  Future<void> _showRecoveredRecordings() async {
    try {
      final recovered = await ref.read(recordingRecoveryProvider.future);
      if (mounted) {
        unawaited(
          ref
              .read(stationQueueProvider.notifier)
              .drain()
              .catchError((Object _) {}),
        );
      }
      if (!mounted || recovered == 0) return;
      ref.invalidate(qsoLogProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.recordingsRecovered),
          action: SnackBarAction(
            label: context.l10n.logs,
            onPressed: () {
              if (!mounted ||
                  _isRecordingFlowLocked(ref.read(recordingSessionProvider))) {
                return;
              }
              setState(() {
                _index = 1;
                _openedTabs.add(1);
              });
            },
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.recordingStorageError)),
        );
      }
    }
  }

  Future<void> _checkUpdateOnStartup() async {
    if (_startupUpdateCheckStarted || !mounted) {
      return;
    }
    _startupUpdateCheckStarted = true;
    try {
      final settings = await ref.read(appSettingsProvider.future);
      if (!settings.checkUpdatesOnStartup || !mounted) {
        return;
      }

      final info = await PackageInfo.fromPlatform();
      if (_isTestBuild(info)) {
        return;
      }
      final currentVersion = packageVersionForDisplay(
        info.version,
        info.buildNumber,
        development: false,
      );
      final updateState = await ref
          .read(appUpdateProvider.notifier)
          .checkForUpdate(currentVersion: currentVersion, silent: true);
      if (!mounted ||
          updateState.status != AppUpdateStatus.updateAvailable ||
          updateState.release == null) {
        return;
      }

      final l10n = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.newVersionAvailable),
          action: SnackBarAction(
            label: l10n.viewUpdate,
            onPressed: () {
              if (_isRecordingFlowLocked(ref.read(recordingSessionProvider))) {
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SoftwareUpdateScreen(),
                ),
              );
            },
          ),
        ),
      );
    } catch (_) {
      return;
    }
  }

  @override
  void dispose() {
    _cloudLifecycle.dispose();
    super.dispose();
  }

  Future<void> _maybeShowBudgetReminder() async {
    if (!mounted ||
        _showingBudget ||
        _isRecordingFlowLocked(ref.read(recordingSessionProvider)) ||
        ref.read(stationCaptureProvider) != null ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    final month = budgetMonth(ref.read(recordingClockProvider)());
    final currencies = ref
        .read(cloudBudgetRemindersProvider)
        .asData
        ?.value
        .where((currency) => !_shownBudgets.contains((month, currency)))
        .toList();
    if (currencies == null || currencies.isEmpty) return;
    _showingBudget = true;
    try {
      final labels = currencies
          .map((currency) => currency.name.toUpperCase())
          .join(' / ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.usageBudgetReached(labels))),
      );
      final settings = ref.read(settingsRepositoryProvider);
      _shownBudgets.addAll(currencies.map((currency) => (month, currency)));
      for (final currency in currencies) {
        await settings.rememberCloudBudgetReminder(currency, month);
      }
    } catch (_) {
      // The estimate is also shown on the budget page.
    } finally {
      if (mounted) ref.invalidate(cloudBudgetRemindersProvider);
      _showingBudget = false;
    }
  }

  bool _isRecordingFlowLocked(RecordingSessionState recorder) =>
      _recordLocked || recorder.isRecording || recorder.isProcessing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final recorder = ref.watch(recordingSessionProvider);
    ref.listen(stationQueueProvider, (_, _) {});
    final locked = _isRecordingFlowLocked(recorder);
    final reminders = ref.watch(cloudBudgetRemindersProvider).asData?.value;
    if (!locked &&
        reminders?.isNotEmpty == true &&
        ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_maybeShowBudgetReminder());
      });
    }
    final pages = [
      RecordScreen(
        onLockChanged: (value) => setState(() => _recordLocked = value),
      ),
      _openedTabs.contains(1)
          ? IndexedStack(
              index: _showQsoMap ? 1 : 0,
              children: [
                LogsScreen(onOpenMap: () => setState(() => _showQsoMap = true)),
                if (_showQsoMap)
                  QsoMapScreen(
                    onBack: () => setState(() => _showQsoMap = false),
                  ),
              ],
            )
          : const SizedBox.shrink(),
      _openedTabs.contains(2)
          ? const SettingsScreen()
          : const SizedBox.shrink(),
    ];

    return PopScope(
      canPop: !locked && !(_index == 1 && _showQsoMap),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !locked && _index == 1 && _showQsoMap) {
          setState(() => _showQsoMap = false);
        }
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          height: AppLayout.navigationHeight,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _index,
          onDestinationSelected: locked
              ? null
              : (value) => setState(() {
                  _index = value;
                  _openedTabs.add(value);
                  if (value == 1) _showQsoMap = false;
                }),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.mic),
              label: l10n.record,
            ),
            NavigationDestination(
              icon: const Icon(Icons.history),
              label: l10n.logs,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings),
              label: l10n.settings,
            ),
          ],
        ),
      ),
    );
  }
}

class RecordScreen extends ConsumerStatefulWidget {
  const RecordScreen({super.key, this.onLockChanged});

  final ValueChanged<bool>? onLockChanged;

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late int _activeTabIndex;
  static const _modes = [
    TranscriptionMode.recordOnly,
    TranscriptionMode.localAfterQso,
    TranscriptionMode.afterQso,
    TranscriptionMode.streaming,
  ];
  bool _finalizing = false;
  bool _savingMode = false;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<String?>? _recordingCommands;

  @override
  void initState() {
    super.initState();
    final currentMode = ref.read(transcriptionModeProvider);
    final initialIndex = _modes.indexOf(currentMode);
    _activeTabIndex = initialIndex;
    _tabController = TabController(
      length: _modes.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(_onTabChanged);
    _lifecycle = AppLifecycleListener(
      onPause: _onPause,
      onResume: () {
        ref.read(vrn76ReceiverProvider).health.lifecycle(foreground: true);
        _syncAwake();
      },
    );
    final service = ref.read(audioCaptureServiceProvider);
    if (service is RecordAudioCaptureService) {
      _recordingCommands = service.commands.listen((reason) {
        if (reason == null) {
          _finishFromNotification();
        } else {
          _finishInterrupted(reason: reason);
        }
      });
    }
  }

  void _onPause() {
    ref.read(vrn76ReceiverProvider).health.lifecycle(foreground: false);
    _syncAwake();
    final service = ref.read(audioCaptureServiceProvider);
    if (service is RecordAudioCaptureService && service.backgroundActive) {
      return;
    }
    _finishInterrupted();
  }

  void _finishFromNotification() {
    if (ref.read(stationCaptureProvider) != null) {
      unawaited(
        ref
            .read(stationCaptureProvider.notifier)
            .finishFromNotification()
            .catchError((Object _) => _recordingSaveError()),
      );
      return;
    }
    if (!ref.read(recordingSessionProvider).isRecording) return;
    unawaited(
      _finalize(
        () => ref
            .read(qsoCaptureProvider.notifier)
            .finishRecordedQso(deferProcessing: true),
        showReview: false,
      ),
    );
  }

  void _recordingSaveError() {
    if (mounted) showTopNotice(context, context.l10n.recordingStorageError);
  }

  void _finishInterrupted({String? reason}) {
    if (reason != null &&
        mounted &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      showTopNotice(context, _errorLabel(context, reason));
    }
    if (ref.read(stationCaptureProvider) != null) {
      unawaited(
        ref
            .read(stationCaptureProvider.notifier)
            .interrupt(reason: reason)
            .catchError((Object _) => _recordingSaveError()),
      );
      return;
    }
    if (_finalizing || !ref.read(recordingSessionProvider).isRecording) return;
    unawaited(
      _finalize(() async {
        final draft = await ref
            .read(qsoCaptureProvider.notifier)
            .finishRecordedQso(interrupted: true);
        if (mounted && reason != null) {
          ref
              .read(recordingSessionProvider.notifier)
              .reportRecordingEnd(reason);
        }
        return draft;
      }, showReview: false),
    );
  }

  void _syncAwake() {
    final enabled =
        ref.read(vrn76ReceiverProvider).isRadio ||
        ref.read(stationKeepAwakeProvider).asData?.value == true;
    final active = ref.read(recordingSessionProvider).isRecording;
    unawaited(
      _keepRecordingScreenAwake(
        enabled &&
            active &&
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      ),
    );
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    // 录音/处理中禁止切换转写模式：否则停止按钮会落到错误的 tab，
    // 导致录音模式与停止处理不匹配（如 afterQso 录音被按流式停止）。
    final session = ref.read(recordingSessionProvider);
    if (session.isRecording ||
        session.isProcessing ||
        _finalizing ||
        _savingMode) {
      _tabController.index = _activeTabIndex;
      return;
    }
    setState(() => _activeTabIndex = _tabController.index);
    final mode = _modes[_activeTabIndex];
    if (ref.read(transcriptionModeProvider) != mode) {
      unawaited(_saveMode(mode));
    }
  }

  Future<void> _saveMode(TranscriptionMode mode) async {
    _savingMode = true;
    try {
      await ref.read(appSettingsProvider.notifier).setTranscriptionMode(mode);
    } catch (_) {
      if (mounted) {
        final index = _modes.indexOf(ref.read(transcriptionModeProvider));
        setState(() => _activeTabIndex = index);
        _tabController.index = index;
        showTopNotice(context, context.l10n.setupSaveFailed);
      }
    } finally {
      _savingMode = false;
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _lifecycle.dispose();
    unawaited(_keepRecordingScreenAwake(false));
    unawaited(_recordingCommands?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen(stationKeepAwakeProvider, (_, _) => _syncAwake());
    ref.listen(transcriptionModeProvider, (_, mode) {
      final index = _modes.indexOf(mode);
      if (index != _activeTabIndex) _tabController.index = index;
    });

    ref.listen(recordingSessionProvider, (previous, next) {
      if (previous?.isRecording == next.isRecording) return;
      _syncAwake();
      if (!next.isRecording) return;
      final service = ref.read(audioCaptureServiceProvider);
      if (service is RecordAudioCaptureService && !service.backgroundActive) {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.paused) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _finishInterrupted();
          });
        }
      }
    });
    final session = ref.watch(recordingSessionProvider);
    final stationActive = ref.watch(stationCaptureProvider) != null;
    if (stationActive) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.stationMode)),
        body: const _StationSessionBody(),
      );
    }
    final capture = ref
        .watch(qsoCaptureProvider)
        .maybeWhen(
          data: (value) => value,
          orElse: () => QsoCaptureState(
            currentDraft: QsoDraft(
              callsign: const QsoField(value: ''),
              dateTime: const QsoField<DateTime?>(value: null),
              band: const QsoField(value: ''),
              frequency: const QsoField(value: ''),
              mode: const QsoField(value: ''),
              sentRst: const QsoField(value: ''),
              receivedRst: const QsoField(value: ''),
              status: LogStatus.draft,
            ),
          ),
        );
    final transcript = capture.transcriptSegments;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          _Vrn76Action(
            realtimeRequested:
                _modes[_activeTabIndex] == TranscriptionMode.streaming,
            onRecord: (radioLocalOnly) async {
              await ref
                  .read(qsoCaptureProvider.notifier)
                  .startRecordingQso(
                    mode: _modes[_activeTabIndex],
                    localOnly: radioLocalOnly,
                  );
            },
          ),
          IconButton(
            tooltip: l10n.cockpitTitle,
            onPressed: () => _openCockpit(
              context,
              QsoCockpit(
                mode: _modes[_activeTabIndex],
                localOnly: _modes[_activeTabIndex].keepsAudioOnDevice,
                onStart: () async {
                  await _startSelectedRecording(
                    context,
                    ref,
                    _modes[_activeTabIndex],
                  );
                },
                onLocalStart: () async {
                  await ref
                      .read(qsoCaptureProvider.notifier)
                      .startRecordingQso(
                        mode: TranscriptionMode.localAfterQso,
                        localOnly: true,
                      );
                },
                onStop: () => _finalize(
                  ref.read(qsoCaptureProvider.notifier).finishRecordedQso,
                ),
              ),
            ),
            icon: const Icon(Icons.fullscreen),
          ),
          IconButton(
            tooltip: l10n.stationMode,
            onPressed:
                session.isRecording || session.isProcessing || _finalizing
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const _StationSessionScreen(),
                    ),
                  ),
            icon: const Icon(Icons.sensors),
          ),
          IconButton(
            tooltip: l10n.manualQso,
            onPressed:
                session.isRecording || session.isProcessing || _finalizing
                ? null
                : () => _openManualQso(context),
            icon: const Icon(Icons.edit_note),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: [
            for (final label in [
              l10n.recordOnly,
              l10n.recordSetupLocalTab,
              l10n.cloudTranscriptionTab,
              l10n.liveCaptions,
            ])
              Tab(height: 56, child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: session.isRecording || session.isProcessing || _finalizing
            ? const NeverScrollableScrollPhysics()
            : null,
        children: [
          for (final mode in _modes)
            if (mode == TranscriptionMode.streaming)
              _StreamingTab(
                session: session,
                transcript: transcript,
                capture: capture,
                onFinalize: _finalize,
                finalizing: _finalizing,
              )
            else
              _AfterQsoTab(
                session: session,
                capture: capture,
                onFinalize: _finalize,
                finalizing: _finalizing,
                mode: mode,
              ),
        ],
      ),
    );
  }

  Future<void> _finalize(
    Future<QsoDraft?> Function() process, {
    bool showReview = true,
  }) async {
    if (_finalizing) return;
    setState(() => _finalizing = true);
    widget.onLockChanged?.call(true);
    try {
      final draft = await process();
      if (mounted && showReview && draft != null) {
        await _handleCompletedQso(context, ref, draft);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.recordingStorageError)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _finalizing = false);
        widget.onLockChanged?.call(false);
      }
    }
  }
}

class _AfterQsoTab extends ConsumerWidget {
  const _AfterQsoTab({
    required this.session,
    required this.capture,
    required this.onFinalize,
    required this.finalizing,
    required this.mode,
  });

  final RecordingSessionState session;
  final QsoCaptureState capture;
  final Future<void> Function(Future<QsoDraft?> Function()) onFinalize;
  final bool finalizing;
  final TranscriptionMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sessionQsos = ref.watch(qsoSessionProvider);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StatusPanel(session: session, finalizing: finalizing),
          const _Vrn76Readings(),
          if (session.isRecording) const _MicrophoneMeter(),
          if (!session.isRecording && !session.isProcessing)
            _RecordSetupSummary(mode: mode),
          if (session.errorMessage != null) ...[
            const SizedBox(height: 8),
            _PlaceholderCard(
              title: l10n.failed,
              text: _errorLabel(context, session.errorMessage!),
              icon: Icons.error_outline,
            ),
          ],
          if (capture.warningMessage != null) ...[
            const SizedBox(height: 8),
            _PlaceholderCard(
              title: l10n.needsReview,
              text: _captureWarningLabel(context, capture.warningMessage!),
              icon: Icons.info_outline,
            ),
          ],
          const SizedBox(height: 16),
          _CurrentSessionCard(qsos: sessionQsos),
        ],
      ),
      bottomNavigationBar: _RecordControls(
        session: session,
        mode: mode,
        finalizing: finalizing,
        onStopped: () =>
            onFinalize(ref.read(qsoCaptureProvider.notifier).finishRecordedQso),
      ),
    );
  }
}

class _StreamingTab extends ConsumerWidget {
  const _StreamingTab({
    required this.session,
    required this.transcript,
    required this.capture,
    required this.onFinalize,
    required this.finalizing,
  });

  final RecordingSessionState session;
  final List<TranscriptSegment> transcript;
  final QsoCaptureState capture;
  final Future<void> Function(Future<QsoDraft?> Function()) onFinalize;
  final bool finalizing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sessionQsos = ref.watch(qsoSessionProvider);
    final radio = ref.watch(vrn76StatusProvider).value?.selected == true;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StatusPanel(
            session: session,
            finalizing: finalizing,
            localFallback:
                radio &&
                capture.recognitionStatus == LiveRecognitionStatus.unavailable,
          ),
          const _Vrn76Readings(),
          if (session.isRecording && !radio) const _MicrophoneMeter(),
          if (session.errorMessage != null) ...[
            const SizedBox(height: 8),
            _PlaceholderCard(
              title: l10n.failed,
              text: _errorLabel(context, session.errorMessage!),
              icon: Icons.error_outline,
            ),
          ],
          if (!session.isRecording && !session.isProcessing)
            const _RecordSetupSummary(mode: TranscriptionMode.streaming),
          if (radio)
            _Vrn76RealtimeNotice(
              warning: capture.warningMessage,
              showReadiness: false,
            ),
          const SizedBox(height: 16),
          _TranscriptCard(
            segments: transcript,
            otherCallsign: capture.currentDraft.callsign.value,
            status: capture.recognitionStatus,
            warning: radio ? null : capture.warningMessage,
            recording: session.isRecording,
            microphoneDenied: _microphoneDenied(session),
          ),
          const SizedBox(height: 16),
          _RealtimeDraftCard(
            draft: capture.currentDraft,
            isStructuring: capture.isStructuring,
          ),
          const SizedBox(height: 16),
          _CurrentSessionCard(qsos: sessionQsos),
        ],
      ),
      bottomNavigationBar: _RecordControls(
        session: session,
        mode: TranscriptionMode.streaming,
        finalizing: finalizing,
        onStopped: () =>
            onFinalize(ref.read(qsoCaptureProvider.notifier).finishRecordedQso),
      ),
    );
  }
}

Future<void> _handleCompletedQso(
  BuildContext context,
  WidgetRef ref,
  QsoDraft draft,
) async {
  var saving = false;
  String? saveError;
  final local =
      draft.vrn76Audio ||
      ref.read(transcriptionModeProvider).keepsAudioOnDevice;
  final reviewNow = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final callsign = draft.callsign.value.trim();
          final summary = [
            if (callsign.isNotEmpty) callsign,
            _statusLabel(dialogContext, draft.status),
          ].join(' · ');
          return _AppDialog(
            title: Text(dialogContext.l10n.qsoReview),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(summary),
                if (draft.vrn76Audio) ...[
                  Text(dialogContext.l10n.vrn76Source),
                  for (final field in [draft.qth, draft.rig, draft.antenna])
                    if (field != null && field.value.isNotEmpty)
                      Text(field.value),
                ],
                if (draft.recordingStatus
                    case RecordingStatus.pending || RecordingStatus.failed)
                  Padding(
                    padding: const EdgeInsets.only(top: AppLayout.smallGap),
                    child: Text(
                      draft.recordingStatus == RecordingStatus.failed
                          ? dialogContext.l10n.recordingProcessingFailed
                          : local
                          ? dialogContext.l10n.localAsrPending
                          : dialogContext.l10n.recordingPending,
                    ),
                  ),
                if (draft.errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(_errorLabel(dialogContext, draft.errorMessage!)),
                ],
                if (saveError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${dialogContext.l10n.errorDetail}: $saveError',
                    style: Theme.of(dialogContext).textTheme.appSupporting
                        .copyWith(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() {
                          saving = true;
                          saveError = null;
                        });
                        try {
                          await ref
                              .read(qsoLogProvider.notifier)
                              .recordCompletedInSession(draft);
                          ref
                              .read(qsoCaptureProvider.notifier)
                              .clearCompletedQso();
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(false);
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              saving = false;
                              saveError = _errorLabel(dialogContext, '$error');
                            });
                          }
                        }
                      },
                child: saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(dialogContext.l10n.reviewLater),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () => Navigator.of(dialogContext).pop(true),
                child: Text(dialogContext.l10n.reviewNow),
              ),
            ],
          );
        },
      ),
    ),
  );
  if (reviewNow == true && context.mounted) {
    final latest = draft.id == null
        ? draft
        : await ref.read(qsoRepositoryProvider).findQso(draft.id!);
    if (!context.mounted || latest == null) return;
    final savedStatus = await Navigator.of(context).push(
      MaterialPageRoute<LogStatus>(
        builder: (_) => QsoReviewScreen(draft: latest, recordInSession: true),
      ),
    );
    if (savedStatus != null && context.mounted) {
      ref.read(qsoCaptureProvider.notifier).clearCompletedQso();
    }
  }
}

class _RealtimeDraftCard extends ConsumerWidget {
  const _RealtimeDraftCard({required this.draft, required this.isStructuring});

  final QsoDraft draft;
  final bool isStructuring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final bandOrFrequencyMissing =
        draft.band.value.trim().isEmpty && draft.frequency.value.trim().isEmpty;
    final fields = <_RealtimeDraftField>[
      _RealtimeDraftField(
        key: QsoFieldKey.callsign,
        label: l10n.callsign,
        field: draft.callsign,
        requiredMissing: draft.callsign.value.trim().isEmpty,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.band,
        label: l10n.band,
        field: draft.band,
        requiredMissing: bandOrFrequencyMissing,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.frequency,
        label: l10n.frequency,
        field: draft.frequency,
        requiredMissing: bandOrFrequencyMissing,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.mode,
        label: l10n.mode,
        field: draft.mode,
        requiredMissing: draft.mode.value.trim().isEmpty,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.sentRst,
        label: l10n.sentRst,
        field: draft.sentRst,
        requiredMissing: draft.sentRst.value.trim().isEmpty,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.receivedRst,
        label: l10n.receivedRst,
        field: draft.receivedRst,
        requiredMissing: draft.receivedRst.value.trim().isEmpty,
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.name,
        label: l10n.name,
        field: draft.name ?? const QsoField(value: ''),
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.qth,
        label: l10n.qth,
        field: draft.qth ?? const QsoField(value: ''),
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.rig,
        label: l10n.rig,
        field: draft.rig ?? const QsoField(value: ''),
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.antenna,
        label: l10n.antenna,
        field: draft.antenna ?? const QsoField(value: ''),
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.power,
        label: l10n.power,
        field: draft.power ?? const QsoField(value: ''),
      ),
      _RealtimeDraftField(
        key: QsoFieldKey.notes,
        label: l10n.notes,
        field: draft.notes ?? const QsoField(value: ''),
      ),
    ];
    final dateTime = draft.dateTime.value == null
        ? '—'
        : _formatDateTime(draft.dateTime.value!);
    final callsign = draft.callsign.value.trim();
    final summary = callsign.isEmpty ? dateTime : '$callsign · $dateTime';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: const Icon(Icons.auto_fix_high),
        title: Text(l10n.currentStructuredDraft),
        subtitle: Text(
          isStructuring ? l10n.structuringInProgress : summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (isStructuring) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
          ],
          for (final item in fields)
            _RealtimeDraftFieldTile(
              item: item,
              onEdit: () => _editField(context, ref, item),
              onReview: () => ref
                  .read(qsoCaptureProvider.notifier)
                  .reviewCurrentDraftField(item.key),
            ),
        ],
      ),
    );
  }

  Future<void> _editField(
    BuildContext context,
    WidgetRef ref,
    _RealtimeDraftField item,
  ) async {
    var edited = item.field.value;
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _AppDialog(
        title: Text(dialogContext.l10n.editField),
        content: TextFormField(
          initialValue: item.field.value,
          autofocus: true,
          decoration: InputDecoration(labelText: item.label),
          textInputAction: TextInputAction.done,
          onChanged: (value) => edited = value,
          onFieldSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              MaterialLocalizations.of(dialogContext).cancelButtonLabel,
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(edited),
            child: Text(MaterialLocalizations.of(dialogContext).okButtonLabel),
          ),
        ],
      ),
    );
    if (value == null || !context.mounted) {
      return;
    }
    ref
        .read(qsoCaptureProvider.notifier)
        .editCurrentDraftField(item.key, value);
  }
}

class _RealtimeDraftField {
  const _RealtimeDraftField({
    required this.key,
    required this.label,
    required this.field,
    this.requiredMissing = false,
  });

  final QsoFieldKey key;
  final String label;
  final QsoField<String> field;
  final bool requiredMissing;

  bool get needsReview {
    final hasValue = field.value.trim().isNotEmpty;
    return (hasValue && field.needsReview) ||
        (requiredMissing && !field.reviewed && !field.userEdited);
  }
}

class _RealtimeDraftFieldTile extends StatelessWidget {
  const _RealtimeDraftFieldTile({
    required this.item,
    required this.onEdit,
    required this.onReview,
  });

  final _RealtimeDraftField item;
  final VoidCallback onEdit;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sourceText = item.field.sourceText?.trim();
    return Container(
      margin: const EdgeInsets.only(top: AppLayout.smallGap),
      decoration: BoxDecoration(
        color: item.needsReview ? colors.secondaryContainer : null,
        borderRadius: AppLayout.panelRadius,
        border: Border.all(
          color: item.needsReview ? colors.secondary : colors.outlineVariant,
        ),
      ),
      child: ListTile(
        dense: true,
        title: Text(item.label),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.field.value.trim().isEmpty ? '—' : item.field.value),
            if (item.needsReview)
              Text(
                context.l10n.reviewRequired,
                style: Theme.of(context).textTheme.appMetadata.copyWith(
                  color: colors.onSecondaryContainer,
                ),
              ),
            if (item.needsReview && sourceText?.isNotEmpty == true)
              Text(
                '${context.l10n.sourceExcerpt}: $sourceText',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.needsReview)
              IconButton(
                tooltip: context.l10n.confirmFieldCorrect,
                onPressed: onReview,
                icon: const Icon(Icons.check_circle_outline),
              ),
            IconButton(
              tooltip: context.l10n.editField,
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        onTap: onEdit,
      ),
    );
  }
}

class _CurrentSessionCard extends StatelessWidget {
  const _CurrentSessionCard({required this.qsos});

  final List<QsoDraft> qsos;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.recentSession,
              style: Theme.of(context).textTheme.appSectionTitle,
            ),
            const SizedBox(height: 8),
            if (qsos.isEmpty)
              Text(context.l10n.noSessionQsos)
            else
              for (final qso in qsos.reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.radio),
                  title: Text(
                    qso.callsign.value.trim().isEmpty
                        ? '—'
                        : qso.callsign.value,
                  ),
                  subtitle: Text(
                    [
                      qso.band.value,
                      qso.frequency.value,
                      qso.mode.value,
                      _statusLabel(context, qso.status),
                    ].where((value) => value.trim().isNotEmpty).join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<LogStatus>(
                      builder: (_) =>
                          QsoReviewScreen(draft: qso, recordInSession: true),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _RecordControls extends ConsumerWidget {
  const _RecordControls({
    required this.session,
    required this.mode,
    required this.onStopped,
    required this.finalizing,
  });

  final RecordingSessionState session;
  final TranscriptionMode mode;
  final bool finalizing;

  final Future<void> Function() onStopped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stopping = session.isRecording;
    final colors = Theme.of(context).colorScheme;
    final setup = stopping ? null : _recordSetupAction(context, ref, mode);
    final radioAfterRecording =
        mode == TranscriptionMode.afterQso &&
        ref.watch(vrn76StatusProvider).value?.selected == true;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppLayout.gutter,
          AppLayout.smallGap,
          AppLayout.gutter,
          AppLayout.gutter,
        ),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(AppLayout.recordingActionHeight),
            backgroundColor: stopping ? colors.error : colors.primary,
            foregroundColor: stopping ? colors.onError : colors.onPrimary,
          ),
          onPressed: session.isProcessing || finalizing
              ? null
              : () async {
                  if (stopping) {
                    unawaited(HapticFeedback.mediumImpact());
                    await onStopped();
                  } else {
                    unawaited(HapticFeedback.selectionClick());
                    if (setup == null) {
                      await _startSelectedRecording(context, ref, mode);
                    } else {
                      await setup.onPressed();
                    }
                  }
                },
          icon: Icon(stopping ? Icons.stop : setup?.icon ?? Icons.mic),
          label: Text(
            stopping
                ? l10n.endRecording
                : setup?.label ??
                      switch (mode) {
                        TranscriptionMode.afterQso when !radioAfterRecording =>
                          l10n.setupRecordCloud,
                        TranscriptionMode.streaming => l10n.setupRecordLive,
                        _ => l10n.startRecording,
                      },
          ),
        ),
      ),
    );
  }
}

enum _FilterDimension { status, band, mode }

class LogsScreen extends ConsumerStatefulWidget {
  const LogsScreen({super.key, this.onOpenMap});

  final VoidCallback? onOpenMap;

  @override
  ConsumerState<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends ConsumerState<LogsScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  _FilterDimension _dimension = _FilterDimension.status;
  LogStatus? _status;
  String? _band;
  String? _mode;
  bool _dateDesc = true;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() {});
    });
  }

  String _dimensionLabel(BuildContext context, _FilterDimension dimension) {
    final l10n = context.l10n;
    return switch (dimension) {
      _FilterDimension.status => l10n.filterDimensionStatus,
      _FilterDimension.band => l10n.filterDimensionBand,
      _FilterDimension.mode => l10n.filterDimensionMode,
    };
  }

  void _cycleFilterDimension() {
    final dimensions = _FilterDimension.values;
    final nextIndex = (dimensions.indexOf(_dimension) + 1) % dimensions.length;
    setState(() => _dimension = dimensions[nextIndex]);
  }

  void _clearLogFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _status = null;
      _band = null;
      _mode = null;
    });
  }

  Widget _activeFilter(
    _FilterDimension dimension,
    String value,
    VoidCallback clear,
  ) {
    final label = '${_dimensionLabel(context, dimension)} · $value';
    return ActionChip(
      avatar: const Icon(Icons.close, size: 16),
      label: Text(label, semanticsLabel: context.l10n.removeLogFilter(label)),
      onPressed: () => setState(clear),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final logsState = ref.watch(qsoLogProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.logs),
        actions: [
          IconButton(
            tooltip: l10n.qsoMapTitle,
            onPressed:
                widget.onOpenMap ??
                () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => QsoMapScreen(
                        onBack: () => Navigator.of(context).pop(),
                      ),
                    ),
                  );
                },
            icon: const Icon(Icons.map_outlined),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ImportScreen()),
            ),
            child: Text(l10n.import),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ExportScreen()),
            ),
            child: Text(l10n.export),
          ),
        ],
      ),
      body: logsState.when(
        data: (allLogs) {
          final filteredLogs = allLogs.where(_matchesLogFilter).toList();
          filteredLogs.sort((a, b) {
            final ta = a.dateTime.value;
            final tb = b.dateTime.value;
            if (ta == null && tb == null) return 0;
            if (ta == null) return 1;
            if (tb == null) return -1;
            return _dateDesc ? tb.compareTo(ta) : ta.compareTo(tb);
          });
          final dimensionChips = _buildDimensionChips(context, allLogs);
          final activeFilters = [
            if (_status case final status?)
              _activeFilter(
                _FilterDimension.status,
                _statusLabel(context, status),
                () => _status = null,
              ),
            if (_band case final band?)
              _activeFilter(_FilterDimension.band, band, () => _band = null),
            if (_mode case final mode?)
              _activeFilter(_FilterDimension.mode, mode, () => _mode = null),
          ];
          return RefreshIndicator(
            onRefresh: () => ref.read(qsoLogProvider.notifier).refresh(),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Wrap(
                            spacing: AppLayout.smallGap,
                            runSpacing: AppLayout.smallGap,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _openQuickRecap(context),
                                icon: const Icon(Icons.edit_note),
                                label: Text(l10n.quickRecap),
                              ),
                              OutlinedButton.icon(
                                onPressed: filteredLogs.isEmpty
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => QrzBatchScreen(
                                            ids: filteredLogs
                                                .map((log) => log.id)
                                                .nonNulls
                                                .toList(),
                                          ),
                                        ),
                                      ),
                                icon: const Icon(Icons.cloud_upload_outlined),
                                label: Text(l10n.qrzBatchTitle),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppLayout.smallGap),
                        TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: l10n.searchLogs,
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    tooltip: l10n.clearLogSearch,
                                    onPressed: () {
                                      _searchDebounce?.cancel();
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                          ),
                          onChanged: _onSearchChanged,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height:
                              AppLayout.controlHeight +
                              (MediaQuery.textScalerOf(
                                        context,
                                      ).scale(AppTypeScale.supporting) -
                                      AppTypeScale.supporting)
                                  .clamp(0.0, double.infinity),
                          child: Row(
                            children: [
                              SizedBox.square(
                                dimension: AppLayout.controlHeight,
                                child: IconButton(
                                  tooltip: l10n.filter,
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.standard,
                                  icon: const Icon(Icons.filter_list, size: 20),
                                  onPressed: _cycleFilterDimension,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: ListView(
                                  key: ValueKey(_dimension),
                                  scrollDirection: Axis.horizontal,
                                  children: dimensionChips,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ActionChip(
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              visualDensity: VisualDensity.standard,
                              label: Text(
                                '${l10n.sortDate} ${_dateDesc ? '↓' : '↑'}',
                              ),
                              onPressed: () =>
                                  setState(() => _dateDesc = !_dateDesc),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${_dimensionLabel(context, _dimension)} · '
                                '${l10n.logCount(filteredLogs.length)}',
                                textAlign: TextAlign.end,
                                style: Theme.of(context).textTheme.appMetadata
                                    .copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        if (activeFilters.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(
                              spacing: AppLayout.smallGap,
                              children: activeFilters,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (filteredLogs.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _PlaceholderCard(
                            title: l10n.logs,
                            text: allLogs.isEmpty
                                ? l10n.noLogs
                                : l10n.noLogsMatchFilters,
                            icon: Icons.info_outline,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: allLogs.isEmpty
                                ? () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const ImportScreen(),
                                    ),
                                  )
                                : _clearLogFilters,
                            icon: Icon(
                              allLogs.isEmpty
                                  ? Icons.file_download
                                  : Icons.filter_alt_off,
                            ),
                            label: Text(
                              allLogs.isEmpty ? l10n.import : l10n.clearFilters,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    sliver: SliverList.separated(
                      itemCount: filteredLogs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) =>
                          _LogListItem(log: filteredLogs[index]),
                    ),
                  ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
              ],
            ),
          );
        },
        error: (_, _) => ListView(
          padding: const EdgeInsets.all(AppLayout.gutter),
          children: [
            _PlaceholderCard(
              title: l10n.failed,
              text: l10n.logLoadFailed,
              icon: Icons.error_outline,
            ),
            const SizedBox(height: AppLayout.groupGap),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(qsoLogProvider),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  bool _matchesLogFilter(QsoDraft log) {
    final search = _searchController.text.trim().toUpperCase();

    final matchesSearch =
        search.isEmpty ||
        log.callsign.value.toUpperCase().contains(search) ||
        (log.notes?.value.toUpperCase().contains(search) ?? false) ||
        (log.rawTranscript?.toUpperCase().contains(search) ?? false) ||
        (log.qth?.value.toUpperCase().contains(search) ?? false);

    return matchesSearch &&
        (_status == null ||
            log.status == _status ||
            (_status == LogStatus.confirmed &&
                log.status == LogStatus.exported)) &&
        (_band == null ||
            _band!.toLowerCase() == log.band.value.trim().toLowerCase()) &&
        (_mode == null ||
            _mode!.toLowerCase() == log.mode.value.trim().toLowerCase());
  }

  List<Widget> _buildDimensionChips(
    BuildContext context,
    List<QsoDraft> allLogs,
  ) {
    final l10n = context.l10n;
    switch (_dimension) {
      case _FilterDimension.status:
        return [
          _optionChip(context, l10n.all, _status == null, () {
            setState(() => _status = null);
          }),
          for (final s in LogStatus.values)
            _optionChip(
              context,
              s == LogStatus.confirmed
                  ? l10n.fieldExportReviewed
                  : _statusLabel(context, s),
              _status == s,
              () {
                setState(() => _status = s);
              },
            ),
        ];
      case _FilterDimension.band:
        final bands =
            allLogs
                .map((l) => l.band.value.trim())
                .where((b) => b.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        return [
          _optionChip(context, l10n.all, _band == null, () {
            setState(() => _band = null);
          }),
          for (final b in bands)
            _optionChip(context, b, _band == b, () {
              setState(() => _band = b);
            }),
        ];
      case _FilterDimension.mode:
        final modes =
            allLogs
                .map((l) => l.mode.value.trim())
                .where((m) => m.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        return [
          _optionChip(context, l10n.all, _mode == null, () {
            setState(() => _mode = null);
          }),
          for (final m in modes)
            _optionChip(context, m, _mode == m, () {
              setState(() => _mode = m);
            }),
        ];
    }
  }

  Widget _optionChip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onSelected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
    );
  }
}

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, this.station});

  final StationSession? station;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  _ExportFormat _format = _ExportFormat.adif;
  LogStatus? _status = LogStatus.confirmed;
  String? _band;
  String? _mode;
  DateTime? _from;
  DateTime? _to;
  bool _exporting = false;

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final logs = ref
        .watch(qsoLogProvider)
        .maybeWhen(data: (value) => value, orElse: () => const <QsoDraft>[]);
    final exportHistoryState = ref.watch(exportHistoryProvider);
    final selectedCount = logs.where(_matchesExportFilter).length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportLogs)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.station case final station?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppLayout.groupGap),
              child: Text(
                '${station.parameters.displayName} · ${_formatDateTime(station.startedAt.toLocal())}',
                style: Theme.of(context).textTheme.appSectionTitle,
              ),
            ),
          _CardSection(
            title: l10n.format,
            children: [
              SegmentedButton<_ExportFormat>(
                segments: [
                  const ButtonSegment(
                    value: _ExportFormat.adif,
                    label: Text('ADIF'),
                  ),
                  const ButtonSegment(
                    value: _ExportFormat.csv,
                    label: Text('CSV'),
                  ),
                  ButtonSegment(
                    value: _ExportFormat.rawTranscript,
                    label: Text(l10n.rawTranscript),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: (selection) {
                  setState(() => _format = selection.first);
                },
              ),
              if (_format == _ExportFormat.adif && logs.any((qso) => qso.isFmo))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l10n.fmoAdifExcluded),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _CardSection(
            title: l10n.filters,
            children: [
              DropdownButtonFormField<LogStatus?>(
                initialValue: _status,
                decoration: InputDecoration(labelText: l10n.status),
                hint: Text(l10n.all),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.all)),
                  for (final status in LogStatus.values)
                    DropdownMenuItem(
                      value: status,
                      child: Text(
                        widget.station != null && status == LogStatus.confirmed
                            ? l10n.fieldExportReviewed
                            : status == LogStatus.confirmed
                            ? l10n.exportConfirmedPending
                            : _statusLabel(context, status),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: 12),
              _TwoColumnFields(
                left: _BandDropdown(
                  value: _band,
                  includeAll: true,
                  onChanged: (value) => setState(() => _band = value),
                ),
                right: _ModeDropdown(
                  value: _mode,
                  includeAll: true,
                  onChanged: (value) => setState(() => _mode = value),
                ),
              ),
              _TwoColumnFields(
                left: _DatePickerField(
                  label: l10n.fromDate,
                  value: _from,
                  onPick: (value) => setState(() => _from = value),
                  onClear: _from == null
                      ? null
                      : () => setState(() => _from = null),
                ),
                right: _DatePickerField(
                  label: l10n.toDate,
                  value: _to,
                  onPick: (value) => setState(() => _to = value),
                  onClear: _to == null
                      ? null
                      : () => setState(() => _to = null),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.filter_alt_off),
                  label: Text(l10n.clearFilters),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '$selectedCount ${l10n.selectedForExport}',
              style: Theme.of(context).textTheme.appControlLabel.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: selectedCount == 0 || _exporting ? null : _exportToFile,
            icon: const Icon(Icons.file_download),
            label: Text(l10n.exportToFile),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.exportHistory,
            style: Theme.of(context).textTheme.appSectionTitle,
          ),
          const SizedBox(height: 12),
          ...exportHistoryState.when(
            data: (history) => [
              if (history.isEmpty)
                _PlaceholderCard(
                  title: l10n.exportHistory,
                  text: l10n.noExportHistory,
                  icon: Icons.info_outline,
                ),
              for (final entry in history) _ExportHistoryItem(entry: entry),
            ],
            error: (error, stackTrace) => [
              _PlaceholderCard(
                title: l10n.failed,
                text: l10n.exportHistoryLoadFailed,
                icon: Icons.error_outline,
              ),
            ],
            loading: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }

  bool _matchesExportFilter(QsoDraft draft) {
    final filter = _currentFilter();
    final band = filter.band;
    final mode = filter.mode;
    return (_format != _ExportFormat.adif || !draft.isFmo) &&
        (filter.stationSessionId == null ||
            draft.stationSessionId == filter.stationSessionId) &&
        (filter.status == null ||
            draft.status == filter.status ||
            (filter.status == LogStatus.confirmed &&
                filter.includeExported &&
                draft.status == LogStatus.exported)) &&
        (filter.from == null ||
            (draft.dateTime.value != null &&
                !draft.dateTime.value!.isBefore(filter.from!))) &&
        (filter.to == null ||
            (draft.dateTime.value != null &&
                !draft.dateTime.value!.isAfter(filter.to!))) &&
        matchesFilterText(draft.band.value, band) &&
        matchesFilterText(draft.mode.value, mode);
  }

  ExportFilter _currentFilter() {
    return ExportFilter(
      status: _status,
      from: _from,
      to: _inclusiveDateEnd(_to),
      band: _band,
      mode: _mode,
      stationSessionId: widget.station?.id,
      includeExported: widget.station != null,
    );
  }

  void _clearFilters() {
    setState(() {
      _status = null;
      _band = null;
      _mode = null;
      _from = null;
      _to = null;
    });
  }

  Future<void> _exportToFile() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await _writeExport();
    } catch (_) {
      if (mounted) showTopNotice(context, context.l10n.exportWriteFailed);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _writeExport() async {
    final l10n = context.l10n;
    final service = ref.read(exportServiceProvider);
    final filter = _currentFilter();
    final repository = ref.read(exportHistoryRepositoryProvider);
    final format = _format;
    final generated = switch (format) {
      _ExportFormat.adif => await service.exportAdif(filter),
      _ExportFormat.csv => await service.exportCsv(filter),
      _ExportFormat.rawTranscript => await service.exportRawTranscript(filter),
    };
    if (generated.qsoIds.isEmpty || !mounted) return;
    final extension = switch (format) {
      _ExportFormat.adif => 'adi',
      _ExportFormat.csv => 'csv',
      _ExportFormat.rawTranscript => 'txt',
    };
    final now = DateTime.now();
    final stamp = _formatLocalDateTime(
      now,
    ).replaceAll(' ', '_').replaceAll(':', '-');
    final suggestedName =
        'QSO_$stamp-${now.second.toString().padLeft(2, '0')}.$extension';
    String fileName;
    String location;
    if (Platform.isAndroid) {
      final transfer = await (await getTemporaryDirectory()).createTemp(
        'qso-export-',
      );
      try {
        final file = File(p.join(transfer.path, suggestedName));
        await file.writeAsString(generated.content, flush: true);
        final result = await _logExportFiles
            .invokeMapMethod<String, String>('saveLogExport', {
              'name': suggestedName,
              'path': file.path,
              'limit': await file.length(),
              'mime': switch (format) {
                _ExportFormat.adif => 'application/x-adif',
                _ExportFormat.csv => 'text/csv',
                _ExportFormat.rawTranscript => 'text/plain',
              },
            });
        if (result == null) return;
        fileName = result['name'] ?? suggestedName;
        location = result['uri'] ?? fileName;
      } finally {
        await transfer.delete(recursive: true);
      }
    } else {
      final destination = await FilePicker.platform.saveFile(
        dialogTitle: l10n.exportLogs,
        fileName: suggestedName,
        type: FileType.custom,
        allowedExtensions: [extension],
        bytes: Uint8List.fromList(utf8.encode(generated.content)),
      );
      if (destination == null) return;
      fileName = p.basename(destination);
      location = destination;
    }
    try {
      await repository.saveExport(
        format: extension,
        filePath: location,
        qsoCount: generated.qsoIds.length,
        filterSummary: jsonEncode({
          'name': fileName,
          'status': filter.status?.name ?? 'all',
          'from': filter.from?.toIso8601String(),
          'to': filter.to?.toIso8601String(),
          'band': filter.band,
          'mode': filter.mode,
          'session': widget.station?.parameters.displayName,
          'includeExported': filter.includeExported,
        }),
        confirmedQsoVersions: generated.confirmedQsoVersions,
      );
    } catch (_) {
      if (!mounted) {
        rethrow;
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => _AppDialog(
          title: Text('${l10n.exportHistory} / ${l10n.status}: ${l10n.failed}'),
          content: Text(l10n.exportHistoryWriteFailed(fileName)),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                MaterialLocalizations.of(dialogContext).okButtonLabel,
              ),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) {
      return;
    }
    ref.invalidate(qsoLogProvider);
    ref.invalidate(exportHistoryProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${l10n.exportedTo} $fileName')));
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final language = switch (ref.watch(localeModeProvider)) {
      AppLocaleMode.system => l10n.followSystem,
      AppLocaleMode.zh => l10n.simplifiedChinese,
      AppLocaleMode.en => l10n.english,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: AppLayout.settingsPagePadding,
        children: [
          _SettingsPageHeader(subtitle: l10n.settingsOverviewDesc),
          const SizedBox(height: AppLayout.sectionGap),
          _SettingsGroup(
            title: l10n.stationSettings,
            children: [
              _SettingsTile(
                icon: Icons.badge,
                title: l10n.callsignSetup,
                subtitle: l10n.callsignSetupDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CallsignSettingsScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.radio,
                title: l10n.stationEquipment,
                subtitle: l10n.stationEquipmentDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const StationEquipmentScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppLayout.sectionGap),
          _SettingsGroup(
            title: l10n.transcriptionAndStructuring,
            children: [
              _SettingsTile(
                icon: Icons.settings_voice_outlined,
                title: l10n.recordingSetup,
                subtitle: l10n.recordingSetupHelp,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const _RecordingSetupScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppLayout.sectionGap),
          _SettingsGroup(
            title: l10n.appSettings,
            children: [
              _SettingsTile(
                icon: Icons.bluetooth,
                title: l10n.vrn76Display,
                subtitle: l10n.vrn76DisplayHelp,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Vrn76DisplayScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.cloud_upload_outlined,
                title: l10n.logbookUploads,
                subtitle: l10n.logbookUploadsDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LogbookIntegrationSettingsScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.language,
                title: l10n.language,
                subtitle: language,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LanguageSettingsScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.warning_amber,
                title: l10n.failureHandling,
                subtitle: l10n.showErrorsDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TranscriptionSettingsScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.audio_file,
                title: l10n.audioRetention,
                subtitle: l10n.audioRetentionDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AudioRetentionSettingsScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.bookmark_outline,
                title: l10n.stationProfiles,
                subtitle: l10n.stationParameters,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const _StationProfilesScreen(),
                  ),
                ),
              ),
              SwitchListTile(
                title: Text(l10n.stationKeepAwake),
                value:
                    ref.watch(stationKeepAwakeProvider).asData?.value ?? false,
                onChanged: (enabled) async {
                  try {
                    await ref
                        .read(settingsRepositoryProvider)
                        .saveStationKeepAwake(enabled);
                    if (context.mounted) {
                      ref.invalidate(stationKeepAwakeProvider);
                    }
                  } catch (_) {
                    if (context.mounted) {
                      showTopNotice(context, l10n.recordingStorageError);
                    }
                  }
                },
              ),
              _SettingsTile(
                icon: Icons.storage,
                title: l10n.localDataManagement,
                subtitle: l10n.localDataManagementDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LocalDataManagementScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.system_update,
                title: l10n.softwareUpdate,
                subtitle: l10n.softwareUpdateDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SoftwareUpdateScreen(),
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.bolt,
                title: l10n.tokenUsage,
                subtitle: l10n.tokenUsageDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TokenUsageScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SettingsGroup(
            title: l10n.about,
            children: [
              _SettingsTile(
                icon: Icons.school_outlined,
                title: l10n.stationPractice,
                subtitle: l10n.stationPracticeDetail,
                onTap: () => _openPractice(context),
              ),
              _SettingsTile(
                icon: Icons.info_outline,
                title: l10n.about,
                subtitle: l10n.aboutDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class LogbookIntegrationSettingsScreen extends ConsumerStatefulWidget {
  const LogbookIntegrationSettingsScreen({super.key});

  @override
  ConsumerState<LogbookIntegrationSettingsScreen> createState() =>
      _LogbookIntegrationSettingsScreenState();
}

class _LogbookIntegrationSettingsScreenState
    extends ConsumerState<LogbookIntegrationSettingsScreen> {
  final _qrzApiKeyController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _qrzApiKeyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final key = await ref.read(settingsRepositoryProvider).loadQrzApiKey();
    if (mounted) {
      setState(() {
        _qrzApiKeyController.text = key;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveQrzApiKey(_qrzApiKeyController.text);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.logbookSettingsSaved)),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pasteApiKey() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      setState(() => _qrzApiKeyController.text = text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final disabled = _loading || _saving;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.logbookUploads)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
          ],
          _CardSection(
            title: 'QRZ',
            children: [
              TextField(
                controller: _qrzApiKeyController,
                enabled: !disabled,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.qrzApiKey,
                  helperText: l10n.qrzApiKeyHint,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.content_paste),
                    tooltip: l10n.paste,
                    onPressed: disabled ? null : _pasteApiKey,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: disabled ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: Text(l10n.save),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _PlaceholderCard(
            title: 'LoTW',
            text: l10n.lotwTqslRequired,
            icon: Icons.lock_outline,
          ),
        ],
      ),
    );
  }
}

class SoftwareUpdateScreen extends ConsumerStatefulWidget {
  const SoftwareUpdateScreen({super.key});

  @override
  ConsumerState<SoftwareUpdateScreen> createState() =>
      _SoftwareUpdateScreenState();
}

class _SoftwareUpdateScreenState extends ConsumerState<SoftwareUpdateScreen> {
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() => _packageInfo = info);
    }
  }

  String get _currentVersion {
    final info = _packageInfo;
    if (info == null) {
      return '-';
    }
    return packageVersionForDisplay(
      info.version,
      info.buildNumber,
      development: _isTestBuild(info),
    );
  }

  Future<void> _checkUpdate() async {
    var info = _packageInfo;
    if (info == null) {
      info = await PackageInfo.fromPlatform();
      if (!mounted) {
        return;
      }
      setState(() => _packageInfo = info);
    }
    await ref
        .read(appUpdateProvider.notifier)
        .checkForUpdate(currentVersion: _currentVersion);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(url)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final updateState = ref.watch(appUpdateProvider);
    final release = updateState.release;
    final checkUpdatesOnStartup = ref.watch(checkUpdatesOnStartupProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.softwareUpdate)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _versionRow(l10n.currentVersion, _currentVersion),
          if (release != null) _versionRow(l10n.latestVersion, release.version),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: updateState.isBusy || _packageInfo == null
                ? null
                : _checkUpdate,
            icon: updateState.status == AppUpdateStatus.checking
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: Text(l10n.checkUpdate),
          ),
          const SizedBox(height: 8),
          if (_packageInfo != null && !_isTestBuild(_packageInfo!))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.update),
              title: Text(l10n.checkUpdatesOnStartup),
              value: checkUpdatesOnStartup,
              onChanged: (value) => ref
                  .read(appSettingsProvider.notifier)
                  .setCheckUpdatesOnStartup(value),
            ),
          const SizedBox(height: 24),
          ..._resultWidgets(context, updateState),
        ],
      ),
    );
  }

  Widget _versionRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: Theme.of(context).textTheme.appBody),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.appItemTitle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _resultWidgets(
    BuildContext context,
    AppUpdateState updateState,
  ) {
    final l10n = context.l10n;
    if (updateState.status == AppUpdateStatus.checking) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }
    if (updateState.status == AppUpdateStatus.noRelease) {
      return [
        Text(l10n.noReleaseAvailable),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _checkUpdate, child: Text(l10n.retry)),
      ];
    }

    final release = updateState.release;
    if (release == null) {
      if (updateState.status == AppUpdateStatus.failed) {
        return [
          _UpdateStatusRow(
            icon: Icons.error_outline,
            text: _updateErrorLabel(context, updateState.errorCode),
            isError: true,
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _checkUpdate, child: Text(l10n.retry)),
        ];
      }
      return const [];
    }
    final hasUpdate = compareVersions(release.version, _currentVersion) > 0;
    if (!hasUpdate) {
      return [
        Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade600),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.upToDate)),
          ],
        ),
      ];
    }

    final widgets = <Widget>[
      if (updateState.status == AppUpdateStatus.failed) ...[
        _UpdateStatusRow(
          icon: Icons.error_outline,
          text: _updateErrorLabel(context, updateState.errorCode),
          isError: true,
        ),
        const SizedBox(height: 12),
      ],
      Text(
        l10n.newVersionAvailable,
        style: Theme.of(context).textTheme.appItemTitle,
      ),
      const SizedBox(height: 12),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(l10n.updateNotes),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: MarkdownBody(
              data: release.notes.isEmpty ? release.title : release.notes,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
    ];
    widgets.addAll(_downloadWidgets(context, release, updateState));
    return widgets;
  }

  List<Widget> _downloadWidgets(
    BuildContext context,
    AppRelease release,
    AppUpdateState updateState,
  ) {
    final l10n = context.l10n;
    final downloading = updateState.status == AppUpdateStatus.downloading;
    final downloaded =
        updateState.localApkPath != null &&
        updateState.status != AppUpdateStatus.downloading &&
        updateState.status != AppUpdateStatus.installing;

    return [
      _UpdateStatusRow(
        icon: downloaded ? Icons.check_circle_outline : Icons.inventory_2,
        text: _packageSummary(context, release),
      ),
      const SizedBox(height: 12),
      if (downloading) ...[
        LinearProgressIndicator(value: updateState.progress),
        const SizedBox(height: 8),
        Text(
          '${l10n.downloadProgress}: '
          '${_formatBytes(updateState.receivedBytes)} / '
          '${updateState.totalBytes == null ? '-' : _formatBytes(updateState.totalBytes!)}',
        ),
        const SizedBox(height: 12),
      ],
      if (!downloading && !downloaded) ...[
        FilledButton.icon(
          onPressed: () => unawaited(
            ref
                .read(appUpdateProvider.notifier)
                .downloadLatest(openInstallerWhenDone: true),
          ),
          icon: const Icon(Icons.system_update_alt),
          label: Text(l10n.downloadAndOpenInstaller),
        ),
      ],
      if (downloaded)
        FilledButton.icon(
          onPressed: () =>
              unawaited(ref.read(appUpdateProvider.notifier).openInstaller()),
          icon: const Icon(Icons.install_mobile),
          label: Text(l10n.openInstaller),
        ),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: () => _openUrl(release.htmlUrl),
        icon: const Icon(Icons.open_in_new),
        label: Text(l10n.goToDownload),
      ),
    ];
  }

  String _packageSummary(BuildContext context, AppRelease release) {
    final size = release.apkAsset.size;
    if (size == null) {
      return context.l10n.updatePackage;
    }
    return '${context.l10n.updatePackage} · ${_formatBytes(size)}';
  }

  String _updateErrorLabel(BuildContext context, String? code) {
    final l10n = context.l10n;
    return switch (code) {
      'noRelease' => l10n.noReleaseAvailable,
      'httpError' => l10n.updateCheckFailed,
      'networkError' => l10n.updateNetworkFailed,
      'timeout' => l10n.updateTimeout,
      'badResponse' => l10n.updateBadResponse,
      'fileSystemError' => l10n.updateFileSystemFailed,
      'checksumMismatch' => l10n.updateChecksumMismatch,
      'installPermissionRequired' => l10n.installPermissionRequired,
      'installerUnavailable' => l10n.installerUnavailable,
      'invalidApkPath' => l10n.invalidApkPath,
      'release_missing' => l10n.updateCheckFailed,
      _ => l10n.updateCheckFailed,
    };
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }
}

bool _isTestBuild(PackageInfo info) {
  return info.packageName.endsWith('.debug') ||
      info.version.toLowerCase().contains('debug');
}

class _UpdateStatusRow extends StatelessWidget {
  const _UpdateStatusRow({
    required this.icon,
    required this.text,
    this.isError = false,
  });

  final IconData icon;
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: isError ? colorScheme.error : null),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: isError ? TextStyle(color: colorScheme.error) : null,
          ),
        ),
      ],
    );
  }
}

class LocalDataManagementScreen extends ConsumerWidget {
  const LocalDataManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summaryState = ref.watch(localDataSummaryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.localDataManagement)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SettingsTile(
            icon: Icons.settings_backup_restore,
            title: l10n.localBackup,
            subtitle: l10n.localBackupSubtitle,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _LocalBackupScreen(),
              ),
            ),
          ),
          const SizedBox(height: AppLayout.groupGap),
          ...summaryState.when(
            data: (summary) => [
              _CardSection(
                title: l10n.localDataOverview,
                children: [
                  _DataCountTile(
                    icon: Icons.audio_file,
                    label: l10n.retainedAudioFiles,
                    count: summary.retainedAudioCount,
                  ),
                  _DataCountTile(
                    icon: Icons.notes,
                    label: l10n.rawTranscriptEntries,
                    count: summary.rawTranscriptCount,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: summary.retainedAudioCount == 0
                    ? null
                    : () => _deleteAllRetainedAudio(context, ref),
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.deleteAllRetainedAudio),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: summary.rawTranscriptCount == 0
                    ? null
                    : () => _clearAllRawContent(context, ref),
                icon: const Icon(Icons.notes),
                label: Text(l10n.clearAllRawTranscripts),
              ),
            ],
            error: (error, stackTrace) => [
              _PlaceholderCard(
                title: l10n.failed,
                text: error.toString(),
                icon: Icons.error_outline,
              ),
            ],
            loading: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAllRetainedAudio(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await _confirmDestructiveAction(
      context,
      title: context.l10n.deleteAllRetainedAudio,
      message: context.l10n.deleteAllRetainedAudioConfirm,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(qsoLogProvider.notifier).deleteAllRetainedAudio();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.localDataCleanupComplete)),
      );
    }
  }

  Future<void> _clearAllRawContent(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirmDestructiveAction(
      context,
      title: context.l10n.clearAllRawTranscripts,
      message: context.l10n.clearAllRawTranscriptsConfirm,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(qsoLogProvider.notifier).clearAllRawContent();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.localDataCleanupComplete)),
      );
    }
  }
}

class StationEquipmentScreen extends ConsumerStatefulWidget {
  const StationEquipmentScreen({super.key});

  @override
  ConsumerState<StationEquipmentScreen> createState() =>
      _StationEquipmentScreenState();
}

class _StationEquipmentScreenState
    extends ConsumerState<StationEquipmentScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final equipmentState = ref.watch(stationEquipmentProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.stationEquipment)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEquipmentDialog(),
        icon: const Icon(Icons.add),
        label: Text(l10n.addEquipment),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ...equipmentState.when(
            data: (equipment) => [
              if (equipment.isEmpty)
                _PlaceholderCard(
                  title: l10n.stationEquipment,
                  text: l10n.noEquipmentSaved,
                  icon: Icons.radio,
                ),
              for (int i = 0; i < equipment.length; i++) ...[
                _EquipmentTile(
                  equipment: equipment[i],
                  onEdit: () => _showEquipmentDialog(equipment: equipment[i]),
                  onDelete: () => _deleteEquipment(equipment[i]),
                ),
                const SizedBox(height: 8),
              ],
            ],
            error: (error, stackTrace) => [
              _PlaceholderCard(
                title: l10n.failed,
                text: error.toString(),
                icon: Icons.error_outline,
              ),
            ],
            loading: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }

  Future<void> _showEquipmentDialog({StationEquipment? equipment}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EquipmentFormScreen(equipment: equipment),
      ),
    );
    if (saved == true) {
      ref.invalidate(stationEquipmentProvider);
      if (mounted) {
        showTopNotice(context, context.l10n.equipmentSaved);
      }
    }
  }

  Future<void> _deleteEquipment(StationEquipment equipment) async {
    final l10n = context.l10n;
    final confirmed = await _confirmDestructiveAction(
      context,
      title: l10n.delete,
      message: equipment.name,
    );
    if (!confirmed || !mounted) return;
    try {
      final current = await ref.read(stationEquipmentProvider.future);
      if (!mounted) return;
      final index = current.indexWhere((e) => identical(e, equipment));
      if (index < 0) return;
      final updated = [...current]..removeAt(index);
      await ref.read(stationEquipmentProvider.notifier).save(updated);
    } catch (_) {
      if (mounted) showTopNotice(context, l10n.equipmentSaveFailed);
    }
  }
}

class EquipmentFormScreen extends ConsumerStatefulWidget {
  const EquipmentFormScreen({super.key, this.equipment});

  final StationEquipment? equipment;

  @override
  ConsumerState<EquipmentFormScreen> createState() =>
      _EquipmentFormScreenState();
}

final _decimalPower = RegExp(r'^(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)$');
final _powerUnit = RegExp(r'\s*[wW]$');
final _leadingPowerZeros = RegExp(r'^0+');
final _trailingPowerZeros = RegExp(r'0+$');

// Compare decimal text exactly so distinct presets never round to one value.
String? _parsePowerWatts(String value, {bool allowUnit = false}) {
  var number = value.trim();
  if (allowUnit) number = number.replaceFirst(_powerUnit, '');
  if (!_decimalPower.hasMatch(number)) return null;
  final parts = number.replaceAll(',', '.').split('.');
  final whole = parts.first.replaceFirst(_leadingPowerZeros, '');
  final fraction = parts.length == 2
      ? parts.last.replaceFirst(_trailingPowerZeros, '')
      : '';
  final integer = whole.isEmpty ? '0' : whole;
  return fraction.isEmpty ? integer : '$integer.$fraction';
}

String _powerOptionLabel(String value, {bool keepUnitTogether = false}) {
  final watts = _parsePowerWatts(value, allowUnit: true);
  if (watts == null) return value;
  final separator = keepUnitTogether ? '\u00a0' : ' ';
  return '$watts${separator}W';
}

class _EquipmentFormScreenState extends ConsumerState<EquipmentFormScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _antennaController;
  final _powerController = TextEditingController();
  final _powerFocus = FocusNode();
  late final List<String> _powerOptions;
  int? _editingPower;
  String? _powerError;
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final eq = widget.equipment;
    _nameController = TextEditingController(text: eq?.name ?? '');
    _antennaController = TextEditingController(text: eq?.antenna ?? '');
    _powerOptions = [...?eq?.powerOptions];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _antennaController.dispose();
    _powerController.dispose();
    _powerFocus.dispose();
    super.dispose();
  }

  bool _submitPower() {
    if (_saving) return false;
    final l10n = context.l10n;
    final index = _editingPower;
    final watts = _parsePowerWatts(_powerController.text);
    if (watts == null || watts == '0') {
      setState(() => _powerError = l10n.powerOptionInvalid);
      _powerFocus.requestFocus();
      return false;
    }
    final unchanged =
        index != null &&
        watts == _parsePowerWatts(_powerOptions[index], allowUnit: true);
    if (!unchanged &&
        _powerOptions.indexed.any(
          (entry) =>
              entry.$1 != index &&
              _parsePowerWatts(entry.$2, allowUnit: true) == watts,
        )) {
      setState(() => _powerError = l10n.powerOptionDuplicate);
      _powerFocus.requestFocus();
      return false;
    }
    setState(() {
      if (index == null) {
        _powerOptions.add('$watts W');
      } else if (!unchanged) {
        _powerOptions[index] = '$watts W';
      }
      _resetPowerInput();
    });
    return true;
  }

  void _resetPowerInput() {
    _editingPower = null;
    _powerError = null;
    _powerController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = _editingPower != null;
    final powerActionStyle = IconButton.styleFrom(
      minimumSize: const Size.square(AppLayout.controlHeight),
    );
    final powerField = TextField(
      controller: _powerController,
      focusNode: _powerFocus,
      enabled: !_saving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submitPower(),
      onChanged: (_) {
        if (_powerError != null) setState(() => _powerError = null);
      },
      decoration: InputDecoration(
        labelText: editing ? l10n.editPowerOption : l10n.powerOptionWatts,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        suffixText: 'W',
        errorText: _powerError,
        errorMaxLines: 3,
      ),
    );
    final submitPower = OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, AppLayout.controlHeight),
      ),
      onPressed: _saving ? null : _submitPower,
      child: Text(editing ? l10n.savePowerOption : l10n.addPowerOption),
    );

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.equipment == null ? l10n.addEquipment : l10n.editEquipment,
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppLayout.gutter,
            AppLayout.groupGap,
            AppLayout.gutter,
            AppLayout.sectionGap,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppLayout.groupGap,
                children: [
                  TextField(
                    controller: _nameController,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                    decoration: InputDecoration(
                      labelText: l10n.equipmentName,
                      hintText: l10n.equipmentNameHint,
                      prefixIcon: const Icon(Icons.radio),
                      errorText: _nameError,
                      errorMaxLines: 3,
                    ),
                  ),
                  TextField(
                    controller: _antennaController,
                    enabled: !_saving,
                    decoration: InputDecoration(
                      labelText: l10n.antennaName,
                      hintText: l10n.antennaNameHint,
                      prefixIcon: const Icon(Icons.cell_tower),
                    ),
                  ),
                  Text(
                    l10n.powerOptions,
                    style: Theme.of(context).textTheme.appSectionTitle,
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      if (constraints.maxWidth / scale < 330) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: AppLayout.smallGap,
                          children: [powerField, submitPower],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppLayout.smallGap,
                        children: [
                          Expanded(child: powerField),
                          submitPower,
                        ],
                      );
                    },
                  ),
                  if (editing)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(_resetPowerInput),
                        child: Text(l10n.cancelPowerEdit),
                      ),
                    ),
                  if (_powerOptions.isNotEmpty)
                    Card(
                      child: Column(
                        children: [
                          for (final (index, label)
                              in _powerOptions
                                  .map(_powerOptionLabel)
                                  .indexed) ...[
                            if (index > 0) const Divider(height: 1),
                            ListTile(
                              selected: index == _editingPower,
                              title: Text(label.trim().isEmpty ? '—' : label),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    style: powerActionStyle,
                                    tooltip: l10n.editPowerOptionValue(label),
                                    onPressed: _saving
                                        ? null
                                        : () => _editPower(index),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    style: powerActionStyle,
                                    tooltip: l10n.deletePowerOptionValue(label),
                                    onPressed: _saving
                                        ? null
                                        : () => _deletePower(index),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: AppLayout.smallGap),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          0,
                          AppLayout.primaryActionHeight,
                        ),
                      ),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save),
                      label: Text(
                        _saving ? l10n.processing : l10n.confirmAndSave,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _editPower(int index) {
    if (index == _editingPower) {
      _powerFocus.requestFocus();
      return;
    }
    if ((_powerController.text.trim().isNotEmpty || _editingPower != null) &&
        !_submitPower()) {
      return;
    }
    setState(() {
      _editingPower = index;
      _powerError = null;
      final watts =
          _parsePowerWatts(_powerOptions[index], allowUnit: true) ?? '';
      _powerController.value = TextEditingValue(
        text: watts,
        selection: TextSelection(baseOffset: 0, extentOffset: watts.length),
      );
    });
    _powerFocus.requestFocus();
  }

  void _deletePower(int index) {
    setState(() {
      _powerOptions.removeAt(index);
      final editing = _editingPower;
      if (editing == index) {
        _resetPowerInput();
      } else if (editing != null && editing > index) {
        _editingPower = editing - 1;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.equipmentNameRequired);
      return;
    }
    if ((_powerController.text.trim().isNotEmpty || _editingPower != null) &&
        !_submitPower()) {
      return;
    }
    setState(() => _saving = true);
    try {
      final current = await ref.read(stationEquipmentProvider.future);
      if (!mounted) return;
      final original = widget.equipment;
      final index = current.indexWhere((e) => e.name == original?.name);
      if (original != null && index < 0) {
        throw StateError('equipment_not_found');
      }
      if (current.indexed.any(
        (entry) => entry.$1 != index && entry.$2.name == name,
      )) {
        setState(() => _nameError = l10n.equipmentNameDuplicate);
        return;
      }
      final equipment = StationEquipment(
        name: name,
        antenna: _antennaController.text.trim(),
        powerOptions: List.unmodifiable(_powerOptions),
      );
      final updated = [...current];
      if (index < 0) {
        updated.add(equipment);
      } else {
        updated[index] = equipment;
      }
      await ref.read(stationEquipmentProvider.notifier).save(updated);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) showTopNotice(context, l10n.equipmentSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _EquipmentTile extends StatelessWidget {
  const _EquipmentTile({
    required this.equipment,
    required this.onEdit,
    required this.onDelete,
  });

  final StationEquipment equipment;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final powerText = equipment.powerOptions.isEmpty
        ? '-'
        : equipment.powerOptions
              .map((value) => _powerOptionLabel(value, keepUnitTogether: true))
              .join(', ');
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      leading: const Icon(Icons.radio),
      title: Text(equipment.name),
      subtitle: Text(
        [
          '${l10n.antennaName}: ${equipment.antenna.isEmpty ? "-" : equipment.antenna}',
          '${l10n.powerOptions}: $powerText',
        ].join('\n'),
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.editEquipment,
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: l10n.delete,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

class CallsignSettingsScreen extends ConsumerStatefulWidget {
  const CallsignSettingsScreen({super.key});

  @override
  ConsumerState<CallsignSettingsScreen> createState() =>
      _CallsignSettingsScreenState();
}

class _CallsignSettingsScreenState
    extends ConsumerState<CallsignSettingsScreen> {
  late final TextEditingController _callsignController;
  late final TextEditingController _qthController;

  @override
  void initState() {
    super.initState();
    _callsignController = TextEditingController(
      text: ref.read(callsignProvider),
    );
    _qthController = TextEditingController(text: ref.read(qthProvider));
  }

  @override
  void dispose() {
    _callsignController.dispose();
    _qthController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.callsignSetup)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _callsignController,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: l10n.yourCallsign,
              hintText: l10n.yourCallsignHint,
              prefixIcon: const Icon(Icons.badge),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _qthController,
            decoration: InputDecoration(
              labelText: l10n.yourQth,
              hintText: l10n.yourQthHint,
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  void _save() {
    ref
        .read(appSettingsProvider.notifier)
        .setCallsign(_callsignController.text.trim());
    ref.read(appSettingsProvider.notifier).setQth(_qthController.text.trim());
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.equipmentSaved)));
  }
}

class LanguageSettingsScreen extends ConsumerWidget {
  const LanguageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final localeMode = ref.watch(localeModeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.language)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ChoiceCard<AppLocaleMode>(
            value: AppLocaleMode.system,
            groupValue: localeMode,
            title: l10n.followSystem,
            subtitle: l10n.followSystemDesc,
            icon: Icons.language,
            onSelected: (value) =>
                ref.read(appSettingsProvider.notifier).setLocaleMode(value),
          ),
          _ChoiceCard<AppLocaleMode>(
            value: AppLocaleMode.zh,
            groupValue: localeMode,
            title: l10n.simplifiedChinese,
            subtitle: l10n.simplifiedChineseDesc,
            icon: Icons.translate,
            onSelected: (value) =>
                ref.read(appSettingsProvider.notifier).setLocaleMode(value),
          ),
          _ChoiceCard<AppLocaleMode>(
            value: AppLocaleMode.en,
            groupValue: localeMode,
            title: l10n.english,
            subtitle: l10n.englishDesc,
            icon: Icons.translate,
            onSelected: (value) =>
                ref.read(appSettingsProvider.notifier).setLocaleMode(value),
          ),
        ],
      ),
    );
  }
}

class TranscriptionSettingsScreen extends ConsumerWidget {
  const TranscriptionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final failureHandling = ref.watch(failureHandlingProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.failureHandling)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ChoiceCard<FailureHandling>(
            value: FailureHandling.alert,
            groupValue: failureHandling,
            title: l10n.showErrors,
            subtitle: l10n.showErrorsDesc,
            icon: Icons.warning_amber,
            onSelected: (value) => ref
                .read(appSettingsProvider.notifier)
                .setFailureHandling(value),
          ),
          _ChoiceCard<FailureHandling>(
            value: FailureHandling.silent,
            groupValue: failureHandling,
            title: l10n.degradeSilently,
            subtitle: l10n.degradeSilentlyDesc,
            icon: Icons.visibility_off,
            onSelected: (value) => ref
                .read(appSettingsProvider.notifier)
                .setFailureHandling(value),
          ),
        ],
      ),
    );
  }
}

class AudioRetentionSettingsScreen extends ConsumerWidget {
  const AudioRetentionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final audioRetention = ref.watch(audioRetentionPolicyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.audioRetention)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<AudioRetentionPolicy>(
            initialValue: audioRetention,
            decoration: InputDecoration(labelText: l10n.audioRetention),
            items: [
              DropdownMenuItem(
                value: AudioRetentionPolicy.keep,
                child: Text(l10n.keepAudio),
              ),
              DropdownMenuItem(
                value: AudioRetentionPolicy.deleteAfterRecognition,
                child: Text(l10n.deleteAudioAfterRecognition),
              ),
              DropdownMenuItem(
                value: AudioRetentionPolicy.deleteAfterConfirmation,
                child: Text(l10n.deleteAudioAfterConfirmation),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(appSettingsProvider.notifier)
                    .setAudioRetentionPolicy(value);
              }
            },
          ),
        ],
      ),
    );
  }
}

class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() => _packageInfo = info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final osc = Theme.of(context).extension<OscilloscopeColors>()!;
    final version = _packageInfo == null
        ? '-'
        : packageVersionForDisplay(
            _packageInfo!.version,
            _packageInfo!.buildNumber,
            development: _isTestBuild(_packageInfo!),
          );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                Icon(Icons.radio, size: 48, color: osc.phosphor),
                const SizedBox(height: 12),
                Text(
                  l10n.appTitle,
                  style: Theme.of(context).textTheme.appSectionTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.aboutAppVersion(version),
                  style: Theme.of(context).textTheme.appSupporting,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: osc.phosphor.withAlpha(20),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: osc.phosphor.withAlpha(100)),
                  ),
                  child: Text(
                    '${l10n.authorCallsign} · BH8HGF',
                    style: Theme.of(context)
                        .textTheme
                        .appControlLabel
                        .appMonospace
                        .copyWith(color: osc.phosphor, letterSpacing: 0.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ExpansionTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.privacyPolicy),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.privacyPolicyBody),
              ),
            ],
          ),
          ExpansionTile(
            leading: const Icon(Icons.code),
            title: Text(l10n.openSourceCredits),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.openSourceCreditsBody),
              ),
            ],
          ),
          ExpansionTile(
            leading: const Icon(Icons.link),
            title: Text(l10n.relatedLinks),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.relatedLinksBody),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _openManualQso(BuildContext context) async {
  const blank = QsoField(value: '', confidence: 0.2);
  await Navigator.of(context).push<LogStatus>(
    MaterialPageRoute(
      builder: (_) => QsoReviewScreen(
        draft: QsoDraft(
          callsign: blank,
          dateTime: QsoField(value: DateTime.now(), reviewed: true),
          band: blank,
          frequency: blank,
          mode: blank,
          sentRst: blank,
          receivedRst: blank,
          status: LogStatus.needsReview,
          manualEntry: true,
        ),
      ),
    ),
  );
}

Future<void> _openPractice(BuildContext context) async {
  const blank = QsoField(value: '', confidence: 0.2);
  final result = await Navigator.of(context).push<LogStatus>(
    MaterialPageRoute(
      builder: (_) => QsoReviewScreen(
        practice: true,
        draft: QsoDraft(
          callsign: const QsoField(value: 'W1AW', confidence: 0.5),
          dateTime: QsoField(value: DateTime.now(), reviewed: true),
          band: const QsoField(value: '20m'),
          frequency: const QsoField(value: '14.250'),
          mode: const QsoField(value: 'USB'),
          sentRst: blank,
          receivedRst: blank,
          status: LogStatus.needsReview,
          manualEntry: true,
        ),
      ),
    ),
  );
  if (context.mounted && result == LogStatus.confirmed) {
    showTopNotice(context, context.l10n.stationPracticeDone);
  }
}

class QsoReviewScreen extends ConsumerStatefulWidget {
  const QsoReviewScreen({
    super.key,
    required this.draft,
    this.importJobId,
    this.recordInSession = false,
    this.isQuickRecap = false,
    this.practice = false,
  });

  final QsoDraft draft;
  final bool isQuickRecap;
  final String? importJobId;
  final bool recordInSession;
  final bool practice;

  @override
  ConsumerState<QsoReviewScreen> createState() => _QsoReviewScreenState();
}

class _QsoReviewScreenState extends ConsumerState<QsoReviewScreen> {
  LogStatus get status => _baseDraft.status;
  late QsoDraft _baseDraft;
  QsoMapDetails? _editedMapDetails;
  SatelliteContact? _editedSatellite;
  SatelliteContact? get _satellite => _editedSatellite ?? _baseDraft.satellite;
  String? _contestSentInput;
  String? _contestReceivedInput;
  bool get _invalidContestSerial =>
      [_contestSentInput, _contestReceivedInput].any(
        (value) =>
            value != null &&
            value.isNotEmpty &&
            parseContestSerial(value) == null,
      );
  String? _fieldReferenceInput;
  String? _fieldReferenceError;
  int _fieldReferenceVersion = 0;
  final Set<QsoFieldKey> _editedFields = {};
  final Set<QsoFieldKey> _reviewedFields = {};
  late final TextEditingController _callsignController;
  late final TextEditingController _frequencyController;
  late final TextEditingController _sentRstController;
  late final TextEditingController _receivedRstController;
  late final TextEditingController _nameController;
  late final TextEditingController _qthController;
  late final TextEditingController _rigController;
  late final TextEditingController _antennaController;
  late final TextEditingController _powerController;
  String? _powerPresetValue;
  late final TextEditingController _notesController;
  StationEquipment? _selectedEquipment;
  late DateTime? _dateTime;
  late String? _band;
  late String? _mode;
  bool _bandSuggested = false;
  String? _frequencyError;
  late String? _audioPath;
  late bool _originalAudioDeleted;
  late String? _rawTranscript;
  late List<TranscriptSegment> _transcriptSegments;
  bool _isAudioPlaying = false;
  String? _audioPlaybackError;
  bool _retrying = false;
  bool _saving = false;
  bool _confirmingExit = false;
  String? _saveError;
  late final Future<void> Function() _stopAudioPlayback;

  @override
  void initState() {
    super.initState();
    _stopAudioPlayback = ref.read(audioPlaybackServiceProvider).stop;
    final draft = widget.draft;
    _baseDraft = draft;
    _callsignController = TextEditingController(text: draft.callsign.value);
    _frequencyController = TextEditingController(text: draft.frequency.value);
    _sentRstController = TextEditingController(text: draft.sentRst.value);
    _receivedRstController = TextEditingController(
      text: draft.receivedRst.value,
    );
    _nameController = TextEditingController(text: draft.name?.value ?? '');
    _qthController = TextEditingController(text: draft.qth?.value ?? '');
    _rigController = TextEditingController(text: draft.rig?.value ?? '');
    _antennaController = TextEditingController(
      text: draft.antenna?.value ?? '',
    );
    _powerController = TextEditingController(text: draft.power?.value ?? '');
    _notesController = TextEditingController(text: draft.notes?.value ?? '');
    _dateTime = draft.dateTime.value;
    _band = draft.band.value.trim().isEmpty ? null : draft.band.value.trim();
    _bandSuggested =
        draft.manualEntry &&
        draft.id == null &&
        draft.stationSessionId != null &&
        _band != null;
    _mode = draft.mode.value.trim().isEmpty ? null : draft.mode.value.trim();
    _audioPath = draft.audioPath;
    _originalAudioDeleted = draft.originalAudioDeleted;
    _rawTranscript = draft.rawTranscript;
    _transcriptSegments = draft.transcriptSegments;
    if (draft.id != null && draft.recordingStatus == RecordingStatus.pending) {
      ref.listenManual(qsoLogProvider, (_, next) {
        if (_saving || _retrying) return;
        _applyLocalResult(
          next.value?.where((row) => row.id == draft.id).firstOrNull,
        );
      }, fireImmediately: true);
    }
  }

  void _applyLocalResult(QsoDraft? current) {
    if (current == null ||
        _baseDraft.recordingStatus != RecordingStatus.pending ||
        current.updatedAt == _baseDraft.updatedAt ||
        current.audioPath != _audioPath ||
        current.status != _baseDraft.status ||
        (!current.locallyTranscribed &&
            !(current.recordingStatus == RecordingStatus.failed &&
                ref.read(transcriptionModeProvider).keepsAudioOnDevice))) {
      return;
    }
    final merged = mergeStructuredFields(_buildDraft(), current);
    setState(() {
      _baseDraft = merged.copyWith(
        updatedAt: current.updatedAt,
        locallyTranscribed: current.locallyTranscribed,
        recordingStatus: current.recordingStatus,
        clearRecordingStatus: current.recordingStatus == null,
        rawTranscript: current.rawTranscript,
        transcriptSegments: current.transcriptSegments,
        errorMessage: current.errorMessage,
      );
      _rawTranscript = current.rawTranscript;
      _transcriptSegments = current.transcriptSegments;
      for (final (key, field, controller) in [
        (QsoFieldKey.callsign, merged.callsign, _callsignController),
        (QsoFieldKey.qth, merged.qth, _qthController),
        (QsoFieldKey.rig, merged.rig, _rigController),
        (QsoFieldKey.antenna, merged.antenna, _antennaController),
        (QsoFieldKey.sentRst, merged.sentRst, _sentRstController),
        (QsoFieldKey.receivedRst, merged.receivedRst, _receivedRstController),
      ]) {
        if (!_editedFields.contains(key) && !_reviewedFields.contains(key)) {
          controller.text = field?.value ?? '';
        }
      }
    });
  }

  @override
  void dispose() {
    _callsignController.dispose();
    _frequencyController.dispose();
    _sentRstController.dispose();
    _receivedRstController.dispose();
    _nameController.dispose();
    _qthController.dispose();
    _rigController.dispose();
    _antennaController.dispose();
    _powerController.dispose();
    _notesController.dispose();
    unawaited(_stopAudioPlayback());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final qsoId = _baseDraft.id;
    final current = _buildDraft();
    final exchange = current.contestExchange;
    final contest = exchange == null
        ? null
        : ref
              .watch(stationSessionsProvider)
              .value
              ?.where((station) => station.id == current.stationSessionId)
              .firstOrNull
              ?.parameters
              .contest;
    final contestIssues = contest == null
        ? const <CabrilloIssue>[]
        : wpxIssues(current, contest);
    final busy = _saving || _retrying;
    final local =
        _baseDraft.vrn76Audio ||
        ref.watch(transcriptionModeProvider).keepsAudioOnDevice;
    final localImportError =
        widget.importJobId != null &&
        _baseDraft.errorMessage?.startsWith('local_asr_') == true;
    final pending =
        _baseDraft.recordingStatus == RecordingStatus.pending ||
        _baseDraft.recordingStatus == RecordingStatus.failed;
    final canProcessAudio =
        exchange == null &&
        qsoId != null &&
        _audioPath != null &&
        _baseDraft.recordingRange == null &&
        (pending ||
            (local &&
                _baseDraft.recordingStatus == null &&
                !(_rawTranscript?.trim().isNotEmpty ?? false)));
    final hasUnsavedEdits =
        _editedFields.isNotEmpty ||
        _reviewedFields.isNotEmpty ||
        _contestSentInput != null ||
        _contestReceivedInput != null ||
        _editedMapDetails != null ||
        _editedSatellite != null ||
        _fieldReferenceError != null;
    final frequencyError = _satellite == null
        ? _frequencyErrorText(_frequencyController.text, l10n)
        : null;
    final callsignError = _manualCallsignError(l10n);
    final canConfirm =
        current.hasRequiredFields &&
        !current.hasUnreviewedFields &&
        frequencyError == null &&
        callsignError == null &&
        _fieldReferenceError == null &&
        !_invalidContestSerial &&
        (exchange == null || (contest != null && contestIssues.isEmpty));
    final uploadHasEligibleStatus =
        status == LogStatus.confirmed || status == LogStatus.exported;
    final fmo = _baseDraft.isFmo;
    final bandOrFrequencyMissing =
        !fmo && _band == null && _frequencyController.text.trim().isEmpty;
    final qrzUploadState = qsoId == null || fmo || !uploadHasEligibleStatus
        ? null
        : ref.watch(qrzUploadProvider(qsoId));

    final form = IgnorePointer(
      ignoring: busy,
      child: ListView(
        padding: const EdgeInsets.all(AppLayout.gutter),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusChip(status: status),
              if (_baseDraft.vrn76Audio) Text(l10n.vrn76Source),
              if (widget.practice) ...[
                Text(l10n.stationPracticeDetail),
                Text(l10n.stationPracticeHint),
              ],
              if (_baseDraft.recordedAt case final time?)
                Text(_formatDateTime(time.toLocal())),
              if (_baseDraft.stationLocation?.isNotEmpty == true)
                Text('${l10n.stationLocation} ${_baseDraft.stationLocation}'),
              if (contest != null)
                Text('${contest.year} CQ WPX SSB · ${contest.callsign}'),
              if (_baseDraft.recordingStatus == RecordingStatus.queued ||
                  _baseDraft.recordingStatus == RecordingStatus.processingCloud)
                Text(l10n.stationQueued),
              if (_baseDraft.recordingInterrupted)
                Text(
                  _audioPath == null
                      ? l10n.interruptedNoAudio
                      : l10n.interruptedRecording,
                ),
              if (_baseDraft.recordingInterrupted &&
                  !uploadHasEligibleStatus &&
                  _baseDraft.recordingRange == null &&
                  qsoId != null)
                TextButton(
                  onPressed: busy ? null : _discardInterruptedRecording,
                  child: Text(l10n.discardInterruptedRecording),
                ),
              if (_audioPath != null && !_baseDraft.isFmo)
                TextButton.icon(
                  onPressed: busy ? null : _toggleAudioPlayback,
                  icon: Icon(_isAudioPlaying ? Icons.stop : Icons.play_arrow),
                  label: Text(
                    _isAudioPlaying ? l10n.stopAudio : l10n.playAudio,
                  ),
                ),
              if (_audioPlaybackError != null) Text(_audioPlaybackError!),
              if (!widget.isQuickRecap &&
                  !widget.practice &&
                  widget.importJobId == null &&
                  canReviewRecording(current))
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _reviewRecordingSegments(!hasUnsavedEdits),
                  icon: const Icon(Icons.call_split),
                  label: Text(l10n.segmentReviewTitle),
                ),
              if (!widget.isQuickRecap &&
                  !widget.practice &&
                  !_baseDraft.isFmo &&
                  !uploadHasEligibleStatus &&
                  widget.importJobId == null &&
                  !const {
                    RecordingStatus.capturing,
                    RecordingStatus.queued,
                    RecordingStatus.processingCloud,
                    RecordingStatus.finishingRealtime,
                  }.contains(_baseDraft.recordingStatus) &&
                  (_rawTranscript?.trim().isNotEmpty ?? false))
                OutlinedButton.icon(
                  onPressed: busy ? null : _recapFromTranscript,
                  icon: const Icon(Icons.edit_note),
                  label: Text(l10n.quickRecapFromTranscript),
                ),
              if (pending && exchange == null)
                Text(
                  _baseDraft.recordingStatus == RecordingStatus.failed
                      ? local
                            ? _errorLabel(
                                context,
                                _baseDraft.errorMessage ?? 'local_asr_failed',
                              )
                            : l10n.recordingProcessingFailed
                      : local
                      ? l10n.localAsrPending
                      : l10n.recordingPending,
                ),
              if (canProcessAudio) ...[
                OutlinedButton.icon(
                  onPressed: busy || hasUnsavedEdits
                      ? null
                      : () => _processSavedRecording(local),
                  icon: const Icon(Icons.transcribe),
                  label: Text(
                    _retrying
                        ? l10n.retrying
                        : local
                        ? l10n.localAsrProcess
                        : l10n.processRecording,
                  ),
                ),
                if (hasUnsavedEdits) Text(l10n.saveBeforeProcessing),
              ],
              if (widget.importJobId != null && _baseDraft.errorMessage == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppLayout.smallGap),
                  child: Text(l10n.importDraftPrepared),
                ),
              if (!widget.practice && !canConfirm && !uploadHasEligibleStatus)
                Padding(
                  padding: const EdgeInsets.only(top: AppLayout.smallGap),
                  child: Text(
                    exchange != null
                        ? l10n.contestFixFields
                        : current.satellite != null
                        ? l10n.satelliteRequirements
                        : _baseDraft.manualEntry
                        ? l10n.manualRequiredFields
                        : l10n.qsoConfirmRequirements,
                  ),
                ),
            ],
          ),
          if (!fmo &&
              (current.mapDetails.fieldProgram != null ||
                  current.mapDetails.hasPota ||
                  current.mapDetails.hasSota ||
                  current.mapDetails.activationNumber != null)) ...[
            const SizedBox(height: AppLayout.groupGap),
            _CardSection(
              title: l10n.fieldQsoActivity,
              children: [
                if (_fieldActivitySummary(l10n, current.mapDetails)
                    case final summary when summary.isNotEmpty)
                  Text(summary),
                if (current.mapDetails.fieldProgram case final program?)
                  _FieldReferenceInput(
                    key: ValueKey(_fieldReferenceVersion),
                    program: program,
                    initial:
                        _fieldReferenceInput ??
                        (program == FieldProgram.pota
                            ? current.mapDetails.contactPota
                            : current.mapDetails.contactSota) ??
                        '',
                    own: false,
                    error: _fieldReferenceError,
                    onChanged: (value) => _editContactReference(program, value),
                  ),
                _activityEditButton(current.mapDetails),
              ],
            ),
          ],
          // 失败状态：错误卡片 + 重试按钮
          if (status == LogStatus.failed) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.failed,
                          style: Theme.of(context).textTheme.appCompactTitle
                              .copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                        ),
                      ],
                    ),
                    if (_baseDraft.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.importJobId != null && !localImportError
                            ? l10n.importManualReview
                            : _errorLabel(context, _baseDraft.errorMessage!),
                        style: Theme.of(context).textTheme.appSupporting
                            .copyWith(
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                            ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: busy || _audioPath == null
                          ? null
                          : _retryFinishQso,
                      icon: _retrying
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                      label: Text(
                        _retrying
                            ? l10n.retrying
                            : localImportError
                            ? l10n.localAsrProcess
                            : l10n.retry,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (status != LogStatus.failed &&
              _baseDraft.errorMessage != null &&
              !(local &&
                  _baseDraft.recordingStatus == RecordingStatus.failed)) ...[
            const SizedBox(height: 12),
            _PlaceholderCard(
              title: l10n.needsReview,
              text: widget.importJobId != null
                  ? l10n.importManualReview
                  : _errorLabel(context, _baseDraft.errorMessage!),
              icon: Icons.info_outline,
            ),
          ],
          if (qrzUploadState != null) ...[
            const SizedBox(height: 16),
            _CardSection(
              title: l10n.logbookUploads,
              children: [
                qrzUploadState.when(
                  skipLoadingOnRefresh: false,
                  data: (entry) {
                    final block =
                        qrzSyncBlock(entry?.status) ?? qrzFieldBlock(current);
                    return _LogbookUploadRow(
                      title: 'QRZ',
                      status: entry?.status,
                      detail: entry == null
                          ? null
                          : qrzSyncTimeLabel(l10n, entry),
                      enabled: !busy && block == null && !hasUnsavedEdits,
                      disabledReason: block != null
                          ? qrzBlockLabel(
                              l10n,
                              block,
                              imported: current.adifDetails != null,
                            )
                          : hasUnsavedEdits
                          ? l10n.qrzBatchSaveEdits
                          : null,
                      onUpload: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              QrzBatchScreen(ids: [qsoId!], single: true),
                        ),
                      ),
                    );
                  },
                  error: (_, _) => _UpdateStatusRow(
                    icon: Icons.error_outline,
                    text: l10n.qrzBatchLoadError,
                    isError: true,
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          _CardSection(
            title: l10n.contactInfo,
            children: [
              if (fmo)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.radio_outlined),
                  title: Text(l10n.fmoRelay),
                  subtitle: Text(
                    _baseDraft.fmoRelayName ?? _baseDraft.fmoRelayUid!,
                  ),
                ),
              _ReviewField(
                label: l10n.callsign,
                errorText: callsignError,
                controller: _callsignController,
                requiredField: true,
                needsReview: _needsStringReview(
                  QsoFieldKey.callsign,
                  _baseDraft.callsign,
                  requiredMissing: _callsignController.text.trim().isEmpty,
                ),
                sourceText: _baseDraft.callsign.sourceText,
                onReviewed: () => _markFieldReviewed(QsoFieldKey.callsign),
                onChanged: (_) => _markFieldEdited(QsoFieldKey.callsign),
              ),
              if (_canPickCallsign)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _reviewCallsignEvidence(contest?.callsign),
                    icon: const Icon(Icons.hearing),
                    label: Text(l10n.callsignReviewTitle),
                  ),
                ),
              if (exchange != null) ...[
                _ContestDuplicates(current),
                _contestExchangeFields(),
                if (_baseDraft.id == null) Text(l10n.contestSuggestedSerial),
                if (contestIssues.isNotEmpty)
                  Text(
                    contestIssues
                        .map((issue) => _contestIssueText(l10n, issue))
                        .join(' · '),
                  ),
              ],
              ValueListenableBuilder(
                valueListenable: _callsignController,
                builder: (context, value, _) {
                  final call = value.text.trim().toUpperCase();
                  if (call.isEmpty) return const SizedBox.shrink();
                  return Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => _CallsignHistoryScreen(
                            callsign: call,
                            excludeId: _baseDraft.id,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.history),
                      label: Text(l10n.callsignHistory),
                    ),
                  );
                },
              ),
              _FieldReviewFrame(
                needsReview: _needsDateTimeReview(
                  requiredMissing: _dateTime == null,
                ),
                sourceText: _baseDraft.dateTime.sourceText,
                onReviewed: _dateTime == null
                    ? null
                    : () => _markFieldReviewed(QsoFieldKey.dateTime),
                child: InkWell(
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate:
                          (exchange == null
                              ? _dateTime
                              : _dateTime?.toLocal()) ??
                          DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (date == null || !mounted) return;
                    if (!context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(
                        (exchange == null ? _dateTime : _dateTime?.toLocal()) ??
                            DateTime.now(),
                      ),
                    );
                    if (!mounted || time == null) return;
                    setState(() {
                      _editedFields.add(QsoFieldKey.dateTime);
                      _dateTime = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time.hour,
                        time.minute,
                      );
                    });
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.dateTime,
                      suffixIcon: const Icon(Icons.event, size: 18),
                    ),
                    child: Text(
                      _dateTime == null
                          ? l10n.reviewChooseDateTime
                          : exchange == null
                          ? _formatDateTime(_dateTime!)
                          : '${_formatDateTime(_dateTime!.toLocal())}\n${_formatDateTime(_dateTime!.toUtc())} UTC',
                    ),
                  ),
                ),
              ),
              if (!fmo &&
                  !widget.practice &&
                  exchange == null &&
                  (_satellite != null ||
                      (_baseDraft.stationSessionId == null &&
                          current.mapDetails.fieldProgram == null &&
                          !current.mapDetails.hasPota &&
                          !current.mapDetails.hasSota))) ...[
                if (_satellite case final satellite?)
                  for (final line in _satelliteLabels(l10n, satellite))
                    Text(line),
                const SizedBox(height: AppLayout.smallGap),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.satellite_alt_outlined),
                    label: Text(l10n.satelliteQso),
                    onPressed: _editSatellite,
                  ),
                ),
                const SizedBox(height: AppLayout.groupGap),
              ],
              if (fmo)
                ExpansionTile(
                  key: const PageStorageKey('fmo-optional-radio-fields'),
                  title: Text(l10n.fmoRadioFields),
                  initiallyExpanded:
                      _baseDraft.band.needsReview && _band != null ||
                      _baseDraft.frequency.needsReview &&
                          _frequencyController.text.isNotEmpty ||
                      _baseDraft.mode.needsReview && _mode != null ||
                      _baseDraft.sentRst.needsReview &&
                          _sentRstController.text.isNotEmpty ||
                      _baseDraft.receivedRst.needsReview &&
                          _receivedRstController.text.isNotEmpty,
                  tilePadding: EdgeInsets.zero,
                  children: _radioFields(context, fmo, bandOrFrequencyMissing),
                )
              else
                ..._radioFields(context, fmo, bandOrFrequencyMissing),
            ],
          ),
          const SizedBox(height: 16),
          _CardSection(
            title: l10n.operatorInfo,
            children: [
              _TwoColumnFields(
                left: _ReviewField(
                  label: l10n.name,
                  controller: _nameController,
                  needsReview:
                      _baseDraft.name != null &&
                      _needsStringReview(QsoFieldKey.name, _baseDraft.name!),
                  sourceText: _baseDraft.name?.sourceText,
                  onReviewed: () => _markFieldReviewed(QsoFieldKey.name),
                  onChanged: (_) => _markFieldEdited(QsoFieldKey.name),
                ),
                right: _ReviewField(
                  label: l10n.qth,
                  controller: _qthController,
                  needsReview:
                      _baseDraft.qth != null &&
                      _needsStringReview(QsoFieldKey.qth, _baseDraft.qth!),
                  sourceText: _baseDraft.qth?.sourceText,
                  onReviewed: () => _markFieldReviewed(QsoFieldKey.qth),
                  onChanged: (_) => _markFieldEdited(QsoFieldKey.qth),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final details = await showDialog<QsoMapDetails>(
                            context: context,
                            builder: (_) => _MapDetailsDialog(
                              details: current.mapDetails,
                              stationLocation: current.stationLocation,
                            ),
                          );
                          if (mounted && details != null) {
                            setState(() => _editedMapDetails = details);
                          }
                        },
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(l10n.qsoMapLogFields),
                ),
              ),
              if (!fmo &&
                  !widget.practice &&
                  _satellite == null &&
                  current.mapDetails.fieldProgram == null &&
                  !current.mapDetails.hasPota &&
                  !current.mapDetails.hasSota &&
                  current.mapDetails.activationNumber == null)
                _activityEditButton(current.mapDetails),
            ],
          ),
          const SizedBox(height: 16),
          _CardSection(
            title: l10n.stationInfo,
            children: [
              _ReviewField(
                label: l10n.rig,
                controller: _rigController,
                needsReview:
                    _baseDraft.rig != null &&
                    _needsStringReview(QsoFieldKey.rig, _baseDraft.rig!),
                sourceText: _baseDraft.rig?.sourceText,
                onReviewed: () => _markFieldReviewed(QsoFieldKey.rig),
                onChanged: (_) => _markFieldEdited(QsoFieldKey.rig),
              ),
              _EquipmentSelector(
                selectedEquipment: _selectedEquipment,
                onSelected: (equipment) {
                  setState(() {
                    _selectedEquipment = equipment;
                    if (equipment != null) {
                      _editedFields.addAll(const {
                        QsoFieldKey.rig,
                        QsoFieldKey.antenna,
                        QsoFieldKey.power,
                      });
                      _rigController.text = equipment.name;
                      _antennaController.text = equipment.antenna;
                      if (equipment.powerOptions.isNotEmpty) {
                        _setPowerField(
                          equipment.powerOptions.first,
                          preset: true,
                        );
                      }
                    }
                  });
                },
              ),
              const SizedBox(height: 12),
              _FieldReviewFrame(
                needsReview:
                    _baseDraft.antenna != null &&
                    _needsStringReview(
                      QsoFieldKey.antenna,
                      _baseDraft.antenna!,
                    ),
                sourceText: _baseDraft.antenna?.sourceText,
                onReviewed: () => _markFieldReviewed(QsoFieldKey.antenna),
                child: _AntennaDropdown(
                  controller: _antennaController,
                  onChanged: (_) => _markFieldEdited(QsoFieldKey.antenna),
                ),
              ),
              _FieldReviewFrame(
                needsReview:
                    _baseDraft.power != null &&
                    _needsStringReview(QsoFieldKey.power, _baseDraft.power!),
                sourceText: _baseDraft.power?.sourceText,
                onReviewed: () => _markFieldReviewed(QsoFieldKey.power),
                child: _PowerDropdown(
                  controller: _powerController,
                  powerOptions: _selectedEquipment?.powerOptions ?? const [],
                  onSelected: (value) {
                    _setPowerField(value, preset: true);
                    _markFieldEdited(QsoFieldKey.power);
                  },
                  onChanged: (_) {
                    _powerPresetValue = null;
                    _markFieldEdited(QsoFieldKey.power);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _CardSection(
            title: l10n.notesSection,
            children: [
              _ReviewField(
                label: l10n.notes,
                controller: _notesController,
                maxLines: 3,
                needsReview:
                    _baseDraft.notes != null &&
                    _needsStringReview(QsoFieldKey.notes, _baseDraft.notes!),
                sourceText: _baseDraft.notes?.sourceText,
                onReviewed: () => _markFieldReviewed(QsoFieldKey.notes),
                onChanged: (_) => _markFieldEdited(QsoFieldKey.notes),
              ),
              const SizedBox(height: 12),
              _RetainedAudioCard(
                title: l10n.audioLog,
                path: _audioPath,
                missingText: _originalAudioDeleted
                    ? l10n.originalAudioDeleted
                    : l10n.noAudioFile,
                isPlaying: _isAudioPlaying,
                errorText: _audioPlaybackError,
                playLabel: l10n.playAudio,
                stopLabel: l10n.stopAudio,
                deleteLabel: l10n.deleteRetainedAudio,
                onPlayPressed: _audioPath == null ? null : _toggleAudioPlayback,
                onDelete:
                    _audioPath == null || _baseDraft.recordingRange != null
                    ? null
                    : _deleteRetainedAudio,
              ),
              const SizedBox(height: 12),
              if (_transcriptSegments.any(
                (turn) => !turn.isRadioReceptionProof,
              ))
                _RetainedTranscriptCard(
                  title: l10n.originalTranscript,
                  segments: _transcriptSegments,
                  otherCallsign: _callsignController.text,
                  deleteLabel: l10n.deleteRawTranscript,
                  onDelete: _rawTranscript?.trim().isNotEmpty ?? false
                      ? _deleteRawTranscript
                      : null,
                )
              else
                _RetainedDataCard(
                  title: l10n.originalTranscript,
                  text: _rawTranscript?.trim().isNotEmpty ?? false
                      ? _rawTranscript!
                      : l10n.noRawTranscript,
                  icon: Icons.notes,
                  deleteLabel: l10n.deleteRawTranscript,
                  onDelete: _rawTranscript?.trim().isNotEmpty ?? false
                      ? _deleteRawTranscript
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
    final protectDraft = hasUnsavedEdits && !widget.practice;
    return PopScope<LogStatus>(
      canPop: !busy && !protectDraft,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && protectDraft) unawaited(_confirmExit());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.practice
                ? l10n.stationPracticeLabel
                : _baseDraft.manualEntry && qsoId == null
                ? l10n.manualQso
                : l10n.qsoReview,
          ),
        ),
        body: Column(
          children: [
            Expanded(child: form),
            _buildSaveActions(busy: busy, canConfirm: canConfirm),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (_confirmingExit) return;
    _confirmingExit = true;
    final l10n = context.l10n;
    try {
      final decision = await showDialog<bool>(
        context: context,
        builder: (dialog) => _AppDialog(
          title: Text(l10n.reviewUnsavedTitle),
          content: const SizedBox.shrink(),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(l10n.reviewKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(l10n.reviewDiscardEdits),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(l10n.saveDraft),
            ),
          ],
        ),
      );
      if (!mounted || decision == null) return;
      if (!decision) {
        Navigator.of(context).pop();
      } else {
        final target = _baseDraft.id == null
            ? LogStatus.draft
            : status == LogStatus.confirmed || status == LogStatus.exported
            ? LogStatus.confirmed
            : status;
        await _saveReview(target);
      }
    } finally {
      _confirmingExit = false;
    }
  }

  Widget _buildSaveActions({required bool busy, required bool canConfirm}) {
    final l10n = context.l10n;
    final keepLabel = switch (status) {
      LogStatus.draft => l10n.saveDraft,
      LogStatus.needsReview => l10n.keepPendingReview,
      LogStatus.failed => l10n.saveFailedQso,
      LogStatus.confirmed || LogStatus.exported => null,
    };
    final showConfirm =
        widget.practice || canConfirm || keepLabel == null || _baseDraft.isFmo;
    final primaryLabel = widget.practice
        ? l10n.stationPracticeConfirm
        : showConfirm
        ? l10n.confirmAndSave
        : keepLabel;
    final primaryStatus = showConfirm ? LogStatus.confirmed : status;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppLayout.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_saveError case final error?) ...[
              Semantics(liveRegion: true, child: Text(error)),
              const SizedBox(height: AppLayout.smallGap),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(
                  AppLayout.primaryActionHeight,
                ),
              ),
              onPressed:
                  busy ||
                      _fieldReferenceError != null ||
                      (showConfirm && !canConfirm)
                  ? null
                  : () => _saveReview(primaryStatus),
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(_saving ? l10n.savingQso : primaryLabel),
            ),
            if (!widget.practice && showConfirm && keepLabel != null) ...[
              const SizedBox(height: AppLayout.smallGap),
              OutlinedButton(
                onPressed: busy ? null : () => _saveReview(status),
                child: Text(keepLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _radioFields(
    BuildContext context,
    bool fmo,
    bool bandOrFrequencyMissing,
  ) {
    final l10n = context.l10n;
    final contest = _baseDraft.contestExchange != null;
    final manual = _baseDraft.manualEntry && !contest;
    final band = _FieldReviewFrame(
      needsReview: _needsStringReview(
        QsoFieldKey.band,
        _baseDraft.band,
        requiredMissing: bandOrFrequencyMissing,
      ),
      sourceText: _baseDraft.band.sourceText,
      onReviewed: _band == null
          ? null
          : () => _markFieldReviewed(QsoFieldKey.band),
      child: _BandDropdown(
        value: _band,
        helperText: _bandSuggested ? l10n.suggestedBand : null,
        onChanged: (value) => setState(() {
          _editedFields.add(QsoFieldKey.band);
          _band = value;
          _bandSuggested = false;
        }),
      ),
    );
    final frequency = _FieldReviewFrame(
      needsReview: _needsStringReview(
        QsoFieldKey.frequency,
        _baseDraft.frequency,
        requiredMissing: bandOrFrequencyMissing,
      ),
      sourceText: _baseDraft.frequency.sourceText,
      onReviewed: _frequencyController.text.trim().isEmpty
          ? null
          : () => _markFieldReviewed(QsoFieldKey.frequency),
      child: TextFormField(
        controller: _frequencyController,
        decoration: InputDecoration(
          labelText: manual ? '${l10n.frequency} *' : l10n.frequency,
          errorText: _frequencyError,
          suffixText: 'MHz',
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (value) => _handleFrequencyChanged(value, l10n),
      ),
    );
    return [
      if (_satellite == null) ...[
        if (!manual)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(
              fmo ? l10n.fmoOptionalFields : l10n.bandOrFrequencyRequired,
              style: Theme.of(context).textTheme.appMetadata,
            ),
          ),
        if (manual)
          frequency
        else
          _TwoColumnFields(left: frequency, right: band),
        const SizedBox(height: 12),
        _FieldReviewFrame(
          needsReview: _needsStringReview(
            QsoFieldKey.mode,
            _baseDraft.mode,
            requiredMissing: !fmo && _mode == null,
          ),
          sourceText: _baseDraft.mode.sourceText,
          onReviewed: () => _markFieldReviewed(QsoFieldKey.mode),
          child: _ModeDropdown(
            value: _mode,
            requiredField: manual,
            onChanged: (value) => setState(() {
              _editedFields.add(QsoFieldKey.mode);
              _mode = value;
            }),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (!contest)
        _TwoColumnFields(
          left: _reviewReport(sent: true, fmo: fmo),
          right: _reviewReport(sent: false, fmo: fmo),
        ),
      if (manual && _satellite == null) band,
    ];
  }

  Widget _reviewReport({required bool sent, bool fmo = false}) {
    final l10n = context.l10n;
    final key = sent ? QsoFieldKey.sentRst : QsoFieldKey.receivedRst;
    final controller = sent ? _sentRstController : _receivedRstController;
    final field = sent ? _baseDraft.sentRst : _baseDraft.receivedRst;
    return _ReviewField(
      label: sent ? l10n.sentRst : l10n.receivedRst,
      controller: controller,
      requiredField: !fmo,
      needsReview: _needsStringReview(
        key,
        field,
        requiredMissing: !fmo && controller.text.trim().isEmpty,
      ),
      sourceText: field.sourceText,
      onReviewed: () => _markFieldReviewed(key),
      onChanged: (_) => _markFieldEdited(key),
    );
  }

  Widget _contestExchangeFields() {
    final l10n = context.l10n;
    final initial = _baseDraft.contestExchange!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.contestSent,
          style: Theme.of(context).textTheme.appCompactTitle,
        ),
        const SizedBox(height: AppLayout.smallGap),
        _TwoColumnFields(
          left: _reviewReport(sent: true),
          right: _ContestSerialInput(
            sent: true,
            initial: initial.sent,
            onChanged: (text) => setState(() => _contestSentInput = text),
          ),
        ),
        const SizedBox(height: AppLayout.groupGap),
        Text(
          l10n.contestReceived,
          style: Theme.of(context).textTheme.appCompactTitle,
        ),
        const SizedBox(height: AppLayout.smallGap),
        _TwoColumnFields(
          left: _reviewReport(sent: false),
          right: _ContestSerialInput(
            sent: false,
            initial: initial.received,
            onChanged: (text) => setState(() => _contestReceivedInput = text),
          ),
        ),
        if (_invalidContestSerial)
          Text(
            l10n.contestSerialHelp,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Future<void> _saveReview(LogStatus targetStatus) async {
    if (_saving || _retrying || _fieldReferenceError != null) return;
    final l10n = context.l10n;
    if (_invalidContestSerial) {
      setState(() => _saveError = l10n.contestSerialHelp);
      return;
    }
    if (!_validateFrequency(l10n)) {
      setState(() => _saveError = l10n.invalidFrequency);
      return;
    }
    final updated = _buildDraft().copyWith(status: targetStatus);
    if (targetStatus == LogStatus.confirmed &&
        (!updated.hasRequiredFields ||
            updated.hasUnreviewedFields ||
            _manualCallsignError(l10n) != null ||
            (updated.manualEntry &&
                updated.contestExchange == null &&
                updated.frequency.value.trim().isEmpty))) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (widget.practice) {
      Navigator.of(context).pop(targetStatus);
      return;
    }
    setState(() {
      _saveError = null;
      _saving = true;
    });
    try {
      final log = ref.read(qsoLogProvider.notifier);
      final importJobId = widget.importJobId;
      if (importJobId != null) {
        await log.saveImported(updated, importJobId);
        ref.invalidate(importJobsProvider);
      } else {
        final id = widget.recordInSession
            ? await log.saveAndRecordInSession(updated)
            : await log.save(updated);
        if (widget.isQuickRecap &&
            updated.audioPath != null &&
            !updated.locallyTranscribed) {
          await log.applySavedRecognitionRetention(id);
          await log.refresh();
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(targetStatus);
    } catch (error) {
      if (!mounted) return;
      if (error is StateError &&
          error.message == 'recording_changed' &&
          _baseDraft.recordingStatus == RecordingStatus.pending &&
          _baseDraft.id != null) {
        final latest = await AsyncValue.guard(
          () => ref.read(qsoRepositoryProvider).findQso(_baseDraft.id!),
        );
        if (!mounted) return;
        _applyLocalResult(latest.value);
      }
      setState(() => _saveError = _contestError(context, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _activityEditButton(QsoMapDetails details) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: () async {
        final edited = await showDialog<QsoMapDetails>(
          context: context,
          builder: (_) => _QsoActivityDialog(details: details),
        );
        if (!mounted || edited == null) return;
        setState(() {
          _editedMapDetails = edited;
          _fieldReferenceInput = null;
          _fieldReferenceError = null;
          _fieldReferenceVersion++;
        });
      },
      icon: const Icon(Icons.landscape_outlined),
      label: Text(context.l10n.fieldEditActivity),
    ),
  );

  void _editContactReference(FieldProgram program, String raw) {
    setState(() {
      _fieldReferenceInput = raw;
      if (!program.acceptsReference(raw)) {
        _fieldReferenceError = context.l10n.fieldInvalidReference(
          program.label,
          program.example,
        );
        return;
      }
      _fieldReferenceError = null;
      final value = _optionalFieldActivityText(program.normalizeReference(raw));
      final details = _editedMapDetails ?? _baseDraft.mapDetails;
      _editedMapDetails = details.withFieldActivity(
        pota: details.pota,
        sota: details.sota,
        contactPota: program == FieldProgram.pota ? value : details.contactPota,
        contactSota: program == FieldProgram.sota ? value : details.contactSota,
        activationNumber: details.activationNumber,
      );
    });
  }

  Future<void> _recapFromTranscript() async {
    final saved = await _openQuickRecap(
      context,
      existingDraft: _buildDraft(),
      recordInSession: widget.recordInSession,
    );
    if (mounted && saved != null) Navigator.of(context).pop(saved);
  }

  bool get _canPickCallsign =>
      !widget.practice &&
      !_baseDraft.manualEntry &&
      !_baseDraft.isFmo &&
      status != LogStatus.confirmed &&
      status != LogStatus.exported &&
      !const {
        RecordingStatus.capturing,
        RecordingStatus.finishingRealtime,
        RecordingStatus.queued,
        RecordingStatus.processingCloud,
      }.contains(_baseDraft.recordingStatus) &&
      !_baseDraft.callsign.userEdited &&
      !_baseDraft.callsign.reviewed &&
      !_editedFields.contains(QsoFieldKey.callsign) &&
      !_reviewedFields.contains(QsoFieldKey.callsign) &&
      ((_rawTranscript?.trim().isNotEmpty ?? false) ||
          _transcriptSegments.any((turn) => turn.isFinal && turn.hasText));

  Future<void> _reviewCallsignEvidence(String? contestCallsign) async {
    if (_isAudioPlaying) await _stopAudioPlayback();
    if (!mounted || !_canPickCallsign) return;
    final draft = _buildDraft();
    final originalTurns = _transcriptSegments;
    final originalText = _rawTranscript;
    final selection = await Navigator.of(context).push<CallsignReviewCandidate>(
      MaterialPageRoute(
        builder: (_) => _QsoCallsignReviewScreen(
          draft: draft,
          contestCallsign: contestCallsign,
        ),
      ),
    );
    if (!mounted ||
        selection == null ||
        !_canPickCallsign ||
        !identical(originalTurns, _transcriptSegments) ||
        originalText != _rawTranscript) {
      return;
    }
    setState(() {
      _baseDraft = _baseDraft.copyWith(
        callsign: _baseDraft.callsign.copyWith(
          sourceText: selection.sources
              .map((source) => source.excerpt)
              .toSet()
              .join('\n'),
        ),
      );
      _callsignController.text = selection.callsign;
      _editedFields.add(QsoFieldKey.callsign);
      _saveError = null;
    });
  }

  Future<void> _reviewRecordingSegments(bool editing) async {
    await _stopAudioPlayback();
    if (!mounted) return;
    final outcome = await Navigator.of(context).push<_SegmentReviewResult>(
      MaterialPageRoute(
        builder: (_) =>
            _QsoSegmentReviewScreen(draft: _baseDraft, editing: editing),
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome.changed) {
      Navigator.of(context).pop(LogStatus.needsReview);
      return;
    }
    final evidence = outcome.evidence;
    if (evidence == null) return;
    final draft = withRecordingEvidence(_buildDraft(), evidence);
    setState(() {
      _baseDraft = draft;
      _callsignController.text = draft.callsign.value;
      _sentRstController.text = draft.sentRst.value;
      _receivedRstController.text = draft.receivedRst.value;
      _qthController.text = draft.qth?.value ?? '';
      _rigController.text = draft.rig?.value ?? '';
      _antennaController.text = draft.antenna?.value ?? '';
      _setPowerField(draft.power?.value);
    });
  }

  String? _manualCallsignError(AppLocalizations l10n) {
    final value = _callsignController.text.trim();
    if (!_baseDraft.manualEntry || value.isEmpty) return null;
    return isValidManualCallsign(value) ? null : l10n.invalidManualCallsign;
  }

  void _handleFrequencyChanged(String value, AppLocalizations l10n) {
    final parsed = double.tryParse(value.trim());
    final suggestedBand = parsed == null
        ? null
        : suggestBandForFrequency(parsed);
    setState(() {
      _editedFields.add(QsoFieldKey.frequency);
      _frequencyError = _frequencyErrorText(value, l10n);
      _saveError = null;
      if (_bandSuggested || (suggestedBand != null && _band == null)) {
        _editedFields.add(QsoFieldKey.band);
        _band = suggestedBand;
        _bandSuggested = suggestedBand != null;
      }
    });
  }

  bool _validateFrequency(AppLocalizations l10n) {
    if (_satellite != null) return true;
    final error = _frequencyErrorText(_frequencyController.text, l10n);
    setState(() => _frequencyError = error);
    return error == null;
  }

  String? _frequencyErrorText(String value, AppLocalizations l10n) {
    final imported = _baseDraft.adifDetails != null;
    if (!hasInvalidQsoFrequency(value, imported: imported)) return null;
    return imported ? l10n.adifInvalidFrequency : l10n.invalidFrequency;
  }

  QsoDraft _buildDraft() {
    final draft = _baseDraft;
    final adif = draft.adifDetails;
    return QsoDraft(
      id: draft.id,
      callsign: _buildTextField(
        draft.callsign,
        _callsignController.text,
        QsoFieldKey.callsign,
      ),
      dateTime: _buildDateTimeField(draft.dateTime),
      band: _buildTextField(draft.band, _band ?? '', QsoFieldKey.band),
      frequency: _buildTextField(
        draft.frequency,
        _frequencyController.text,
        QsoFieldKey.frequency,
      ),
      mode: _buildTextField(draft.mode, _mode ?? '', QsoFieldKey.mode),
      sentRst: _buildTextField(
        draft.sentRst,
        _sentRstController.text,
        QsoFieldKey.sentRst,
      ),
      receivedRst: _buildTextField(
        draft.receivedRst,
        _receivedRstController.text,
        QsoFieldKey.receivedRst,
      ),
      status: status == LogStatus.exported ? LogStatus.confirmed : status,
      name: _buildOptionalField(
        draft.name,
        _nameController.text,
        QsoFieldKey.name,
      ),
      qth: _buildOptionalField(draft.qth, _qthController.text, QsoFieldKey.qth),
      notes: _buildOptionalField(
        draft.notes,
        _notesController.text,
        QsoFieldKey.notes,
      ),
      rig: _buildOptionalField(draft.rig, _rigController.text, QsoFieldKey.rig),
      antenna: _buildOptionalField(
        draft.antenna,
        _antennaController.text,
        QsoFieldKey.antenna,
      ),
      power: _buildOptionalField(
        draft.power,
        _powerPresetValue ?? _powerController.text,
        QsoFieldKey.power,
      ),
      audioPath: _audioPath,
      originalAudioDeleted: _originalAudioDeleted,
      rawTranscript: _rawTranscript,
      locallyTranscribed: draft.locallyTranscribed,
      vrn76Audio: draft.vrn76Audio,
      transcriptSegments: _transcriptSegments,
      errorMessage: draft.errorMessage,
      updatedAt: draft.updatedAt,
      fmoRelayUid: draft.fmoRelayUid,
      fmoRelayName: draft.fmoRelayName,
      recordingStatus: _audioPath == null ? null : draft.recordingStatus,
      recordingInterrupted: draft.recordingInterrupted,
      manualEntry: draft.manualEntry,
      stationSessionId: draft.stationSessionId,
      stationLocation: draft.stationLocation,
      mapDetails: _editedMapDetails ?? draft.mapDetails,
      satellite: _satellite,
      recordedAt: draft.recordedAt,
      adifDetails: adif == null
          ? null
          : AdifDetails(
              sourceFingerprint: adif.sourceFingerprint,
              minutePrecision:
                  adif.minutePrecision ||
                  _editedFields.contains(QsoFieldKey.dateTime),
              submode: _mode == draft.mode.value ? adif.submode : null,
              contactRig: adif.contactRig,
              stationCallsign: adif.stationCallsign,
            ),
      recordingRange: draft.recordingRange,
      recordingGroupId: draft.recordingGroupId,
      contestExchange: draft.contestExchange == null
          ? null
          : ContestExchange(
              sent: _contestSentInput == null
                  ? draft.contestExchange!.sent
                  : parseContestSerial(_contestSentInput!),
              received: _contestReceivedInput == null
                  ? draft.contestExchange!.received
                  : parseContestSerial(_contestReceivedInput!),
              edited:
                  draft.contestExchange!.edited ||
                  _contestSentInput != null ||
                  _contestReceivedInput != null,
            ),
    );
  }

  Future<void> _editSatellite() async {
    final result = await showDialog<({SatelliteContact? satellite})>(
      context: context,
      builder: (_) => _SatelliteDialog(
        initial: _satellite,
        allowOrdinary: _baseDraft.satellite == null,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _editedSatellite = result.satellite;
      _saveError = null;
    });
  }

  QsoField<String> _buildTextField(
    QsoField<String> original,
    String value,
    QsoFieldKey key,
  ) {
    if (_editedFields.contains(key)) {
      return original.copyWith(
        value: value.trim(),
        userEdited: true,
        reviewed: true,
      );
    }
    if (_reviewedFields.contains(key)) {
      return original.copyWith(reviewed: true);
    }
    return original;
  }

  QsoField<DateTime?> _buildDateTimeField(QsoField<DateTime?> original) {
    if (_editedFields.contains(QsoFieldKey.dateTime)) {
      return original.copyWith(
        value: _dateTime,
        userEdited: true,
        reviewed: true,
      );
    }
    if (_reviewedFields.contains(QsoFieldKey.dateTime)) {
      return original.copyWith(reviewed: true);
    }
    return original;
  }

  QsoField<String>? _buildOptionalField(
    QsoField<String>? original,
    String value,
    QsoFieldKey key,
  ) {
    if (_editedFields.contains(key)) {
      final trimmed = value.trim();
      if (trimmed.isEmpty &&
          _baseDraft.recordingStatus == null &&
          _audioPath == null &&
          _rawTranscript == null) {
        return null;
      }
      return (original ?? const QsoField(value: '')).copyWith(
        value: trimmed,
        userEdited: true,
        reviewed: true,
      );
    }
    if (_reviewedFields.contains(key) && original != null) {
      return original.copyWith(reviewed: true);
    }
    return original;
  }

  void _setPowerField(String? value, {bool preset = false}) {
    _powerPresetValue = preset ? value : null;
    final text = value ?? '';
    _powerController.text = preset ? _powerOptionLabel(text) : text;
  }

  void _markFieldEdited(QsoFieldKey key) {
    setState(() => _editedFields.add(key));
  }

  void _markFieldReviewed(QsoFieldKey key) {
    setState(() => _reviewedFields.add(key));
  }

  bool _needsStringReview(
    QsoFieldKey key,
    QsoField<String> field, {
    bool requiredMissing = false,
  }) {
    if (requiredMissing) return !_baseDraft.manualEntry;
    if (_editedFields.contains(key) ||
        _reviewedFields.contains(key) ||
        field.userEdited ||
        field.reviewed) {
      return false;
    }
    return (field.value.trim().isNotEmpty ||
            (field.sourceText?.trim().isNotEmpty ?? false)) &&
        field.confidence < 0.75;
  }

  bool _needsDateTimeReview({required bool requiredMissing}) {
    if (requiredMissing) return true;
    final field = _baseDraft.dateTime;
    if (_editedFields.contains(QsoFieldKey.dateTime) ||
        _reviewedFields.contains(QsoFieldKey.dateTime) ||
        field.userEdited ||
        field.reviewed) {
      return false;
    }
    return field.value != null && field.confidence < 0.75;
  }

  Future<void> _retryFinishQso() async {
    setState(() => _retrying = true);
    try {
      if (widget.importJobId != null &&
          (_baseDraft.errorMessage?.startsWith('local_asr_') == true ||
              ref.read(transcriptionModeProvider).keepsAudioOnDevice)) {
        final draft = await ref
            .read(importJobsProvider.notifier)
            .transcribeImportOnDevice(_buildDraft());
        if (!mounted) return;
        setState(() {
          _baseDraft = draft;
          _rawTranscript = draft.rawTranscript;
          _transcriptSegments = draft.transcriptSegments;
          _retrying = false;
        });
        return;
      }
      final draft = _baseDraft.isFmo
          ? (await ref
                    .read(qsoIntakeServiceProvider)
                    .reviewLegacyFmoAudio(
                      audioPath: _audioPath,
                      startedAt: _dateTime,
                      relayUid: _baseDraft.fmoRelayUid!,
                      relayName:
                          _baseDraft.fmoRelayName ?? _baseDraft.fmoRelayUid!,
                    ))
                .copyWith(id: _baseDraft.id)
          : widget.importJobId != null
          ? await ref
                .read(qsoIntakeServiceProvider)
                .reviewDraftFromAudio(
                  audioPath: _audioPath!,
                  startedAt: _dateTime,
                )
          : await ref
                .read(qsoCaptureProvider.notifier)
                .finishQso(
                  audioPath: _audioPath,
                  startedAt: widget.draft.dateTime.value,
                  mode:
                      ref.read(transcriptionModeProvider) ==
                          TranscriptionMode.localAfterQso
                      ? TranscriptionMode.localAfterQso
                      : TranscriptionMode.afterQso,
                  failureHandling: ref.read(failureHandlingProvider),
                );
      if (!mounted) return;
      setState(() {
        _baseDraft = draft.copyWith(id: _baseDraft.id);
        _frequencyError = null;
        _bandSuggested = false;
        _editedFields.clear();
        _reviewedFields.clear();
        _retrying = false;
        // 用重试结果更新字段
        _callsignController.text = draft.callsign.value;
        _frequencyController.text = draft.frequency.value;
        _sentRstController.text = draft.sentRst.value;
        _receivedRstController.text = draft.receivedRst.value;
        _nameController.text = draft.name?.value ?? '';
        _qthController.text = draft.qth?.value ?? '';
        _rigController.text = draft.rig?.value ?? '';
        _antennaController.text = draft.antenna?.value ?? '';
        _setPowerField(draft.power?.value);
        _notesController.text = draft.notes?.value ?? '';
        _dateTime = draft.dateTime.value;
        _band = draft.band.value.trim().isEmpty
            ? null
            : draft.band.value.trim();
        _mode = draft.mode.value.trim().isEmpty
            ? null
            : draft.mode.value.trim();
        _audioPath = draft.audioPath;
        _originalAudioDeleted = draft.originalAudioDeleted;
        _rawTranscript = draft.rawTranscript;
        _transcriptSegments = draft.transcriptSegments;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _retrying = false);
    }
  }

  Future<void> _processSavedRecording(bool local) async {
    final l10n = context.l10n;
    setState(() => _retrying = true);
    try {
      final consent =
          local ||
          (await showDialog<bool>(
                context: context,
                builder: (dialog) => _AppDialog(
                  title: Text(l10n.processRecording),
                  content: Text(l10n.processRecordingConsent),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialog).pop(false),
                      child: Text(
                        MaterialLocalizations.of(dialog).cancelButtonLabel,
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialog).pop(true),
                      child: Text(l10n.processRecording),
                    ),
                  ],
                ),
              )) ==
              true;
      if (!mounted || !consent) return;
      await _stopAudioPlayback();
      final draft = await ref
          .read(qsoLogProvider.notifier)
          .processRecording(_baseDraft.id!, local: local);
      if (!mounted || draft == null) return;
      setState(() {
        _baseDraft = draft;
        _callsignController.text = draft.callsign.value;
        _frequencyController.text = draft.frequency.value;
        _sentRstController.text = draft.sentRst.value;
        _receivedRstController.text = draft.receivedRst.value;
        _nameController.text = draft.name?.value ?? '';
        _qthController.text = draft.qth?.value ?? '';
        _rigController.text = draft.rig?.value ?? '';
        _antennaController.text = draft.antenna?.value ?? '';
        _setPowerField(draft.power?.value);
        _notesController.text = draft.notes?.value ?? '';
        _dateTime = draft.dateTime.value;
        _band = draft.band.value.isEmpty ? null : draft.band.value;
        _mode = draft.mode.value.isEmpty ? null : draft.mode.value;
        _audioPath = draft.audioPath;
        _originalAudioDeleted = draft.originalAudioDeleted;
        _rawTranscript = draft.rawTranscript;
        _transcriptSegments = draft.transcriptSegments;
        _isAudioPlaying = false;
        _audioPlaybackError = null;
      });
    } on CloudProcessingDeferred {
      if (mounted) setState(() => _saveError = l10n.usageDeferred);
    } catch (_) {
      if (mounted) setState(() => _saveError = l10n.recordingProcessingFailed);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _deleteRetainedAudio() async {
    final audioPath = _audioPath;
    if (audioPath == null) {
      return;
    }
    final confirmed = await _confirmDestructiveAction(
      context,
      title: context.l10n.deleteRetainedAudio,
      message: context.l10n.deleteRetainedAudioConfirm,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(audioPlaybackServiceProvider).stop();
    final List<MapEntry<String, String>> trashFiles;
    try {
      trashFiles = await ref
          .read(qsoLogProvider.notifier)
          .deleteRetainedAudio(qsoId: widget.draft.id, path: audioPath);
    } catch (_) {
      if (mounted) showTopNotice(context, context.l10n.recordingStorageError);
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _audioPath = null;
      _originalAudioDeleted = true;
      _transcriptSegments = [
        for (final segment in _transcriptSegments)
          segment.copyWith(clearAudioPath: true),
      ];
      _isAudioPlaying = false;
      _audioPlaybackError = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.retainedAudioDeleted),
        action: SnackBarAction(
          label: context.l10n.undo,
          onPressed: () async {
            await ref
                .read(qsoLogProvider.notifier)
                .restoreRetainedAudio(
                  qsoId: widget.draft.id,
                  path: audioPath,
                  trashFiles: trashFiles,
                  recordingStatus: _baseDraft.recordingStatus,
                );
            if (mounted) {
              setState(() {
                _audioPath = audioPath;
                _originalAudioDeleted = false;
                _transcriptSegments = [
                  for (final segment in _transcriptSegments)
                    segment.copyWith(audioPath: audioPath),
                ];
              });
            }
          },
        ),
      ),
    );
  }

  Future<void> _discardInterruptedRecording() async {
    final l10n = context.l10n;
    final confirmed = await _confirmDestructiveAction(
      context,
      title: l10n.discardInterruptedRecording,
      message: l10n.discardInterruptedRecordingConfirm,
    );
    if (!mounted || !confirmed) return;
    setState(() => _saving = true);
    try {
      await _stopAudioPlayback();
      await ref
          .read(qsoLogProvider.notifier)
          .discardInterruptedRecording(_baseDraft);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saveError = l10n.discardInterruptedRecordingFailed);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleAudioPlayback() async {
    final audioPath = _audioPath;
    if (audioPath == null) {
      return;
    }

    final service = ref.read(audioPlaybackServiceProvider);
    if (_isAudioPlaying) {
      await service.stop();
      if (mounted) {
        setState(() {
          _isAudioPlaying = false;
          _audioPlaybackError = null;
        });
      }
      return;
    }

    setState(() {
      _isAudioPlaying = true;
      _audioPlaybackError = null;
    });
    try {
      final range = _baseDraft.recordingRange;
      await service.play(
        audioPath,
        startOffset: range == null
            ? null
            : Duration(milliseconds: range.startMs),
        endOffset: range == null ? null : Duration(milliseconds: range.endMs),
      );
      if (mounted) {
        setState(() => _isAudioPlaying = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isAudioPlaying = false;
          _audioPlaybackError =
              '${context.l10n.audioPlaybackFailed}: ${_errorLabel(context, '$error')}';
        });
      }
    }
  }

  Future<void> _deleteRawTranscript() async {
    final previousText = _rawTranscript;
    final previousSegments = _transcriptSegments;
    final previousQsoId = widget.draft.id;
    final previousImportId = widget.importJobId;
    final confirmed = await _confirmDestructiveAction(
      context,
      title: context.l10n.deleteRawTranscript,
      message: context.l10n.deleteRawTranscriptConfirm,
    );
    if (!confirmed) {
      return;
    }
    if (!mounted) {
      return;
    }
    final previousImportRawText = previousImportId == null
        ? null
        : await ref
              .read(importJobsProvider.notifier)
              .rawTextForJob(previousImportId);
    await ref.read(qsoLogProvider.notifier).clearRawTranscript(widget.draft.id);
    if (previousImportId != null) {
      await ref
          .read(importJobsProvider.notifier)
          .clearRawText(previousImportId);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _rawTranscript = null;
      _transcriptSegments = const [];
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.rawTranscriptDeleted),
        action: SnackBarAction(
          label: context.l10n.undo,
          onPressed: () async {
            if (previousQsoId != null) {
              await ref
                  .read(qsoLogProvider.notifier)
                  .restoreRawTranscript(
                    qsoId: previousQsoId,
                    rawTranscript: previousText,
                    transcriptSegments: previousSegments,
                  );
            }
            if (previousImportId != null) {
              await ref
                  .read(importJobsProvider.notifier)
                  .restoreRawText(previousImportId, previousImportRawText);
            }
            if (mounted) {
              setState(() {
                _rawTranscript = previousText;
                _transcriptSegments = previousSegments;
              });
            }
          },
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.groupGap),
      child: Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.appSectionTitle),
      ),
    );
  }
}

class _ChoiceCard<T> extends StatelessWidget {
  const _ChoiceCard({
    required this.value,
    required this.groupValue,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onSelected,
  });

  final T value;
  final T groupValue;
  final String title;
  final String subtitle;
  final IconData icon;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: AppLayout.panelRadius,
        onTap: () => onSelected(value),
        child: Card(
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : null,
          child: Padding(
            padding: const EdgeInsets.all(AppLayout.gutter),
            child: Row(
              children: [
                Icon(icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.appItemTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle),
                    ],
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_outline,
                    color: Theme.of(context).colorScheme.primary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPanel extends ConsumerWidget {
  const _StatusPanel({
    required this.session,
    required this.finalizing,
    this.localFallback = false,
  });

  final RecordingSessionState session;
  final bool finalizing;
  final bool localFallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elapsed = session.elapsed;
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.l10n;
    final active = session.isRecording;
    final radioWaiting =
        active &&
        ref.watch(vrn76StatusProvider).value?.phase == Vrn76Phase.waiting;
    final title = switch ((active, finalizing, session.isProcessing)) {
      (true, _, _) when radioWaiting => l10n.vrn76Waiting,
      (true, _, _) => l10n.recording,
      (_, true, _) => l10n.recordingRecognition,
      (_, _, true) => l10n.startingRecording,
      _ => l10n.waitingToRecord,
    };
    final foreground = active ? colors.onPrimaryContainer : colors.onSurface;
    return Card(
      color: active ? colors.primaryContainer : colors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.gutter,
          vertical: AppLayout.sectionGap,
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  active && !radioWaiting
                      ? Icons.fiber_manual_record
                      : Icons.radio_button_off,
                  size: 14,
                  color: active ? colors.error : colors.outline,
                ),
                const SizedBox(width: AppLayout.smallGap),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.appControlLabel.copyWith(
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.groupGap),
            Text(
              '$minutes:$seconds',
              style: theme.textTheme.appDataDisplay.copyWith(color: foreground),
            ),
            if (active)
              Text(
                switch (localFallback
                    ? TranscriptionMode.localAfterQso
                    : session.mode) {
                  TranscriptionMode.streaming => l10n.realtimeTranscribe,
                  TranscriptionMode.afterQso => l10n.afterTranscribe,
                  TranscriptionMode.localAfterQso => l10n.stationLocal,
                  TranscriptionMode.recordOnly => l10n.recordOnly,
                },
                style: theme.textTheme.appSupporting.copyWith(
                  color: foreground,
                ),
              ),
            if (active && session.notificationHidden)
              Padding(
                padding: const EdgeInsets.only(top: AppLayout.smallGap),
                child: Text(
                  l10n.recordingNotificationHidden,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.appSupporting.copyWith(
                    color: foreground,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TranscriptCard extends ConsumerWidget {
  const _TranscriptCard({
    required this.segments,
    required this.otherCallsign,
    required this.status,
    required this.warning,
    required this.recording,
    this.microphoneDenied = false,
  });

  final List<TranscriptSegment> segments;
  final String otherCallsign;
  final LiveRecognitionStatus? status;
  final String? warning;
  final bool recording;
  final bool microphoneDenied;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownCallsign = ref.watch(callsignProvider);
    final l10n = context.l10n;
    final missingService =
        warning == 'streaming_not_configured' ||
        (!recording && ref.watch(streamingConfiguredProvider).value == false);
    final emptyLabel = switch ((warning, recording, status)) {
      _ when microphoneDenied => l10n.microphonePermissionDenied,
      _ when missingService => l10n.streamingAdapterNotConfigured,
      (final reason?, _, _) => _captureWarningLabel(context, reason),
      (_, false, _) => l10n.waitingToRecord,
      (_, true, LiveRecognitionStatus.live) => l10n.noStreamingTranscript,
      (_, true, LiveRecognitionStatus.connecting) => l10n.cockpitConnecting,
      _ => l10n.cockpitUnavailable,
    };
    return _CardSection(
      title: context.l10n.liveTranscript,
      children: [
        if (segments.isEmpty)
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.person,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      emptyLabel,
                      style: Theme.of(context).textTheme.appBody.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (microphoneDenied)
          const _MicrophonePermissionAction()
        else if (missingService)
          const _Vrn76ModelAction(),
        for (var index = 0; index < segments.length; index += 1)
          _TranscriptBubble(
            key: ValueKey(segments[index].id ?? 'partial_$index'),
            segment: segments[index],
            ownCallsign: ownCallsign,
            otherCallsign: otherCallsign,
            onSpeakerChanged:
                segments[index].isFinal &&
                    !{
                      TranscriptSpeaker.channelReceive,
                      TranscriptSpeaker.radioUncertain,
                      TranscriptSpeaker.localTransmit,
                    }.contains(segments[index].speaker)
                ? (speaker) => ref
                      .read(qsoCaptureProvider.notifier)
                      .updateTranscriptSpeaker(index, speaker)
                : null,
          ),
      ],
    );
  }
}

bool _microphoneDenied(RecordingSessionState session) =>
    session.errorMessage?.endsWith('microphone_permission_denied') == true;

class _MicrophonePermissionAction extends StatelessWidget {
  const _MicrophonePermissionAction();

  @override
  Widget build(BuildContext context) => Platform.isAndroid
      ? TextButton(
          onPressed: () async {
            await const MethodChannel(
              'qso_scribe/display',
            ).invokeMethod<bool>('openAppSettings');
          },
          child: Text(context.l10n.recordingOpenAppPermissions),
        )
      : const SizedBox.shrink();
}

class _TranscriptBubble extends ConsumerStatefulWidget {
  const _TranscriptBubble({
    super.key,
    required this.segment,
    required this.ownCallsign,
    required this.otherCallsign,
    this.onSpeakerChanged,
  });

  final TranscriptSegment segment;
  final String ownCallsign;
  final String otherCallsign;
  final ValueChanged<TranscriptSpeaker>? onSpeakerChanged;

  @override
  ConsumerState<_TranscriptBubble> createState() => _TranscriptBubbleState();
}

class _TranscriptBubbleState extends ConsumerState<_TranscriptBubble> {
  bool _isPlaying = false;
  String? _playbackError;

  @override
  Widget build(BuildContext context) {
    final segment = widget.segment;
    final isMine = segment.speaker == TranscriptSpeaker.self;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bubbleColor = isMine
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final textColor = isMine
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: colors.surfaceContainerHighest,
              child: Icon(
                Icons.person,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: isMine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ActionChip(
                          avatar: segment.isRadioLane
                              ? null
                              : const Icon(Icons.swap_horiz, size: 16),
                          label: Text(
                            segment.isRadioLane
                                ? _radioOrSpeakerLabel(context, segment)
                                : _transcriptSpeakerDisplayLabel(
                                    context,
                                    segment.speaker,
                                    ownCallsign: widget.ownCallsign,
                                    otherCallsign: widget.otherCallsign,
                                  ),
                          ),
                          onPressed:
                              segment.isFinal && widget.onSpeakerChanged != null
                              ? _toggleSpeaker
                              : null,
                          tooltip: segment.speaker == TranscriptSpeaker.self
                              ? context.l10n.switchToOtherStation
                              : context.l10n.switchToMyStation,
                        ),
                        Text(
                          _formatSpeechTimeline(segment),
                          style: theme.textTheme.appMetadata
                              .copyWith(color: textColor)
                              .appTabular,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: _isPlaying
                              ? context.l10n.stopAudio
                              : context.l10n.playAudio,
                          onPressed:
                              segment.audioPath == null ||
                                  segment.isRadioTransmitMarker
                              ? null
                              : _togglePlayback,
                          icon: Icon(_isPlaying ? Icons.stop : Icons.volume_up),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            segment.isRadioTransmitMarker
                                ? context.l10n.radioTransmitNoAudio
                                : segment.hasText
                                ? segment.text
                                : context.l10n.unrecognizedSpeech,
                            style: theme.textTheme.appBody.copyWith(
                              color: textColor,
                              fontStyle: segment.hasText
                                  ? null
                                  : FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (segment.errorMessage != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _errorLabel(context, segment.errorMessage!),
                        style: theme.textTheme.appSupporting.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ],
                    if (_playbackError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _playbackError!,
                        style: theme.textTheme.appSupporting.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (isMine) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: colors.primaryContainer,
              child: Icon(
                Icons.person,
                size: 20,
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _toggleSpeaker() {
    final next = switch (widget.segment.speaker) {
      TranscriptSpeaker.unknown => TranscriptSpeaker.self,
      TranscriptSpeaker.self => TranscriptSpeaker.other,
      TranscriptSpeaker.other => TranscriptSpeaker.self,
      TranscriptSpeaker.radioUncertain ||
      TranscriptSpeaker.channelReceive ||
      TranscriptSpeaker.localTransmit => widget.segment.speaker,
    };
    widget.onSpeakerChanged?.call(next);
  }

  Future<void> _togglePlayback() async {
    final audioPath = widget.segment.audioPath;
    if (audioPath == null) {
      return;
    }
    final service = ref.read(audioPlaybackServiceProvider);
    if (_isPlaying) {
      await service.stop();
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _playbackError = null;
        });
      }
      return;
    }

    setState(() {
      _isPlaying = true;
      _playbackError = null;
    });
    try {
      await service.play(
        audioPath,
        startOffset: widget.segment.startOffset,
        endOffset: widget.segment.endOffset,
      );
      if (mounted) {
        setState(() => _isPlaying = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _playbackError =
              '${context.l10n.audioPlaybackFailed}: ${_errorLabel(context, '$error')}';
        });
      }
    }
  }
}

class _LogListItem extends StatelessWidget {
  const _LogListItem({required this.log});

  final QsoDraft log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.l10n;
    final strip = bandColor(log.band.value, fallback: colors.outline);
    final metadata = theme.textTheme.appMetadata.appTabular.copyWith(
      color: colors.onSurfaceVariant,
    );
    final frequency = log.frequency.value.trim();
    final band = log.band.value.trim();
    final mode = log.mode.value.trim();
    final sent = log.sentRst.value.trim();
    final received = log.receivedRst.value.trim();
    final dateTime = log.dateTime.value;
    final meta = [
      if (log.isFmo) 'FMO · ${log.fmoRelayName ?? log.fmoRelayUid}',
      if (frequency.isNotEmpty) '$frequency MHz',
      if (band.isNotEmpty) band,
      if (mode.isNotEmpty) mode,
    ].join(' · ');
    final contact = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          log.callsign.value.isEmpty ? '—' : log.callsign.value,
          style: theme.textTheme.appItemTitle.appMonospace,
        ),
        if (log.satellite case final satellite?) ...[
          const SizedBox(height: 4),
          for (final line in _satelliteLabels(l10n, satellite))
            Text(line, style: metadata),
        ] else if (meta.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(meta, style: metadata),
        ],
        if (sent.isNotEmpty || received.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: AppLayout.smallGap,
            runSpacing: 2,
            children: [
              Text(
                '${l10n.sentRst} ${sent.isEmpty ? '—' : sent}',
                style: metadata,
              ),
              Text(
                '${l10n.receivedRst} ${received.isEmpty ? '—' : received}',
                style: metadata,
              ),
            ],
          ),
        ],
      ],
    );
    final details = [
      Semantics(
        label: _statusLabel(context, log.status),
        excludeSemantics: true,
        child: _StatusChip(status: log.status),
      ),
      if (log.recordingInterrupted)
        Text(l10n.interruptedRecordingShort, style: metadata),
      if (log.recordingStatus
          case RecordingStatus.pending || RecordingStatus.failed)
        Text(
          log.recordingStatus == RecordingStatus.failed
              ? l10n.recordingProcessingFailedShort
              : l10n.recordingPendingShort,
          style: metadata,
        ),
      if (dateTime != null)
        Text(
          _formatLocalDateTime(dateTime),
          style: theme.textTheme.appMicroLabel.appTabular.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(width: 4, color: strip)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<LogStatus>(
                      builder: (_) => QsoReviewScreen(draft: log),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppLayout.gutter + 4,
                      AppLayout.gutter,
                      AppLayout.gutter,
                      AppLayout.gutter,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stack =
                            constraints.maxWidth < 304 ||
                            MediaQuery.textScalerOf(
                                  context,
                                ).scale(AppTypeScale.supporting) >
                                AppTypeScale.supporting * 1.2;
                        if (stack) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              contact,
                              const SizedBox(height: AppLayout.smallGap),
                              Wrap(
                                spacing: AppLayout.groupGap,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: details,
                              ),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: contact),
                            const SizedBox(width: AppLayout.smallGap),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: details,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (log.id case final id?)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppLayout.smallGap),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppLayout.controlHeight),
                    ),
                    onPressed: () {
                      final focus = FocusManager.instance;
                      focus.primaryFocus?.unfocus();
                      focus.applyFocusChangesIfNeeded();
                      showDialog<void>(
                        context: context,
                        builder: (_) => _QslTrackingDialog(
                          id: id,
                          callsign: log.callsign.value,
                        ),
                      );
                    },
                    icon: const Icon(Icons.contact_mail_outlined, size: 18),
                    label: Text(l10n.qslTracking),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LogbookUploadRow extends StatelessWidget {
  const _LogbookUploadRow({
    required this.title,
    required this.status,
    required this.detail,
    required this.enabled,
    required this.onUpload,
    this.disabledReason,
  });

  final String title;
  final LogbookUploadStatus? status;
  final String? detail;
  final bool enabled;
  final VoidCallback onUpload;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isFailed = status == LogbookUploadStatus.failed;
    final details = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          _logbookUploadIcon(status),
          color: isFailed ? colorScheme.error : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.appItemTitle),
              const SizedBox(height: 4),
              Text(
                _logbookUploadStatusLabel(context, status),
                style: Theme.of(context).textTheme.appBody.copyWith(
                  color: isFailed ? colorScheme.error : null,
                ),
              ),
              for (final label in [disabledReason, detail].nonNulls) ...[
                const SizedBox(height: AppLayout.smallGap),
                Text(label, style: Theme.of(context).textTheme.appSupporting),
              ],
            ],
          ),
        ),
      ],
    );
    final uploadButton = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, AppLayout.controlHeight),
      ),
      onPressed: enabled ? onUpload : null,
      icon: const Icon(Icons.cloud_upload_outlined),
      label: Text(
        status == LogbookUploadStatus.failed
            ? context.l10n.retry
            : context.l10n.upload,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            constraints.maxWidth < 360 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.2;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [details, const SizedBox(height: 12), uploadButton],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: details),
            const SizedBox(width: 12),
            uploadButton,
          ],
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      minTileHeight: 80,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppLayout.gutter,
        vertical: AppLayout.smallGap,
      ),
      leading: Container(
        width: AppLayout.controlHeight,
        height: AppLayout.controlHeight,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppLayout.controlRadius,
        ),
        child: Icon(icon, color: colors.onSurfaceVariant),
      ),
      title: Text(title, style: theme.textTheme.appItemTitle),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(
          subtitle,
          style: theme.textTheme.appBody.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}

class _SettingsPageHeader extends StatelessWidget {
  const _SettingsPageHeader({this.title, required this.subtitle});

  final String? title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title case final heading?) ...[
          Text(heading, style: theme.textTheme.appPageTitle),
          const SizedBox(height: AppLayout.smallGap),
        ],
        Text(
          subtitle,
          style: theme.textTheme.appLead.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(title, style: theme.textTheme.appSectionTitle),
        ),
        Material(
          color: theme.colorScheme.surface,
          shape: theme.cardTheme.shape,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1)
                  const Divider(height: 1, indent: 80),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({
    required this.child,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String? title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(AppLayout.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null || trailing != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Expanded(
                    child: Text(title!, style: theme.textTheme.appSectionTitle),
                  )
                else
                  const Spacer(),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                style: theme.textTheme.appBody.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppLayout.gutter),
          ],
          child,
        ],
      ),
    );
    return Material(
      color: theme.colorScheme.surface,
      shape: theme.cardTheme.shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class _SettingsFormTheme extends StatelessWidget {
  const _SettingsFormTheme({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: colors.surfaceContainerHighest.withAlpha(90),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppLayout.gutter,
            vertical: 15,
          ),
        ),
      ),
      child: child,
    );
  }
}

class _AssignedModelSummary extends StatelessWidget {
  const _AssignedModelSummary({
    super.key,
    required this.icon,
    required this.title,
    required this.model,
  });

  final IconData icon;
  final String title;
  final AiModelOption? model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedModel = model;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.appCompactTitle),
              const SizedBox(height: 4),
              Text(
                selectedModel?.name ?? context.l10n.noModelAssigned,
                style:
                    (selectedModel == null
                            ? theme.textTheme.appBody
                            : theme.textTheme.appBody.appMonospace)
                        .copyWith(
                          color: selectedModel == null
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                        ),
              ),
              if (selectedModel != null) ...[
                const SizedBox(height: 2),
                Text(
                  selectedModel.providerName,
                  style: theme.textTheme.appSupporting.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final capability in ModelCapability.values)
                      if (selectedModel.capabilities.contains(capability))
                        _CapabilityChip(capability: capability),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ConfiguredModelTile extends StatelessWidget {
  const _ConfiguredModelTile({required this.model, required this.onTap});

  final AiModelOption model;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: ValueKey('configured-model-${model.providerId}-${model.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.colorScheme.tertiary.withAlpha(24),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.memory, color: theme.colorScheme.tertiary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    model.name,
                    style: theme.textTheme.appCompactTitle.appMonospace,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    model.providerName,
                    style: theme.textTheme.appSupporting.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final capability in ModelCapability.values)
                        if (model.capabilities.contains(capability))
                          _CapabilityChip(capability: capability),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderSummaryTile extends StatelessWidget {
  const _ProviderSummaryTile({
    required this.provider,
    required this.modelCount,
    required this.keyColor,
    required this.onTap,
  });

  final ProviderProfile provider;
  final int modelCount;
  final Color keyColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return InkWell(
      key: ValueKey('provider-summary-${provider.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppLayout.primaryActionHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiary.withAlpha(24),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.hub_outlined,
                  color: theme.colorScheme.tertiary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(provider.name, style: theme.textTheme.appCompactTitle),
                    const SizedBox(height: 3),
                    Text(
                      [
                        provider.type,
                        if (provider.baseUrl != null) provider.baseUrl!,
                        '$modelCount ${l10n.savedModels}',
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.appSupporting.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: provider.hasApiKey
                    ? l10n.apiKeySaved
                    : l10n.apiKeyNotSaved,
                child: Icon(
                  provider.hasApiKey ? Icons.key : Icons.key_off_outlined,
                  color: provider.hasApiKey
                      ? keyColor
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _logExportFiles = MethodChannel('qso_scribe/local_backup');

class _ExportHistoryItem extends StatefulWidget {
  const _ExportHistoryItem({required this.entry});

  final ExportHistoryEntry entry;

  @override
  State<_ExportHistoryItem> createState() => _ExportHistoryItemState();
}

class _ExportHistoryItemState extends State<_ExportHistoryItem> {
  ExportHistoryEntry get entry => widget.entry;
  late final Future<bool> _canOpen = _openStatus();

  Future<bool> _openStatus() async {
    if (!Platform.isAndroid || !entry.filePath.startsWith('content://')) {
      return false;
    }
    try {
      return await _logExportFiles.invokeMethod<bool>(
            'canOpenLogExport',
            entry.filePath,
          ) ==
          true;
    } catch (_) {
      return false;
    }
  }

  Map<String, Object?> _filters() {
    try {
      return (jsonDecode(entry.filterSummary) as Map).cast<String, Object?>();
    } catch (_) {
      return {
        for (final filter in entry.filterSummary.split(';'))
          if (filter.indexOf('=') case final split when split > 0)
            filter.substring(0, split): filter.substring(split + 1),
      };
    }
  }

  Future<void> _openFile(String name) async {
    final l10n = context.l10n;
    try {
      if (await _logExportFiles.invokeMethod<bool>(
            'openLogExport',
            entry.filePath,
          ) ==
          true) {
        return;
      }
      final preview = await _logExportFiles.invokeMapMethod<String, Object>(
        'previewLogExport',
        entry.filePath,
      );
      if (!mounted) return;
      final bytes = preview?['bytes'];
      if (bytes is! Uint8List) {
        showTopNotice(context, l10n.exportOpenFailed);
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dialog) => _AppDialog(
          title: Text(name),
          content: SingleChildScrollView(
            child: SelectableText(
              [
                utf8.decode(bytes, allowMalformed: true),
                if (preview?['truncated'] == true) l10n.exportPreviewTruncated,
              ].join('\n'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(MaterialLocalizations.of(dialog).closeButtonLabel),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) showTopNotice(context, l10n.exportOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filters = _filters();
    final pathName = p.basename(entry.filePath);
    final name =
        filters['name'] as String? ??
        (p.extension(pathName).toLowerCase() == '.${entry.format.toLowerCase()}'
            ? pathName
            : l10n.exportFileNameUnavailable);
    final selected = LogStatus.values
        .where((status) => status.name == filters['status'])
        .firstOrNull;
    final status = selected == null
        ? l10n.all
        : selected == LogStatus.confirmed
        ? (filters['includeExported'] == true || filters['session'] != null
              ? l10n.fieldExportReviewed
              : l10n.exportConfirmedPending)
        : _statusLabel(context, selected);
    final condition = [
      status,
      for (final (key, label) in [('band', l10n.band), ('mode', l10n.mode)])
        if (filters[key] case final String value when value.isNotEmpty)
          '$label $value',
      for (final (key, label) in [('from', l10n.fromDate), ('to', l10n.toDate)])
        if (DateTime.tryParse(filters[key] as String? ?? '') case final date?)
          '$label ${_formatLocalDateTime(date.toLocal()).substring(0, 10)}',
      if (filters['session'] case final String session when session.isNotEmpty)
        session,
    ].join(' · ');
    return ListTile(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      title: Text(name),
      subtitle: Text(
        [
          '${_formatLocalDateTime(entry.createdAt)} · ${entry.qsoCount} ${l10n.qsoCountUnit}',
          '${l10n.filterSummary} $condition',
        ].join('\n'),
      ),
      isThreeLine: true,
      leading: const Icon(Icons.history),
      trailing: FutureBuilder<bool>(
        future: _canOpen,
        builder: (context, snapshot) => snapshot.data == true
            ? IconButton(
                tooltip: l10n.exportOpenFile,
                icon: const Icon(Icons.open_in_new),
                onPressed: () => _openFile(name),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

class _FetchedModelTile extends StatelessWidget {
  const _FetchedModelTile({
    required this.model,
    required this.onSelectedChanged,
    required this.onCapabilitiesChanged,
  });

  final FetchedProviderModel model;
  final ValueChanged<bool> onSelectedChanged;
  final ValueChanged<Set<ModelCapability>> onCapabilitiesChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 12),
      decoration: BoxDecoration(
        color: model.selected
            ? theme.colorScheme.primary.withAlpha(12)
            : theme.colorScheme.surfaceContainerHighest.withAlpha(45),
        borderRadius: AppLayout.panelRadius,
        border: Border.all(
          color: model.selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: model.selected,
            onChanged: (value) => onSelectedChanged(value ?? false),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  model.id,
                  style: theme.textTheme.appCompactTitle.appMonospace,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final capability in ModelCapability.values)
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppLayout.primaryActionHeight,
                        ),
                        child: FilterChip(
                          key: ValueKey(
                            'model-capability-${model.id}-${capability.name}',
                          ),
                          label: Text(_capabilityLabel(context, capability)),
                          visualDensity: VisualDensity.compact,
                          selected: model.capabilities.contains(capability),
                          onSelected: (selected) {
                            final next = {...model.capabilities};
                            if (selected) {
                              next.add(capability);
                            } else {
                              next.remove(capability);
                            }
                            onCapabilitiesChanged(next);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSection extends StatelessWidget {
  const _CardSection({
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppLayout.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.appSectionTitle,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppLayout.groupGap),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _PlaceholderCard extends StatelessWidget {
  const _PlaceholderCard({
    required this.title,
    required this.text,
    required this.icon,
  });

  final String title;
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: title,
      children: [
        Row(
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ],
    );
  }
}

class _RetainedDataCard extends StatelessWidget {
  const _RetainedDataCard({
    required this.title,
    required this.text,
    required this.icon,
    required this.deleteLabel,
    this.onDelete,
  });

  final String title;
  final String text;
  final IconData icon;
  final String deleteLabel;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: title,
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: deleteLabel,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(child: SelectableText(text)),
          ],
        ),
      ],
    );
  }
}

class _RetainedTranscriptCard extends ConsumerWidget {
  const _RetainedTranscriptCard({
    required this.title,
    required this.segments,
    required this.otherCallsign,
    required this.deleteLabel,
    this.onDelete,
  });

  final String title;
  final List<TranscriptSegment> segments;
  final String otherCallsign;
  final String deleteLabel;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownCallsign = ref.watch(callsignProvider);
    return Card(
      child: ExpansionTile(
        key: const ValueKey('retained-transcript-expansion'),
        initiallyExpanded: false,
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.appSectionTitle,
              ),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: deleteLabel,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          for (var index = 0; index < segments.length; index += 1)
            if (!segments[index].isRadioReceptionProof)
              _TranscriptBubble(
                key: ValueKey('retained_${segments[index].id ?? index}'),
                segment: segments[index],
                ownCallsign: ownCallsign,
                otherCallsign: otherCallsign,
              ),
        ],
      ),
    );
  }
}

class _RetainedAudioCard extends StatelessWidget {
  const _RetainedAudioCard({
    required this.title,
    required this.path,
    required this.missingText,
    required this.isPlaying,
    required this.playLabel,
    required this.stopLabel,
    required this.deleteLabel,
    this.errorText,
    this.onPlayPressed,
    this.onDelete,
  });

  final String title;
  final String? path;
  final String missingText;
  final bool isPlaying;
  final String playLabel;
  final String stopLabel;
  final String deleteLabel;
  final String? errorText;
  final VoidCallback? onPlayPressed;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return _CardSection(
      title: title,
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: deleteLabel,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton.filledTonal(
              tooltip: isPlaying ? stopLabel : playLabel,
              onPressed: onPlayPressed,
              icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            Expanded(child: SelectableText(path ?? missingText)),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            errorText!,
            style: Theme.of(
              context,
            ).textTheme.appSupporting.copyWith(color: colorScheme.error),
          ),
        ],
      ],
    );
  }
}

class _DataCountTile extends StatelessWidget {
  const _DataCountTile({
    required this.icon,
    required this.label,
    required this.count,
  });

  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      trailing: Text(
        '$count',
        style: Theme.of(context).textTheme.appItemTitle.appTabular,
      ),
    );
  }
}

class _TwoColumnFields extends StatelessWidget {
  const _TwoColumnFields({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            constraints.maxWidth < 440 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.2;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final LogStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, status);
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      LogStatus.needsReview => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      LogStatus.confirmed => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      LogStatus.failed => (colors.errorContainer, colors.onErrorContainer),
      _ => (colors.surface, color),
    };
    return Chip(
      label: Text(_statusLabel(context, status)),
      side: BorderSide(color: color),
      backgroundColor: background,
      labelStyle: Theme.of(
        context,
      ).textTheme.appMetadata.copyWith(color: foreground),
    );
  }
}

class _ModelAssignmentSection extends StatelessWidget {
  const _ModelAssignmentSection({
    required this.title,
    required this.providers,
    required this.selectedProviderId,
    required this.models,
    required this.selectedModelId,
    required this.onProviderChanged,
    required this.onChanged,
  });

  final String title;
  final List<ProviderProfile> providers;
  final String? selectedProviderId;
  final List<AiModelOption> models;
  final String? selectedModelId;
  final ValueChanged<String?> onProviderChanged;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveModelId = models.any((model) => model.id == selectedModelId)
        ? selectedModelId
        : null;
    AiModelOption? selectedModel;
    for (final model in models) {
      if (model.id == effectiveModelId) {
        selectedModel = model;
        break;
      }
    }
    return _SettingsPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: selectedProviderId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: context.l10n.providerManagement,
            ),
            items: [
              for (final provider in providers)
                DropdownMenuItem(
                  value: provider.id,
                  child: Text(provider.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: providers.isEmpty ? null : onProviderChanged,
          ),
          const SizedBox(height: 14),
          if (models.isEmpty)
            Row(
              children: [
                const Icon(Icons.info_outline),
                const SizedBox(width: 12),
                Expanded(child: Text(context.l10n.noModelsSaved)),
              ],
            ),
          if (models.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              initialValue: effectiveModelId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.l10n.modelName),
              items: [
                for (final model in models)
                  DropdownMenuItem(
                    value: model.id,
                    child: Text(model.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: onChanged,
            ),
            if (selectedModel != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final capability in ModelCapability.values)
                    if (selectedModel.capabilities.contains(capability))
                      _CapabilityChip(capability: capability),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// 顶部短暂提示（替代默认底部 SnackBar）：更短、位置在页面顶部，用于保存成功等确认。
void showTopNotice(
  BuildContext context,
  String message, {
  Duration duration = const Duration(milliseconds: 1500),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopNotice(
      message: message,
      duration: duration,
      onDismissed: entry.remove,
    ),
  );
  overlay.insert(entry);
}

class _TopNotice extends StatefulWidget {
  const _TopNotice({
    required this.message,
    required this.duration,
    required this.onDismissed,
  });

  final String message;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_TopNotice> createState() => _TopNoticeState();
}

class _TopNoticeState extends State<_TopNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _hideTimer;
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _hideTimer = Timer(widget.duration, () {
      _controller.reverse().whenComplete(() {
        if (!_removed) {
          _removed = true;
          widget.onDismissed();
        }
      });
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: FadeTransition(
            opacity: _controller,
            child: Padding(
              padding: const EdgeInsets.only(top: 12, left: 16, right: 16),
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(10),
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    widget.message,
                    style: theme.textTheme.appBody.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({required this.capability});

  final ModelCapability capability;

  @override
  Widget build(BuildContext context) {
    final color = _capabilityColor(context);
    return Chip(
      label: Text(_capabilityLabel(context, capability)),
      visualDensity: VisualDensity.compact,
      backgroundColor: color.withAlpha(18),
      side: BorderSide(color: color.withAlpha(88)),
      shape: const RoundedRectangleBorder(
        borderRadius: AppLayout.capsuleRadius,
      ),
      labelStyle: Theme.of(
        context,
      ).textTheme.appMicroLabel.copyWith(color: color),
      padding: const EdgeInsets.symmetric(horizontal: 2),
    );
  }
}

class _EquipmentSelector extends ConsumerWidget {
  const _EquipmentSelector({
    required this.selectedEquipment,
    required this.onSelected,
  });

  final StationEquipment? selectedEquipment;
  final ValueChanged<StationEquipment?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final equipmentState = ref.watch(stationEquipmentProvider);
    final equipment = equipmentState.maybeWhen(
      data: (v) => v,
      orElse: () => const <StationEquipment>[],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DropdownButtonFormField<StationEquipment?>(
            initialValue: selectedEquipment,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.selectEquipment,
              prefixIcon: const Icon(Icons.radio),
            ),
            items: [
              DropdownMenuItem<StationEquipment?>(
                value: null,
                child: Text(l10n.selectEquipment),
              ),
              for (final eq in equipment)
                DropdownMenuItem<StationEquipment?>(
                  value: eq,
                  child: Text(eq.name),
                ),
            ],
            onChanged: onSelected,
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: l10n.addEquipment,
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const StationEquipmentScreen(),
            ),
          ),
        ),
      ],
    );
  }
}

// 天线下拉：选项来自所有已配置设备的天线（去重）；当前值不在选项中则自动并入。
class _AntennaDropdown extends ConsumerWidget {
  const _AntennaDropdown({required this.controller, this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final equipment = ref
        .watch(stationEquipmentProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <StationEquipment>[]);
    final antennas = equipment
        .map((e) => e.antenna)
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList();
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: l10n.antenna,
        prefixIcon: const Icon(Icons.cell_tower),
        suffixIcon: antennas.isEmpty
            ? null
            : PopupMenuButton<String>(
                onSelected: (value) {
                  controller.text = value;
                  onChanged?.call(value);
                },
                itemBuilder: (_) => [
                  for (final antenna in antennas)
                    PopupMenuItem(value: antenna, child: Text(antenna)),
                ],
              ),
      ),
    );
  }
}

class _PowerDropdown extends StatelessWidget {
  const _PowerDropdown({
    required this.controller,
    required this.powerOptions,
    required this.onChanged,
    required this.onSelected,
  });

  final TextEditingController controller;
  final List<String> powerOptions;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: l10n.power,
        prefixIcon: const Icon(Icons.electrical_services),
        suffixIcon: powerOptions.isEmpty
            ? null
            : PopupMenuButton<String>(
                onSelected: onSelected,
                itemBuilder: (_) => [
                  for (final option in powerOptions)
                    PopupMenuItem(
                      value: option,
                      child: Text(_powerOptionLabel(option)),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ReviewField extends StatelessWidget {
  const _ReviewField({
    required this.label,
    required this.controller,
    this.requiredField = false,
    this.maxLines = 1,
    this.needsReview = false,
    this.sourceText,
    this.onReviewed,
    this.onChanged,
    this.errorText,
  });

  final String label;
  final TextEditingController controller;
  final bool requiredField;
  final int maxLines;
  final bool needsReview;
  final String? sourceText;
  final VoidCallback? onReviewed;
  final ValueChanged<String>? onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return _FieldReviewFrame(
      needsReview: needsReview,
      sourceText: sourceText,
      onReviewed: requiredField && controller.text.trim().isEmpty
          ? null
          : onReviewed,
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: requiredField ? '$label *' : label,
          errorText: errorText,
        ),
      ),
    );
  }
}

class _FieldReviewFrame extends StatelessWidget {
  const _FieldReviewFrame({
    required this.child,
    this.needsReview = false,
    this.sourceText,
    this.onReviewed,
  });

  final Widget child;
  final bool needsReview;
  final String? sourceText;
  final VoidCallback? onReviewed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final source = sourceText?.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: AppLayout.groupGap),
      padding: needsReview
          ? const EdgeInsets.all(AppLayout.groupGap)
          : EdgeInsets.zero,
      decoration: needsReview
          ? BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: AppLayout.panelRadius,
              border: Border.all(color: colors.secondary),
            )
          : const BoxDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Keep the input mounted when editing removes the review highlight.
          Theme(
            data: needsReview && colors.brightness == Brightness.dark
                ? theme.copyWith(
                    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                      enabledBorder: const OutlineInputBorder(
                        borderRadius: AppLayout.controlRadius,
                        borderSide: BorderSide(color: darkReviewFieldOutline),
                      ),
                    ),
                  )
                : theme,
            child: child,
          ),
          if (needsReview) ...[
            const SizedBox(height: 8),
            Text(
              onReviewed == null
                  ? context.l10n.reviewFillField
                  : context.l10n.reviewRequired,
              style: Theme.of(context).textTheme.appMetadata.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
            if (source?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Text(
                context.l10n.reviewSourceExcerpt(source!),
                style: Theme.of(context).textTheme.appSupporting.copyWith(
                  color: colors.onSecondaryContainer,
                ),
              ),
            ],
            if (onReviewed != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onReviewed,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, AppLayout.primaryActionHeight),
                  ),
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(context.l10n.confirmFieldCorrect),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

String? _blankToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

List<FetchedProviderModel> _presetModelsFor(ProviderDescriptor descriptor) {
  return [
    for (final model in descriptor.presetModels)
      FetchedProviderModel(
        id: model.name,
        capabilities: {...model.capabilities},
      ),
  ];
}

List<FetchedProviderModel> _mergeFetchedModels(
  List<FetchedProviderModel> existing,
  List<FetchedProviderModel> incoming,
) {
  final byId = {for (final model in existing) model.id: model};
  for (final model in incoming) {
    byId.putIfAbsent(model.id, () => model);
  }
  return byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
}

Future<bool> _confirmDestructiveAction(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  await HapticFeedback.heavyImpact();
  if (!context.mounted) return false;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => _AppDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            MaterialLocalizations.of(dialogContext).cancelButtonLabel,
          ),
        ),
        FilledButton(
          style: _dangerDialogAction(dialogContext),
          onPressed: () {
            HapticFeedback.selectionClick();
            Navigator.of(dialogContext).pop(true);
          },
          child: Text(context.l10n.delete),
        ),
      ],
    ),
  );
  return result ?? false;
}

String _formatLocalDateTime(DateTime value) {
  return '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

String _captureWarningLabel(BuildContext context, String warning) {
  final l10n = context.l10n;
  return switch (warning) {
    'streaming_not_configured' => l10n.streamingAdapterNotConfigured,
    'streaming_connection_failed' => l10n.streamingConnectionFailed,
    'no_streaming_transcript' => l10n.noStreamingTranscriptProduced,
    'recording_local_fallback' => l10n.recordingLocalFallback,
    'vrn76_realtime_permission_needed' => l10n.vrn76RealtimePermissionNeeded,
    'vrn76_station_cloud_disabled' => l10n.vrn76StationCloudDisabled,
    'vrn76_local_mode_selected' => l10n.vrn76LocalModeSelected,
    _ => warning,
  };
}

String _transcriptSpeakerLabel(
  BuildContext context,
  TranscriptSpeaker speaker,
) {
  final l10n = context.l10n;
  return switch (speaker) {
    TranscriptSpeaker.unknown => l10n.unknownStation,
    TranscriptSpeaker.other => l10n.otherStation,
    TranscriptSpeaker.self => l10n.myStation,
    TranscriptSpeaker.channelReceive => l10n.radioChannelReceive,
    TranscriptSpeaker.radioUncertain => l10n.radioUncertainSpeaker,
    TranscriptSpeaker.localTransmit => l10n.radioLocalTransmit,
  };
}

String _transcriptSpeakerDisplayLabel(
  BuildContext context,
  TranscriptSpeaker speaker, {
  required String ownCallsign,
  required String otherCallsign,
}) {
  final label = _transcriptSpeakerLabel(context, speaker);
  final callsign = switch (speaker) {
    TranscriptSpeaker.unknown ||
    TranscriptSpeaker.channelReceive ||
    TranscriptSpeaker.radioUncertain ||
    TranscriptSpeaker.localTransmit => '',
    TranscriptSpeaker.other => otherCallsign.trim().toUpperCase(),
    TranscriptSpeaker.self => ownCallsign.trim().toUpperCase(),
  };
  return callsign.isEmpty ? label : '$label · $callsign';
}

String _radioOrSpeakerLabel(BuildContext context, TranscriptSegment turn) {
  final label = _transcriptSpeakerLabel(context, turn.speaker);
  final call = radioReportedCallsign(turn);
  return call == null ? label : '$label · $call';
}

String _formatSpeechDuration(Duration? duration) {
  if (duration == null) {
    return '--"';
  }
  return '${(duration.inMilliseconds / 1000).toStringAsFixed(1)}"';
}

String _formatSpeechTimeline(TranscriptSegment segment) {
  final startOffset = segment.startOffset;
  final endOffset = segment.endOffset;
  if (startOffset == null || endOffset == null) {
    return _formatSpeechDuration(segment.duration);
  }
  return _formatSpeechWindow(startOffset, endOffset);
}

String _formatSpeechWindow(Duration startOffset, Duration endOffset) {
  final startSeconds = (startOffset.inMilliseconds / 1000).toStringAsFixed(1);
  final endSeconds = (endOffset.inMilliseconds / 1000).toStringAsFixed(1);
  return '$startSeconds–${endSeconds}s';
}

String _errorLabel(BuildContext context, String error) {
  final l10n = context.l10n;
  final code = error.startsWith('Bad state: ')
      ? error.substring('Bad state: '.length)
      : error;
  if (code.startsWith('transcription_request_failed:')) {
    final statusCode = code.split(':').last.trim();
    return '${l10n.transcriptionRequestFailed}: $statusCode';
  }
  if (code.startsWith('structuring_request_failed:')) {
    final statusCode = code.split(':').last.trim();
    return '${l10n.structuringRequestFailed}: $statusCode';
  }
  if (code.startsWith('model_list_request_failed:')) {
    final parts = code.split(':');
    final statusCode = parts.length > 1 ? parts[1].trim() : '';
    return '${l10n.modelListRequestFailed}: $statusCode';
  }
  if (code.startsWith('model_list_all_candidates_failed:')) {
    return l10n.modelListAllCandidatesFailed;
  }
  if (code.startsWith('provider_without_asr')) {
    return l10n.providerWithoutAsr;
  }
  if (code.startsWith('connection_test_failed')) {
    final statusCode = code.split(':').last.trim();
    return '${l10n.connectionTestFailed}: $statusCode';
  }
  return switch (code) {
    'vrn76_not_connected' => l10n.vrn76NotConnected,
    'local_asr_unsupported' => l10n.localAsrUnsupported,
    'local_asr_missing' => l10n.localAsrMissing,
    'local_asr_corrupt' => l10n.localAsrCorrupt,
    'local_asr_busy' => l10n.localAsrBusy,
    'local_asr_space' => l10n.localAsrSpace,
    'local_asr_download_failed' => l10n.localAsrDownloadFailed,
    'local_asr_download_timeout' => l10n.localAsrDownloadTimeout,
    'local_asr_download_dns' => l10n.localAsrDownloadDns,
    'local_asr_download_tls' => l10n.localAsrDownloadTls,
    'local_asr_download_http' ||
    'local_asr_download_redirect' => l10n.localAsrDownloadSource,
    'local_asr_storage' => l10n.localAsrStorage,
    'local_asr_cancelled' => l10n.localAsrCancelled,
    'local_asr_audio' => l10n.localAsrAudio,
    'local_asr_audio_missing' => l10n.audioFileMissing,
    'local_asr_too_long' => l10n.localAsrTooLong,
    'local_asr_empty' => l10n.localAsrEmpty,
    'local_asr_failed' => l10n.localAsrFailed,
    'base_url_required' => l10n.baseUrlRequired,
    'model_list_empty' => l10n.modelListEmpty,
    'microphone_permission_denied' => l10n.microphonePermissionDenied,
    'recording_visible_required' => l10n.recordingStartVisible,
    'recording_foreground_unavailable' => l10n.recordingServiceUnavailable,
    'recording_input_unavailable' => l10n.recordingInputUnavailable,
    'recording_microphone_silenced' => l10n.recordingMicrophoneSilenced,
    'recording_radio_interrupted' => l10n.recordingRadioInterrupted,
    'recording_storage_failed' => l10n.recordingStorageError,
    'no_transcription_model_assigned' => l10n.noTranscriptionModelAssigned,
    'assigned_transcription_provider_missing' =>
      l10n.assignedTranscriptionProviderMissing,
    'transcription_model_without_speech' =>
      l10n.transcriptionModelWithoutSpeech,
    'provider_not_openai_compatible_http' =>
      l10n.providerNotOpenAiCompatibleHttp,
    'audio_file_missing' => l10n.audioFileMissing,
    'no_streaming_transcript' => l10n.noStreamingTranscriptProduced,
    'streaming_connection_closed' => l10n.streamingConnectionClosed,
    'transcription_response_missing_text' =>
      l10n.transcriptionResponseMissingText,
    'assigned_structuring_provider_missing' =>
      l10n.assignedStructuringProviderMissing,
    'structuring_model_without_capability' =>
      l10n.structuringModelWithoutCapability,
    'structuring_response_missing_json' => l10n.structuringResponseMissingJson,
    'required_qso_fields_missing' => l10n.requiredFieldsMissing,
    _ => error,
  };
}

IconData _logbookUploadIcon(LogbookUploadStatus? status) {
  return switch (status) {
    LogbookUploadStatus.pending => Icons.hourglass_empty,
    LogbookUploadStatus.succeeded => Icons.check_circle_outline,
    LogbookUploadStatus.failed => Icons.error_outline,
    LogbookUploadStatus.stale => Icons.edit_note,
    null => Icons.cloud_upload_outlined,
  };
}

String _logbookUploadStatusLabel(
  BuildContext context,
  LogbookUploadStatus? status,
) {
  final l10n = context.l10n;
  return switch (status) {
    LogbookUploadStatus.pending => l10n.qrzBatchUnknown,
    LogbookUploadStatus.succeeded => l10n.uploadSucceeded,
    LogbookUploadStatus.failed => l10n.failed,
    LogbookUploadStatus.stale => l10n.logbookUploadStale,
    null => l10n.notUploaded,
  };
}

String _capabilityLabel(BuildContext context, ModelCapability capability) {
  final l10n = context.l10n;
  return switch (capability) {
    ModelCapability.speech => l10n.speech,
    ModelCapability.streaming => l10n.streaming,
    ModelCapability.text => l10n.text,
    ModelCapability.structuring => l10n.structuring,
  };
}

Color _capabilityColor(BuildContext context) =>
    Theme.of(context).colorScheme.tertiary;

String _statusLabel(BuildContext context, LogStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    LogStatus.draft => l10n.draft,
    LogStatus.needsReview => l10n.needsReview,
    LogStatus.confirmed => l10n.confirmed,
    LogStatus.exported => l10n.exported,
    LogStatus.failed => l10n.failed,
  };
}

Color _statusColor(BuildContext context, LogStatus status) {
  final osc = Theme.of(context).extension<OscilloscopeColors>()!;
  return switch (status) {
    LogStatus.draft => osc.statusDraft,
    LogStatus.needsReview => osc.statusReview,
    LogStatus.confirmed => osc.statusConfirmed,
    LogStatus.exported => osc.statusExported,
    LogStatus.failed => osc.statusFailed,
  };
}

String _formatDate(DateTime d) {
  final y = d.year.toString();
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

String _formatDateTime(DateTime d) {
  final date = _formatDate(d);
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '$date $hh:$mm';
}

DateTime? _inclusiveDateEnd(DateTime? date) {
  if (date == null) {
    return null;
  }
  return parseFilterEndDate(_formatDate(date));
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.value,
    required this.onPick,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final VoidCallback? onClear;

  Future<void> _open(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && context.mounted) {
      onPick(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final clear = onClear;
    return GestureDetector(
      onTap: () => _open(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: clear == null
              ? const Icon(Icons.event, size: 18)
              : IconButton(
                  tooltip: l10n.clearFilters,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: clear,
                ),
        ),
        child: Text(value == null ? l10n.all : _formatDate(value!)),
      ),
    );
  }
}

class _BandDropdown extends StatelessWidget {
  const _BandDropdown({
    required this.value,
    required this.onChanged,
    this.includeAll = false,
    this.helperText,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final bool includeAll;
  final String? helperText;

  static const _bands = <String>[
    '160m',
    '80m',
    '60m',
    '40m',
    '30m',
    '20m',
    '17m',
    '15m',
    '12m',
    '10m',
    '6m',
    '4m',
    '2m',
    '1.25m',
    '70cm',
    '33cm',
    '23cm',
  ];

  @override
  Widget build(BuildContext context) {
    final currentValue = _dropdownValue(value);
    final bands = _dropdownOptions(_bands, currentValue);
    return DropdownButtonFormField<String>(
      initialValue: currentValue,
      decoration: InputDecoration(
        labelText: context.l10n.band,
        helperText: helperText,
      ),
      hint: includeAll ? Text(context.l10n.all) : null,
      isExpanded: true,
      items: [
        if (includeAll)
          DropdownMenuItem<String>(value: null, child: Text(context.l10n.all)),
        for (final band in bands)
          DropdownMenuItem(
            value: band,
            child: Text(band, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _ModeDropdown extends StatelessWidget {
  const _ModeDropdown({
    required this.value,
    required this.onChanged,
    this.includeAll = false,
    this.requiredField = false,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final bool includeAll;
  final bool requiredField;

  static const _modes = <String>[
    'CW',
    'SSB',
    'LSB',
    'USB',
    'FM',
    'AM',
    'RTTY',
    'PSK31',
    'FT8',
    'FT4',
    'MFSK16',
    'DV',
  ];

  @override
  Widget build(BuildContext context) {
    final currentValue = _dropdownValue(value);
    final modes = _dropdownOptions(_modes, currentValue);
    return DropdownButtonFormField<String>(
      initialValue: currentValue,
      decoration: InputDecoration(
        labelText: requiredField ? '${context.l10n.mode} *' : context.l10n.mode,
      ),
      hint: includeAll ? Text(context.l10n.all) : null,
      isExpanded: true,
      items: [
        if (includeAll)
          DropdownMenuItem<String>(value: null, child: Text(context.l10n.all)),
        for (final mode in modes)
          DropdownMenuItem(
            value: mode,
            child: Text(mode, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

String? _dropdownValue(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

List<String> _dropdownOptions(List<String> defaults, String? value) {
  if (value == null || defaults.contains(value)) {
    return defaults;
  }
  return [...defaults, value];
}
