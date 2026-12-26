import 'package:flutter/material.dart';

import 'qso_activation.dart';
import 'qso_contest.dart';
import 'qso_geography.dart';
import 'qso_satellite.dart';

enum AppLocaleMode { system, zh, en }

enum TranscriptionMode {
  streaming,
  afterQso,
  localAfterQso,
  recordOnly;

  bool get keepsAudioOnDevice => this == localAfterQso || this == recordOnly;
}

enum FailureHandling { alert, silent }

enum LogStatus { draft, needsReview, confirmed, exported, failed }

enum RecordingStatus {
  capturing,
  pending,
  finishingRealtime,
  queued,
  processingCloud,
  failed,
}

enum LiveRecognitionStatus { connecting, live, unavailable, local }

enum StationProfileKind { preset, frequency, repeater }

class StationParameters {
  const StationParameters({
    this.name = '',
    this.frequency = '',
    this.mode = '',
    this.power = '',
    this.location = '',
    this.kind = StationProfileKind.preset,
    this.activation,
    this.satellite,
    this.contest,
  });

  factory StationParameters.fromJson(Object? value) {
    final map = value as Map<String, dynamic>;
    return StationParameters(
      name: map['name'] as String,
      frequency: map['frequency'] as String,
      mode: map['mode'] as String,
      power: map['power'] as String,
      location: map['location'] as String,
      kind: StationProfileKind.values.byName(map['kind'] as String),
      activation: StationActivation.fromJson(map['activation']),
      satellite: SatelliteContact.fromJson(map['satellite']),
      contest: WpxContest.fromJson(map['contest']),
    );
  }

  final String name;
  final String frequency;
  final String mode;
  final String power;
  final String location;
  final StationProfileKind kind;
  final StationActivation? activation;
  final SatelliteContact? satellite;
  final WpxContest? contest;

  bool get hasTemplate =>
      activation != null || contest != null || satellite != null;

  String get contactMode => contest == null ? mode : 'SSB';

  String get displayName => [
    if (name.trim().isNotEmpty) name,
    if (activation case final value?) value.program.label,
    ?activation?.number,
    if (satellite case final value? when value.name.isNotEmpty) value.name,
    if (contest case final value?) '${value.year} CQ WPX SSB',
  ].join(' · ');

  Map<String, Object?> toJson() => {
    'name': name,
    'frequency': frequency,
    'mode': mode,
    'power': power,
    'location': location,
    'kind': kind.name,
    if (activation != null) 'activation': activation!.toJson(),
    if (satellite != null) 'satellite': satellite!.toJson(),
    if (contest != null) 'contest': contest!.toJson(),
  };

  StationParameters withScenario({
    StationActivation? activation,
    WpxContest? contest,
    SatelliteContact? satellite,
  }) => StationParameters(
    name: name,
    frequency: frequency,
    mode: mode,
    power: power,
    location: location,
    kind: kind,
    activation: activation,
    contest: contest,
    satellite: satellite,
  );

  StationParameters withActivation(StationActivation? value) =>
      withScenario(activation: value);

  StationParameters apply(StationParameters profile) {
    if (profile.kind == StationProfileKind.preset) {
      return profile.withScenario(
        activation: activation,
        contest: contest,
        satellite: satellite,
      );
    }
    return StationParameters(
      name: name,
      frequency: profile.frequency,
      mode: profile.mode.isEmpty ? mode : profile.mode,
      power: power,
      location: location,
      activation: activation,
      satellite: satellite,
      contest: contest,
    );
  }
}

class StationSession {
  const StationSession({
    required this.id,
    required this.startedAt,
    required this.parameters,
    required this.allowCloud,
    this.endedAt,
  });

  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final StationParameters parameters;
  final bool allowCloud;

  QsoDraft newContact(DateTime time, {bool manual = false}) {
    const blank = QsoField(value: '', confidence: 0.2);
    QsoField<String> snapshot(String value) =>
        value.isEmpty ? blank : QsoField(value: value, reviewed: true);
    return QsoDraft(
      callsign: blank,
      dateTime: QsoField(value: time, reviewed: true),
      band: blank,
      frequency: snapshot(parameters.frequency),
      mode: snapshot(parameters.contactMode),
      power: parameters.power.isEmpty ? null : snapshot(parameters.power),
      sentRst: blank,
      receivedRst: blank,
      status: manual ? LogStatus.needsReview : LogStatus.draft,
      manualEntry: manual,
      recordedAt: time,
      stationSessionId: id,
      stationLocation: parameters.location,
      mapDetails: QsoMapDetails.forActivation(parameters.activation),
      satellite: parameters.satellite,
      contestExchange: parameters.contest == null
          ? null
          : const ContestExchange(),
    );
  }
}

enum ExternalLogbook { qrz }

enum LogbookUploadStatus { pending, succeeded, failed, stale }

enum ModelCapability { speech, streaming, text, structuring }

enum ModelAssignmentTask {
  transcription,
  transcriptionStreaming,
  structuring;

  ModelCapability get capability => switch (this) {
    transcription => ModelCapability.speech,
    transcriptionStreaming => ModelCapability.streaming,
    structuring => ModelCapability.structuring,
  };
}

// Radio lanes describe the signal; they never identify a speaker by themselves.
enum TranscriptSpeaker {
  unknown,
  other,
  self,
  channelReceive,
  radioUncertain,
  localTransmit,
}

enum QsoFieldKey {
  callsign,
  dateTime,
  band,
  frequency,
  mode,
  sentRst,
  receivedRst,
  name,
  qth,
  notes,
  rig,
  antenna,
  power,
}

extension AppLocaleModeX on AppLocaleMode {
  Locale? get locale {
    return switch (this) {
      AppLocaleMode.system => null,
      AppLocaleMode.zh => const Locale('zh'),
      AppLocaleMode.en => const Locale('en'),
    };
  }
}

class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.name,
    required this.type,
    required this.hasApiKey,
    this.baseUrl,
  });

  final String id;
  final String name;
  final String type;
  final bool hasApiKey;
  final String? baseUrl;
}

class AiModelOption {
  const AiModelOption({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.name,
    required this.capabilities,
    this.enabled = true,
  });

  final String id;
  final String providerId;
  final String providerName;
  final String name;
  final Set<ModelCapability> capabilities;
  final bool enabled;

  bool supports(ModelCapability capability) =>
      capabilities.contains(capability);
}

class QsoField<T> {
  const QsoField({
    required this.value,
    this.confidence = 1,
    this.userEdited = false,
    this.reviewed = false,
    this.sourceText,
  });

  final T value;
  final double confidence;
  final bool userEdited;
  final bool reviewed;
  final String? sourceText;

  bool get needsReview => confidence < 0.75 && !userEdited && !reviewed;

  QsoField<T> copyWith({
    T? value,
    double? confidence,
    bool? userEdited,
    bool? reviewed,
    String? sourceText,
  }) {
    return QsoField<T>(
      value: value ?? this.value,
      confidence: confidence ?? this.confidence,
      userEdited: userEdited ?? this.userEdited,
      reviewed: reviewed ?? this.reviewed,
      sourceText: sourceText ?? this.sourceText,
    );
  }
}

class AdifDetails {
  const AdifDetails({
    required this.sourceFingerprint,
    this.minutePrecision = false,
    this.submode,
    this.contactRig,
    this.stationCallsign,
  });

  final String sourceFingerprint;
  final bool minutePrecision;
  final String? submode;
  final String? contactRig;
  final String? stationCallsign;
}

typedef RecordingRange = ({int startMs, int endMs, int durationMs});

class QsoDraft {
  const QsoDraft({
    this.id,
    required this.callsign,
    required this.dateTime,
    required QsoField<String> band,
    required QsoField<String> frequency,
    required QsoField<String> mode,
    required this.sentRst,
    required this.receivedRst,
    required this.status,
    this.name,
    this.qth,
    this.notes,
    this.rig,
    this.antenna,
    this.power,
    this.audioPath,
    this.vrn76Audio = false,
    this.originalAudioDeleted = false,
    this.rawTranscript,
    this.locallyTranscribed = false,
    this.transcriptSegments = const [],
    this.errorMessage,
    this.updatedAt,
    this.fmoRelayUid,
    this.fmoRelayName,
    this.recordingStatus,
    this.recordingInterrupted = false,
    this.manualEntry = false,
    this.stationSessionId,
    this.stationLocation,
    this.recordedAt,
    this.adifDetails,
    this.mapDetails = const QsoMapDetails(),
    this.satellite,
    this.recordingRange,
    this.recordingGroupId,
    this.contestExchange,
  }) : _band = band,
       _frequency = frequency,
       _mode = mode;

  final String? id;
  final QsoField<String> callsign;
  final QsoField<DateTime?> dateTime;
  final QsoField<String> _band;
  final QsoField<String> _frequency;
  final QsoField<String> _mode;

  // The indexed radio fields describe local transmission for a satellite QSO.
  QsoField<String> get band =>
      _satelliteField(satellite?.uplink.effectiveBand, _band);
  QsoField<String> get frequency =>
      _satelliteField(satellite?.uplink.frequency, _frequency);
  QsoField<String> get mode => _satelliteField(satellite?.uplink.mode, _mode);
  String? get radioSubmode {
    final value = satellite == null
        ? adifDetails?.submode
        : satellite!.uplink.submode;
    return value == null || value.isEmpty ? null : value;
  }

  QsoField<String> _satelliteField(String? value, QsoField<String> fallback) =>
      value == null ? fallback : QsoField(value: value, reviewed: true);
  final QsoField<String> sentRst;
  final QsoField<String> receivedRst;
  final LogStatus status;
  final QsoField<String>? name;
  final QsoField<String>? qth;
  final QsoField<String>? notes;
  final QsoField<String>? rig;
  final QsoField<String>? antenna;
  final QsoField<String>? power;
  final String? audioPath;
  final bool vrn76Audio;
  final bool originalAudioDeleted;
  final String? rawTranscript;
  final bool locallyTranscribed;
  final List<TranscriptSegment> transcriptSegments;
  final DateTime? updatedAt;
  final String? fmoRelayUid;
  final String? fmoRelayName;
  final RecordingStatus? recordingStatus;
  final bool recordingInterrupted;
  final bool manualEntry;
  final String? stationSessionId;
  final String? stationLocation;
  final DateTime? recordedAt;
  final AdifDetails? adifDetails;
  final QsoMapDetails mapDetails;
  final SatelliteContact? satellite;
  final ContestExchange? contestExchange;

  /// A window into a shared original recording, in original audio coordinates.
  final RecordingRange? recordingRange;

  /// Identifies the parts created by splitting a single QSO.
  final String? recordingGroupId;

  bool get isFmo => fmoRelayUid != null;

  bool get canJoinStationAudio =>
      stationSessionId != null &&
      audioPath != null &&
      recordingRange == null &&
      status != LogStatus.confirmed &&
      status != LogStatus.exported &&
      recordingStatus != RecordingStatus.capturing &&
      recordingStatus != RecordingStatus.finishingRealtime &&
      recordingStatus != RecordingStatus.queued &&
      recordingStatus != RecordingStatus.processingCloud;

  bool canJoinFollowing(QsoDraft next) =>
      canJoinStationAudio &&
      next.canJoinStationAudio &&
      !next.hasOperatorEdits &&
      satellite?.radioSetup == next.satellite?.radioSetup;

  bool get hasOperatorEdits =>
      satellite?.edited == true ||
      contestExchange?.edited == true ||
      mapDetails.fieldActivityEdited ||
      mapDetails.contactPota != null ||
      mapDetails.contactSota != null ||
      dateTime.userEdited ||
      [
        callsign,
        band,
        frequency,
        mode,
        sentRst,
        receivedRst,
        name,
        qth,
        notes,
        rig,
        antenna,
        power,
      ].any((field) => field?.userEdited == true) ||
      [
        callsign,
        sentRst,
        receivedRst,
        name,
        qth,
        notes,
        rig,
        antenna,
      ].any((field) => field?.reviewed == true);

  /// 处理提示（不持久化到数据库）。
  final String? errorMessage;

  bool get hasRequiredFields {
    final hasFrequency = frequency.value.trim().isNotEmpty;
    final hasRadio =
        (!manualEntry || contestExchange != null || hasFrequency) &&
        ((hasFrequency || band.value.trim().isNotEmpty) &&
            mode.value.trim().isNotEmpty);
    return callsign.value.trim().isNotEmpty &&
        dateTime.value != null &&
        (isFmo
            ? !manualEntry || contestExchange != null || hasFrequency
            : (satellite != null || hasRadio) &&
                  sentRst.value.trim().isNotEmpty &&
                  receivedRst.value.trim().isNotEmpty);
  }

  bool get hasUnreviewedFields =>
      _stringFieldNeedsReview(callsign) ||
      (dateTime.value != null && dateTime.needsReview) ||
      _stringFieldNeedsReview(band) ||
      _stringFieldNeedsReview(frequency) ||
      _stringFieldNeedsReview(mode) ||
      _stringFieldNeedsReview(sentRst) ||
      _stringFieldNeedsReview(receivedRst) ||
      _optionalFieldNeedsReview(name) ||
      _optionalFieldNeedsReview(qth) ||
      _optionalFieldNeedsReview(notes) ||
      _optionalFieldNeedsReview(rig) ||
      _optionalFieldNeedsReview(antenna) ||
      _optionalFieldNeedsReview(power);

  QsoDraft copyWith({
    String? id,
    QsoField<String>? callsign,
    QsoField<DateTime?>? dateTime,
    QsoField<String>? band,
    QsoField<String>? frequency,
    QsoField<String>? mode,
    QsoField<String>? sentRst,
    QsoField<String>? receivedRst,
    LogStatus? status,
    QsoField<String>? name,
    QsoField<String>? qth,
    QsoField<String>? notes,
    QsoField<String>? rig,
    QsoField<String>? antenna,
    QsoField<String>? power,
    String? audioPath,
    bool? vrn76Audio,
    bool? originalAudioDeleted,
    String? rawTranscript,
    bool? locallyTranscribed,
    List<TranscriptSegment>? transcriptSegments,
    String? errorMessage,
    DateTime? updatedAt,
    String? fmoRelayUid,
    String? fmoRelayName,
    RecordingStatus? recordingStatus,
    bool? recordingInterrupted,
    bool clearRecordingStatus = false,
    bool clearAudioPath = false,
    bool clearRawTranscript = false,
    bool clearErrorMessage = false,
    bool clearName = false,
    bool clearQth = false,
    bool clearNotes = false,
    bool clearRig = false,
    bool clearAntenna = false,
    bool clearPower = false,
    AdifDetails? adifDetails,
    QsoMapDetails? mapDetails,
    SatelliteContact? satellite,
    bool clearSatellite = false,
    DateTime? recordedAt,
    RecordingRange? recordingRange,
    String? recordingGroupId,
    bool clearRecordingRange = false,
    ContestExchange? contestExchange,
  }) {
    final resolvedAudioPath = clearAudioPath
        ? null
        : audioPath ?? this.audioPath;
    final sourceSegments = clearRawTranscript
        ? const <TranscriptSegment>[]
        : transcriptSegments ?? this.transcriptSegments;
    final resolvedSegments = [
      for (final segment in sourceSegments)
        if (resolvedAudioPath == null)
          segment.copyWith(clearAudioPath: true)
        else
          segment.copyWith(audioPath: resolvedAudioPath),
    ];
    return QsoDraft(
      id: id ?? this.id,
      callsign: callsign ?? this.callsign,
      dateTime: dateTime ?? this.dateTime,
      band: band ?? _band,
      frequency: frequency ?? _frequency,
      mode: mode ?? _mode,
      sentRst: sentRst ?? this.sentRst,
      receivedRst: receivedRst ?? this.receivedRst,
      status: status ?? this.status,
      name: clearName ? null : name ?? this.name,
      qth: clearQth ? null : qth ?? this.qth,
      notes: clearNotes ? null : notes ?? this.notes,
      rig: clearRig ? null : rig ?? this.rig,
      antenna: clearAntenna ? null : antenna ?? this.antenna,
      power: clearPower ? null : power ?? this.power,
      audioPath: resolvedAudioPath,
      vrn76Audio: vrn76Audio ?? this.vrn76Audio,
      originalAudioDeleted: originalAudioDeleted ?? this.originalAudioDeleted,
      rawTranscript: clearRawTranscript
          ? null
          : rawTranscript ?? this.rawTranscript,
      locallyTranscribed:
          !clearRawTranscript &&
          (locallyTranscribed ?? this.locallyTranscribed),
      transcriptSegments: resolvedSegments,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
      updatedAt: updatedAt ?? this.updatedAt,
      fmoRelayUid: fmoRelayUid ?? this.fmoRelayUid,
      fmoRelayName: fmoRelayName ?? this.fmoRelayName,
      recordingStatus: clearRecordingStatus
          ? null
          : recordingStatus ?? this.recordingStatus,
      recordingInterrupted: recordingInterrupted ?? this.recordingInterrupted,
      manualEntry: manualEntry,
      stationSessionId: stationSessionId,
      stationLocation: stationLocation,
      adifDetails: adifDetails ?? this.adifDetails,
      mapDetails: mapDetails ?? this.mapDetails,
      satellite: clearSatellite ? null : satellite ?? this.satellite,
      contestExchange: contestExchange ?? this.contestExchange,
      recordedAt: recordedAt ?? this.recordedAt,
      recordingRange: clearRecordingRange
          ? null
          : recordingRange ?? this.recordingRange,
      recordingGroupId: clearRecordingRange
          ? null
          : recordingGroupId ?? this.recordingGroupId,
    );
  }

  static bool _stringFieldNeedsReview(QsoField<String> field) {
    return field.needsReview &&
        (field.value.trim().isNotEmpty ||
            (field.sourceText?.trim().isNotEmpty ?? false));
  }

  static bool _optionalFieldNeedsReview(QsoField<String>? field) {
    return field != null && _stringFieldNeedsReview(field);
  }
}

class QsoCaptureState {
  const QsoCaptureState({
    required this.currentDraft,
    this.transcriptSegments = const [],
    this.warningMessage,
    this.isStructuring = false,
    this.recognitionStatus,
  });

  final QsoDraft currentDraft;
  final List<TranscriptSegment> transcriptSegments;
  final String? warningMessage;

  final bool isStructuring;
  final LiveRecognitionStatus? recognitionStatus;

  QsoCaptureState copyWith({
    QsoDraft? currentDraft,
    List<TranscriptSegment>? transcriptSegments,
    String? warningMessage,
    bool? isStructuring,
    bool clearWarning = false,
    LiveRecognitionStatus? recognitionStatus,
  }) {
    return QsoCaptureState(
      currentDraft: currentDraft ?? this.currentDraft,
      transcriptSegments: transcriptSegments ?? this.transcriptSegments,
      warningMessage: clearWarning
          ? null
          : warningMessage ?? this.warningMessage,
      isStructuring: isStructuring ?? this.isStructuring,
      recognitionStatus: recognitionStatus ?? this.recognitionStatus,
    );
  }
}

class RecordingSessionState {
  const RecordingSessionState({
    required this.isRecording,
    required this.elapsed,
    required this.mode,
    this.audioPath,
    this.errorMessage,
    this.startedAt,
    this.isProcessing = false,
    this.notificationHidden = false,
  });

  final bool isRecording;
  final Duration elapsed;
  final TranscriptionMode mode;
  final String? audioPath;
  final String? errorMessage;
  final DateTime? startedAt;
  final bool isProcessing;
  final bool notificationHidden;

  RecordingSessionState copyWith({
    bool? isRecording,
    Duration? elapsed,
    TranscriptionMode? mode,
    String? audioPath,
    String? errorMessage,
    DateTime? startedAt,
    bool? isProcessing,
    bool? notificationHidden,
    bool clearError = false,
  }) {
    return RecordingSessionState(
      isRecording: isRecording ?? this.isRecording,
      elapsed: elapsed ?? this.elapsed,
      mode: mode ?? this.mode,
      audioPath: audioPath ?? this.audioPath,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      startedAt: startedAt ?? this.startedAt,
      isProcessing: isProcessing ?? this.isProcessing,
      notificationHidden: notificationHidden ?? this.notificationHidden,
    );
  }
}

class TranscriptSegment {
  const TranscriptSegment({
    this.id,
    required this.speaker,
    required this.text,
    required this.isFinal,
    this.audioPath,
    this.duration,
    this.startOffset,
    this.endOffset,
    this.speechStartOffset,
    this.recordingAudioOffset,
    this.errorMessage,
  });

  final String? id;
  final TranscriptSpeaker speaker;
  final String text;
  final bool isFinal;
  final String? audioPath;
  final Duration? duration;
  final Duration? startOffset;
  final Duration? endOffset;
  final Duration? speechStartOffset;

  /// Position in the WAV when a control event or untimed result was observed.
  /// For a TX marker, startOffset/endOffset still measure elapsed wall time.
  final Duration? recordingAudioOffset;
  final String? errorMessage;

  bool get hasText => text.trim().isNotEmpty;
  bool get isRadioTransmitMarker => speaker == TranscriptSpeaker.localTransmit;
  bool get isRadioLane => switch (speaker) {
    TranscriptSpeaker.channelReceive ||
    TranscriptSpeaker.radioUncertain ||
    TranscriptSpeaker.localTransmit => true,
    _ => false,
  };
  bool get isRadioReceptionProof =>
      speaker == TranscriptSpeaker.channelReceive &&
      !hasText &&
      startOffset == null &&
      endOffset == null;

  TranscriptSegment copyWith({
    String? id,
    TranscriptSpeaker? speaker,
    String? text,
    bool? isFinal,
    String? audioPath,
    Duration? duration,
    Duration? startOffset,
    Duration? endOffset,
    Duration? speechStartOffset,
    Duration? recordingAudioOffset,
    String? errorMessage,
    bool clearAudioPath = false,
    bool clearError = false,
    bool clearTiming = false,
  }) {
    return TranscriptSegment(
      id: id ?? this.id,
      speaker: speaker ?? this.speaker,
      text: text ?? this.text,
      isFinal: isFinal ?? this.isFinal,
      audioPath: clearAudioPath ? null : audioPath ?? this.audioPath,
      duration: duration ?? this.duration,
      startOffset: clearTiming ? null : startOffset ?? this.startOffset,
      endOffset: clearTiming ? null : endOffset ?? this.endOffset,
      recordingAudioOffset: recordingAudioOffset ?? this.recordingAudioOffset,
      speechStartOffset: clearTiming
          ? null
          : speechStartOffset ?? this.speechStartOffset,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

String formatTranscriptSegmentsForStructuring(
  List<TranscriptSegment> segments,
) {
  return [
    for (final segment in segments)
      if (segment.hasText)
        '[${_transcriptSpeakerAiLabel(segment.speaker)}] ${segment.text.trim()}',
  ].join('\n');
}

String _transcriptSpeakerAiLabel(TranscriptSpeaker speaker) {
  return switch (speaker) {
    TranscriptSpeaker.unknown => '待确认',
    TranscriptSpeaker.other => '对方',
    TranscriptSpeaker.self => '我方',
    TranscriptSpeaker.channelReceive => '频道接收',
    TranscriptSpeaker.radioUncertain ||
    TranscriptSpeaker.localTransmit => '待确认',
  };
}

enum AudioRetentionPolicy {
  keep,
  deleteAfterRecognition,
  deleteAfterConfirmation,
}

enum ImportSourceType { audio, text }

enum ImportJobStatus {
  pending,
  processing,
  reviewing,
  cancelled,
  completed,
  failed,
}

class AppSettings {
  const AppSettings({
    required this.localeMode,
    required this.transcriptionMode,
    required this.failureHandling,
    required this.audioRetentionPolicy,
    required this.checkUpdatesOnStartup,
    this.callsign = '',
    this.qth = '',
  });

  const AppSettings.defaults()
    : localeMode = AppLocaleMode.system,
      transcriptionMode = TranscriptionMode.streaming,
      failureHandling = FailureHandling.alert,
      audioRetentionPolicy = AudioRetentionPolicy.keep,
      checkUpdatesOnStartup = true,
      callsign = '',
      qth = '';

  final AppLocaleMode localeMode;
  final TranscriptionMode transcriptionMode;
  final FailureHandling failureHandling;
  final AudioRetentionPolicy audioRetentionPolicy;
  final bool checkUpdatesOnStartup;
  final String callsign;
  final String qth;

  AppSettings copyWith({
    AppLocaleMode? localeMode,
    TranscriptionMode? transcriptionMode,
    FailureHandling? failureHandling,
    AudioRetentionPolicy? audioRetentionPolicy,
    bool? checkUpdatesOnStartup,
    String? callsign,
    String? qth,
  }) {
    return AppSettings(
      localeMode: localeMode ?? this.localeMode,
      transcriptionMode: transcriptionMode ?? this.transcriptionMode,
      failureHandling: failureHandling ?? this.failureHandling,
      audioRetentionPolicy: audioRetentionPolicy ?? this.audioRetentionPolicy,
      checkUpdatesOnStartup:
          checkUpdatesOnStartup ?? this.checkUpdatesOnStartup,
      callsign: callsign ?? this.callsign,
      qth: qth ?? this.qth,
    );
  }
}

/// 单条电台设备配置。
class StationEquipment {
  const StationEquipment({
    required this.name,
    this.antenna = '',
    this.powerOptions = const [],
  });

  final String name;
  final String antenna;
  final List<String> powerOptions;

  StationEquipment copyWith({
    String? name,
    String? antenna,
    List<String>? powerOptions,
  }) {
    return StationEquipment(
      name: name ?? this.name,
      antenna: antenna ?? this.antenna,
      powerOptions: powerOptions ?? this.powerOptions,
    );
  }
}

/// 单次 AI 请求返回的 token 用量（可能为 null，部分接口不返回）。
class TokenUsage {
  const TokenUsage({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
  });

  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;
}

enum CloudUsageKind {
  afterRecording,
  realtime,
  backfill,
  structuring,
  audioImport,
  connectionCheck,
}

enum CloudUsageOutcome { submitted, completed, failed }

/// One persisted cloud request or real-time connection attempt.
class TokenUsageRecord {
  const TokenUsageRecord({
    required this.id,
    required this.createdAt,
    required this.provider,
    required this.model,
    required this.taskType,
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.audioMs,
    this.outcome,
    this.priceScope,
  });

  final String id;
  final DateTime createdAt;
  final String provider;
  final String model;
  final String taskType;
  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;
  final int? audioMs;
  final CloudUsageOutcome? outcome;
  final String? priceScope;
}

class ModelAssignment {
  const ModelAssignment({
    required this.task,
    required this.providerId,
    required this.modelId,
  });

  final ModelAssignmentTask task;
  final String providerId;
  final String modelId;
}

class ImportJob {
  const ImportJob({
    required this.id,
    required this.sourceType,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.sourcePath,
    this.rawText,
    this.generatedQsoId,
    this.errorMessage,
  });

  final String id;
  final ImportSourceType sourceType;
  final ImportJobStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? sourcePath;
  final String? rawText;
  final String? generatedQsoId;
  final String? errorMessage;
}

class ImportDraft {
  const ImportDraft({required this.jobId, required this.draft});

  final String jobId;
  final QsoDraft draft;
}

class ExportFilter {
  const ExportFilter({
    this.status,
    this.from,
    this.to,
    this.band,
    this.mode,
    this.stationSessionId,
    this.includeExported = false,
  });

  final LogStatus? status;
  final DateTime? from;
  final DateTime? to;
  final String? band;
  final String? mode;
  final String? stationSessionId;
  final bool includeExported;
}

class ExportHistoryEntry {
  const ExportHistoryEntry({
    required this.id,
    required this.format,
    required this.filePath,
    required this.qsoCount,
    required this.filterSummary,
    required this.createdAt,
  });

  final String id;
  final String format;
  final String filePath;
  final int qsoCount;
  final String filterSummary;
  final DateTime createdAt;
}

class LogbookUploadEntry {
  const LogbookUploadEntry({
    required this.id,
    required this.qsoId,
    required this.logbook,
    required this.status,
    required this.updatedAt,
    this.remoteId,
    this.uploadedAt,
  });

  final String id;
  final String qsoId;
  final ExternalLogbook logbook;
  final LogbookUploadStatus status;
  final DateTime updatedAt;
  final String? remoteId;
  final DateTime? uploadedAt;
}

class LocalDataSummary {
  const LocalDataSummary({
    required this.retainedAudioCount,
    required this.rawTranscriptCount,
  });

  final int retainedAudioCount;
  final int rawTranscriptCount;
}
