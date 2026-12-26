// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get qslTracking => 'QSL status';

  @override
  String get qslOutgoing => 'Outgoing';

  @override
  String get qslIncoming => 'Incoming';

  @override
  String get qslUnmarked => 'Unmarked';

  @override
  String get qslPending => 'Pending confirmation';

  @override
  String get qslSent => 'Sent';

  @override
  String get qslReceived => 'Received';

  @override
  String get qslSaveTracking => 'Save QSL status';

  @override
  String get qslTrackingLoadFailed => 'Could not load the QSL status.';

  @override
  String get qslTrackingSaveFailed =>
      'Could not save the QSL status. Try again.';

  @override
  String get qslTrackingChanged =>
      'The QSL status changed. Close this dialog and reopen it to see the latest status.';

  @override
  String get qsoMapTitle => 'QSO map';

  @override
  String get qsoMapReport => 'Report preview';

  @override
  String get qsoMapLoadFailed => 'Could not load confirmed logs.';

  @override
  String get qsoMapWorld => 'World';

  @override
  String get qsoMapRegion => 'Region';

  @override
  String get qsoMapGrid => 'Grid';

  @override
  String get qsoMapEastAsia => 'East Asia';

  @override
  String get qsoMapLocated => 'Stations in view';

  @override
  String get qsoMapUnknown => 'Unknown location';

  @override
  String get qsoMapEmpty => 'No contacts yet';

  @override
  String get qsoMapEmptyHint =>
      'Confirm and save QSOs to see contacts, distances and grids here.';

  @override
  String get qsoMapNoResults => 'No matching contacts';

  @override
  String get qsoMapNoResultsHint =>
      'Clear the filters to see contacts from all logs.';

  @override
  String get qsoMapUnknownHint =>
      'Logs without a contact location are excluded from distances and grids.';

  @override
  String get qsoMapUnknownAction => 'View missing locations';

  @override
  String get qsoMapBackToImport => 'Import logs';

  @override
  String get qsoMapMissingOrigin =>
      'Distances need the station location recorded with each QSO.';

  @override
  String get qsoMapDistanceNote =>
      'Great-circle lines show contact relationships. Metrics use all matching logs.';

  @override
  String get qsoMapGridNote =>
      'Maidenhead cells span 2° longitude × 1° latitude. Metrics use all matching logs.';

  @override
  String get qsoMapFarthest => 'Farthest';

  @override
  String get qsoMapFirst => 'First contacts';

  @override
  String get qsoMapFirstNote => 'First in confirmed logs';

  @override
  String get qsoMapStationUnit => 'stations';

  @override
  String get qsoMapGridUnit => 'grids';

  @override
  String get qsoMapProgress => 'Grid progress';

  @override
  String get qsoMapLogLocation => 'Logged location';

  @override
  String get qsoMapGridEstimate => 'Grid estimate';

  @override
  String get qsoMapOutlineRetry => 'Reload offline map';

  @override
  String get qsoMapFilters => 'Filter contacts';

  @override
  String get qsoMapFilterHint =>
      'Activity, time, band, mode and rig update the map and statistics together.';

  @override
  String get qsoMapActivity => 'Activity';

  @override
  String get qsoMapTime => 'Time';

  @override
  String get qsoMapThisSession => 'Station session';

  @override
  String get qsoMapAllTime => 'All time';

  @override
  String get qsoMapDates => 'Date range';

  @override
  String get qsoMapDone => 'Done';

  @override
  String get qsoMapNewGrid => 'New grid';

  @override
  String get qsoMapLogFields => 'Map log details';

  @override
  String get qsoMapLocationHint =>
      'Enter a 4-, 6- or 8-character Maidenhead grid, or decimal latitude and longitude separated by a comma. Leave unknown fields blank.';

  @override
  String get qsoMapStationLocationHint =>
      'For the map, enter a Maidenhead grid or decimal latitude, longitude.';

  @override
  String get qsoMapInvalidLocation =>
      'Enter a valid grid or latitude, longitude.';

  @override
  String get qsoMapContactLocation => 'Contact location';

  @override
  String get qsoMapOrigin => 'Station location';

  @override
  String get qsoMapOriginMarker => 'Station';

  @override
  String get qsoMapDxccCode => 'DXCC entity code';

  @override
  String get qsoMapStationReport => 'Station report';

  @override
  String get qsoMapMonthReport => 'Monthly report';

  @override
  String get qsoMapYearReport => 'Annual report';

  @override
  String get qsoMapReportHint =>
      'Monthly and annual periods use device local time. Activity, band, mode and rig filters still apply.';

  @override
  String get qsoMapCurrentFilter => 'Current map selection';

  @override
  String get qsoMapSaveReport => 'Save file';

  @override
  String get qsoMapShare => 'Share';

  @override
  String get qsoMapPrivacy => 'Privacy preview';

  @override
  String get qsoMapHideCoordinates => 'Hide precise coordinates';

  @override
  String get qsoMapFourGrid => 'Four-character grids only';

  @override
  String get qsoMapShowCoordinates =>
      'Include exact coordinates stored in the logs';

  @override
  String get qsoMapHideCalls => 'Hide callsigns';

  @override
  String get qsoMapConfirmed => 'Confirmed QSOs';

  @override
  String get qsoMapBusiest => 'Busiest hours';

  @override
  String get qsoMapReportSaved => 'Report saved.';

  @override
  String get qsoMapReportFailed => 'Could not complete the report action.';

  @override
  String qsoMapContacts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count QSOs',
      one: '1 QSO',
    );
    return '$_temp0';
  }

  @override
  String qsoMapUnknownCount(int count) {
    return '$count stations lack locations and are excluded from distances and grids';
  }

  @override
  String qsoMapWorldCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stations',
      one: '1 station',
    );
    return 'World · $_temp0';
  }

  @override
  String qsoMapVisibleCount(String view, int visible, int total) {
    return '$view · $visible / $total stations';
  }

  @override
  String qsoMapExpandCluster(int count) {
    return 'Open region for $count stations';
  }

  @override
  String qsoMapCoincidentStations(int count) {
    return 'List $count stations at this position';
  }

  @override
  String qsoMapStationAction(String call, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logs',
      one: '1 log',
    );
    return '$call, open $_temp0';
  }

  @override
  String qsoMapNewGrids(int count) {
    return 'New +$count';
  }

  @override
  String qsoMapRelatedLogs(int count) {
    return 'Matching logs · $count';
  }

  @override
  String qsoMapOriginSource(String source, String grid) {
    return 'Station location · $source · $grid';
  }

  @override
  String qsoMapDistanceLog(String time) {
    return 'Distance for the QSO on $time';
  }

  @override
  String qsoMapApproxDistance(String distance) {
    return 'About $distance km';
  }

  @override
  String qsoMapApply(int count) {
    return 'View $count QSOs';
  }

  @override
  String qsoMapReportTotals(int total, int first, int grids, int newGrids) {
    return '$total QSOs · $first first contacts · $grids grids · $newGrids new';
  }

  @override
  String qsoMapEntityEvidence(int count, String codes, int missing) {
    return 'DXCC · $count recorded entities ($codes) · $missing QSOs lack a code';
  }

  @override
  String qsoMapRemoteGrids(String grids) {
    return 'Contact grids · $grids';
  }

  @override
  String qsoMapHoursEvidence(String hours, String zone, int count) {
    return 'Busiest local hours · $hours ($zone) · $count QSOs';
  }

  @override
  String qsoMapCallList(String calls) {
    return 'Callsigns · $calls';
  }

  @override
  String get vrn76Title => 'VR-N76 Bluetooth RX';

  @override
  String get vrn76LoadingDevices => 'Loading paired devices…';

  @override
  String get vrn76Choose => 'Paired device';

  @override
  String get vrn76Unnamed => 'Unnamed paired device';

  @override
  String get vrn76NoDevices =>
      'No paired Bluetooth Classic devices. Pair your VR-N76 in Android settings.';

  @override
  String get vrn76Connect => 'Connect';

  @override
  String get vrn76ConnectOnly => 'Connect only';

  @override
  String get vrn76ReconnectOnly => 'Reconnect only';

  @override
  String get vrn76ConnectRecord => 'Connect and record';

  @override
  String get vrn76Reconnect => 'Reconnect';

  @override
  String get vrn76Disconnect => 'Disconnect';

  @override
  String get vrn76UsePhone => 'Use phone microphone';

  @override
  String get vrn76Monitor => 'Listen on phone';

  @override
  String get vrn76AllowLive =>
      'Allow cloud real-time transcription for this connection';

  @override
  String get vrn76LiveHelp =>
      'Starting a recording in real-time mode sends received audio to the configured provider. Authorize each connection separately.';

  @override
  String get vrn76RealtimeBeforeConnect =>
      'Starting now records locally. For real-time transcription, connect first, authorize this connection, and set up a model.';

  @override
  String get radioChannelReceive => 'Channel reception';

  @override
  String get radioLocalTransmit => 'Local transmission';

  @override
  String get radioUncertainSpeaker => 'Attribution unconfirmed';

  @override
  String get radioTransmitNoAudio => 'No confirmed local voice was captured';

  @override
  String get vrn76RealtimePermissionNeeded =>
      'Real-time transcription is not authorized for this connection. Open the Bluetooth panel before starting the next recording.';

  @override
  String get vrn76RealtimeModelNeeded =>
      'A real-time model or its credentials are missing. Finish setup in AI models.';

  @override
  String get vrn76RealtimeFailed =>
      'Real-time transcription stopped. Audio is still saved locally. Retry before the next recording.';

  @override
  String get vrn76SetRealtimeModel => 'Set up real-time transcription';

  @override
  String get vrn76StationCloudDisabled =>
      'This station session is local. To transcribe in real time, allow cloud processing when starting a new session.';

  @override
  String get vrn76LocalModeSelected =>
      'On-device transcription runs after recording. Change the processing mode before the next segment.';

  @override
  String get vrn76DiagAsr => 'Real-time transcription';

  @override
  String get vrn76DiagAsrConfigured => 'Real-time transcription setup';

  @override
  String get vrn76DiagAsrAuthorized => 'Authorized for this connection';

  @override
  String get vrn76DiagAsrFrames => 'PCM batches passed to the live service';

  @override
  String get vrn76DiagAsrResults => 'Partial / final subtitle events';

  @override
  String get vrn76CaptureLocal => 'Record locally · transcribe after recording';

  @override
  String get vrn76CaptureNote =>
      'Incoming radio audio may only include the other station.';

  @override
  String get vrn76Source => 'VR-N76 · Bluetooth RX';

  @override
  String get vrn76Connecting => 'Connecting to radio…';

  @override
  String get vrn76Waiting => 'Connected · waiting for audio';

  @override
  String get vrn76Receiving => 'Receiving Bluetooth audio';

  @override
  String get vrn76Disconnected => 'Radio audio disconnected';

  @override
  String get vrn76NotConnected =>
      'Connect the VR-N76 audio service before recording.';

  @override
  String get vrn76LinkGap =>
      'Radio connection broke. Audio before the gap stays in its recording segment.';

  @override
  String get vrn76DecodedGap =>
      'Some received audio frames could not be decoded.';

  @override
  String get vrn76Unsupported =>
      'Bluetooth Classic is unavailable on this Android device.';

  @override
  String get vrn76Denied =>
      'Allow Nearby devices in Android app permissions to connect.';

  @override
  String get vrn76Off => 'Turn on Bluetooth in Android settings.';

  @override
  String get vrn76Busy =>
      'The radio service did not open. Check that the radio is on and release the audio or control connection in HT if it is occupied, then retry.';

  @override
  String get vrn76Unpaired =>
      'Choose a device that is still paired in Android.';

  @override
  String get vrn76TryAgain => 'Radio connection failed. Try again.';

  @override
  String get vrn76Diagnostic => 'Copy connection diagnostics';

  @override
  String get vrn76Copied => 'Connection diagnostics copied';

  @override
  String get vrn76Display => 'Cockpit';

  @override
  String get radioStyle => 'Radio display style';

  @override
  String get radioBoard => 'Dashboard';

  @override
  String get radioSim => 'Simulated radio';

  @override
  String get radioMatch => 'Match the connected radio model';

  @override
  String get radioHint =>
      'Read-only generic display, also used for unmatched models. Bluetooth support is unchanged.';

  @override
  String get radioGeneric => 'Generic';

  @override
  String get radioRecord => 'Log frequency';

  @override
  String cockpitUnread(Object count) {
    return 'Go to latest, $count unread';
  }

  @override
  String get cockpitEarliest => 'Go to earliest';

  @override
  String get vrn76DisplayHelp =>
      'Choose which radio readings and conversation fields appear in the cockpit.';

  @override
  String get vrn76Readings => 'Radio readings';

  @override
  String get vrn76Counterparty => 'Other station';

  @override
  String get vrn76Frequency => 'Receive frequency';

  @override
  String get vrn76Number => 'Channel number';

  @override
  String get vrn76Name => 'Channel name';

  @override
  String get vrn76Side => 'A/B and dual watch';

  @override
  String get vrn76Battery => 'Radio battery';

  @override
  String get vrn76Signal => 'RF receive signal';

  @override
  String get vrn76Connection => 'Connection and audio level';

  @override
  String get vrn76Updated => 'Last tuning update';

  @override
  String get vrn76NoReading => '—';

  @override
  String get vrn76ControlWaiting => 'Reading radio…';

  @override
  String get vrn76ControlUnavailable => 'Radio readings disconnected.';

  @override
  String get vrn76ControlPartial =>
      'Some readings are missing. Retry in the Bluetooth panel.';

  @override
  String get vrn76ControlFailed =>
      'Radio readings could not connect. If HT is connected, disconnect it and retry.';

  @override
  String get vrn76ControlUnrecognized =>
      'Radio not recognized. Check the paired device in the Bluetooth panel.';

  @override
  String get vrn76ControlReady => 'Radio readings connected';

  @override
  String get vrn76RetryControl => 'Retry readings';

  @override
  String get vrn76DiagnosticTitle => 'Bluetooth connection diagnostics';

  @override
  String get vrn76DiagPreview => 'Preview redacted summary';

  @override
  String get vrn76DiagRecording => 'N76 recording';

  @override
  String get vrn76DiagStarted => 'Recording started';

  @override
  String get vrn76DiagEnded => 'Recording ended';

  @override
  String get vrn76DiagWritten => 'Audio written locally';

  @override
  String get vrn76DiagLastWritten => 'Last audio written';

  @override
  String vrn76DiagAudioSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get vrn76DiagNoRecording => 'No radio recording since the app opened.';

  @override
  String get vrn76DiagTimeline => 'Recent events';

  @override
  String get vrn76DiagNoEvents => 'No connection or recording events yet.';

  @override
  String get vrn76DiagFresh => 'Current';

  @override
  String get vrn76DiagStale => 'Expired';

  @override
  String get vrn76DiagUnavailable => 'Currently unavailable';

  @override
  String get vrn76DiagReconnectHelp =>
      'The audio link is closed. Check Logs for any retained recording, then reconnect from the Bluetooth panel.';

  @override
  String get vrn76DiagControlBusy =>
      'The readings link could not open. Check that the radio is on. If HT is using the link, disconnect it in HT before retrying readings.';

  @override
  String get vrn76DiagAsrRecovery =>
      'Live transcription is unavailable. Play back or transcribe the retained recording from Logs.';

  @override
  String get vrn76DiagReconnecting => 'Manual reconnect';

  @override
  String get vrn76DiagAudioConnected => 'Audio link connected';

  @override
  String get vrn76DiagAudioClosed => 'Audio link closed';

  @override
  String get vrn76DiagControlConnected => 'Readings link connected';

  @override
  String get vrn76DiagControlClosed => 'Readings link closed';

  @override
  String get vrn76DiagRouteChanged => 'Tuning or channel changed';

  @override
  String get vrn76DiagLateReply => 'Late reading reply discarded';

  @override
  String get vrn76DiagInterrupted => 'Recording interrupted';

  @override
  String get vrn76DiagSegmentCut => 'New recording segment';

  @override
  String get vrn76DiagPreserved => 'WAV preserved';

  @override
  String get vrn76DiagBackground => 'App moved to background';

  @override
  String get vrn76DiagForeground => 'App returned to foreground';

  @override
  String get vrn76DiagRefresh => 'Refresh checks';

  @override
  String get vrn76DiagSystem => 'System Bluetooth';

  @override
  String get vrn76DiagPermission => 'Nearby devices permission';

  @override
  String get vrn76DiagBluetooth => 'Bluetooth adapter';

  @override
  String get vrn76DiagAllowed => 'Allowed';

  @override
  String get vrn76DiagDenied => 'Denied';

  @override
  String get vrn76DiagOn => 'On';

  @override
  String get vrn76DiagOff => 'Off';

  @override
  String get vrn76DiagUnknown => 'Unknown';

  @override
  String get vrn76DiagNotConnected => 'Disconnected';

  @override
  String vrn76DiagPaired(int count) {
    return '$count paired';
  }

  @override
  String get vrn76DiagSelectedPaired => 'Selected device is still paired';

  @override
  String get vrn76DiagOpeningControl => 'Opening the readings connection…';

  @override
  String get vrn76DiagIdentifying =>
      'Readings connection open. Identifying the radio…';

  @override
  String get vrn76DiagPartial => 'Radio identified. Some readings are missing.';

  @override
  String get vrn76DiagCheckFailed =>
      'Couldn\'t check system Bluetooth. Refresh to try again.';

  @override
  String get vrn76DiagChooseDevice =>
      'Return to the Bluetooth panel, select your paired radio, and connect.';

  @override
  String get vrn76DiagRetryHelp =>
      'Retry readings independently to keep any recording running.';

  @override
  String get vrn76DiagControl => 'Readings connection and handshake';

  @override
  String get vrn76DiagFirmware => 'Radio firmware (protocol value)';

  @override
  String get vrn76DiagIdentity => 'Device info reply';

  @override
  String get vrn76DiagReplyFormat => 'Device info format';

  @override
  String get vrn76DiagStatus => 'Radio status reply';

  @override
  String get vrn76DiagAudio => 'Bluetooth audio';

  @override
  String get vrn76DiagAudioLink => 'Audio connection';

  @override
  String get vrn76DiagFrames => 'Valid / rejected frames';

  @override
  String get vrn76DiagLastAudio => 'Last valid audio';

  @override
  String get vrn76DiagNoReply => 'No valid data yet';

  @override
  String vrn76DiagAge(int seconds) {
    return 'Valid data received ${seconds}s ago';
  }

  @override
  String vrn76DiagTimeouts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count timeouts',
      one: '1 timeout',
    );
    return '$_temp0';
  }

  @override
  String get vrn76Vfo => 'VFO';

  @override
  String get vrn76Selected => 'Selected';

  @override
  String get vrn76ActiveRx => 'Receiving';

  @override
  String get vrn76Dual => 'Dual watch';

  @override
  String get vrn76RxUnknown => 'Receive side unknown';

  @override
  String get vrn76Level => 'Level';

  @override
  String get vrn76Conflict => 'Conflicting transcript evidence';

  @override
  String get vrn76CounterpartyLocal =>
      'Record locally and transcribe on-device during review.';

  @override
  String get quickRecap => 'Quick recap';

  @override
  String get quickRecapFromTranscript => 'Use transcript for recap';

  @override
  String get quickRecapHelp =>
      'Enter a contact in one sentence. The app reads it on this device. The time defaults to now and can be changed in review.';

  @override
  String get quickRecapTranscriptHelp =>
      'Check or shorten the transcript to one contact. The app reads this text on this device.';

  @override
  String get quickRecapRadioTranscriptHelp =>
      'Use the radio transcript for reference and enter your own contact summary. The app reads your summary on this device.';

  @override
  String get quickRecapInput => 'Contact recap';

  @override
  String get quickRecapExample =>
      'Example: Worked BG4ABC, 14.270 MHz, USB, sent 59, received 57.';

  @override
  String get quickRecapNoContact =>
      'No clear contact found. Add the other station’s call sign or specify the frequency and a sent or received report.';

  @override
  String get quickRecapReview => 'Review recap';

  @override
  String get quickRecapVoiceHelp =>
      'To dictate, use your existing recording and transcription settings in Record. Then open the draft and choose Use transcript for recap.';

  @override
  String get cockpitTranscript => 'Transcript';

  @override
  String cockpitSegmentNumber(int number) {
    return 'Segment $number';
  }

  @override
  String cockpitNextSegmentNumber(int number) {
    return 'Next segment $number';
  }

  @override
  String get cockpitCurrentQso => 'Current QSO';

  @override
  String get cockpitTitle => 'Full-screen QSO';

  @override
  String get cockpitExit => 'Exit full screen';

  @override
  String get cockpitDay => 'Switch to daylight';

  @override
  String get cockpitNight => 'Switch to night';

  @override
  String get cockpitSession => 'Station overview';

  @override
  String get cockpitRecent => 'Recent contacts';

  @override
  String get cockpitFinishSegment => 'Finish segment';

  @override
  String get cockpitEndQuestion => 'End this station session?';

  @override
  String get cockpitEndDetail =>
      'This stops the current recording and closes this session. Saved contacts remain available.';

  @override
  String get cockpitFollow => 'Following';

  @override
  String get cockpitLatest => 'Go to latest';

  @override
  String get cockpitPartial => 'Recognizing…';

  @override
  String get cockpitStable => 'Recognized';

  @override
  String get cockpitConnecting => 'Connecting for live transcription…';

  @override
  String get cockpitUnavailable =>
      'Live transcription is unavailable. Check the model and network.';

  @override
  String get cockpitStationLive => 'Transcribe during this session';

  @override
  String get cockpitStationLiveDetail =>
      'Send audio to the configured real-time model while recording. This may use data and incur charges.';

  @override
  String get cockpitListening => 'Listening for speech…';

  @override
  String get cockpitNoInput => 'No microphone data yet';

  @override
  String get cockpitUnknownSpeaker => 'Unidentified speaker';

  @override
  String get cockpitSelf => 'My station';

  @override
  String get cockpitOther => 'Other station';

  @override
  String get cockpitArchive => 'Segment transcript';

  @override
  String get cockpitSessionTime => 'Session time';

  @override
  String get cockpitTime => 'Segment time';

  @override
  String get stationPracticeConfirm => 'Confirm example';

  @override
  String get stationNextParameters => 'Parameters for the next contact';

  @override
  String get stationServiceProbeDetail =>
      'Send a short sample prompt and the API key to the selected service. The service may charge for the request.';

  @override
  String get stationMode => 'Station sessions';

  @override
  String get stationStart => 'Start station session';

  @override
  String get stationEnd => 'End session';

  @override
  String get stationNext => 'Next station';

  @override
  String get stationResume => 'Resume recording';

  @override
  String get stationReview => 'Review this session';

  @override
  String get stationParameters => 'Station parameters';

  @override
  String get stationLocation => 'My station location';

  @override
  String get stationProfiles => 'Presets and favorites';

  @override
  String get stationPreset => 'Radio preset';

  @override
  String get stationFavorite => 'Favorite frequency';

  @override
  String get stationRepeater => 'Favorite repeater';

  @override
  String get stationAddProfile => 'Add preset or favorite';

  @override
  String get stationPick => 'Use preset or favorite';

  @override
  String get stationKeepAwake => 'Keep screen on while recording';

  @override
  String get stationCloud => 'Allow automatic cloud processing';

  @override
  String get stationCloudDetail =>
      'Send completed segments to the configured model services in order. This can use data and incur charges.';

  @override
  String get stationQueued => 'Queued for processing';

  @override
  String get stationProcessing => 'Processing segment…';

  @override
  String get stationLocal => 'Local recording only';

  @override
  String get stationNoAudio => 'No playable audio';

  @override
  String get stationCorrect => 'Correct a boundary';

  @override
  String get stationDiscard => 'Discard segment';

  @override
  String get stationDiscardConfirm =>
      'Permanently delete this segment and its recording?';

  @override
  String get stationJoin => 'Join with previous segment';

  @override
  String get stationJoinConfirm =>
      'Join the audio and remove this boundary? The earlier time, parameters and reviewed fields are kept. You can process the merged audio again.';

  @override
  String get stationNothing => 'No completed segments yet';

  @override
  String get stationUnknown => 'Callsign pending';

  @override
  String get microphoneInput => 'Microphone input level';

  @override
  String get stationCurrent => 'Current segment';

  @override
  String get stationCompleted => 'Completed segments';

  @override
  String get stationPractice => 'Practice with an example';

  @override
  String get stationPracticeLabel => 'Practice example';

  @override
  String get stationPracticeDetail =>
      'Complete the sample contact and confirm it. Practice stays on this screen.';

  @override
  String get stationPracticeDone => 'Practice contact confirmed';

  @override
  String get stationPracticeHint =>
      'Example report from W1AW: sent 59, received 57.';

  @override
  String get stationServiceUnavailable =>
      'Could not reach the service. Check your connection and the service URL, then retry.';

  @override
  String get stationServiceDenied =>
      'The service rejected the credentials. Check the API key and model access, then retry.';

  @override
  String get stationServiceRate =>
      'The service is limiting requests. Check the account quota or retry later.';

  @override
  String get stationServiceUrl =>
      'Enter the provider’s HTTPS address or a local HTTP address.';

  @override
  String get stationServiceModel =>
      'The model is unavailable. Check its ID and endpoint, then retry.';

  @override
  String get appTitle => 'QSO Scribe';

  @override
  String get appTitleZh => 'Tonglian Notes';

  @override
  String get adifImport => 'Import ADIF logs';

  @override
  String get adifImportDesc => 'Preview an ADI file and add contacts locally.';

  @override
  String get adifPreview => 'Preview ADIF import';

  @override
  String get adifPreviewDesc =>
      'Uncheck rows to skip them. Open a possible duplicate to compare contacts and choose whether to keep both.';

  @override
  String adifNewCount(int count) {
    return 'New ($count)';
  }

  @override
  String adifDuplicateCount(int count) {
    return 'Possible duplicates ($count)';
  }

  @override
  String adifInvalidCount(int count) {
    return 'Invalid ($count)';
  }

  @override
  String adifRow(int number, String callsign) {
    return 'Row $number · $callsign';
  }

  @override
  String adifConfirm(int count) {
    return 'Import $count';
  }

  @override
  String adifImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count contacts into the local log.',
      one: 'Imported 1 contact into the local log.',
    );
    return '$_temp0';
  }

  @override
  String get adifKeepSeparate => 'Import as a separate contact';

  @override
  String get adifExactMatch =>
      'An identical contact already exists in the log or file. This row will be skipped.';

  @override
  String get adifPossibleMatch =>
      'The callsign, time and radio fields overlap. This row is skipped unless selected.';

  @override
  String get adifIncoming => 'From this file';

  @override
  String get adifExisting => 'Existing local contact';

  @override
  String get adifReady => 'No matching contact found.';

  @override
  String get adifNeedsReview =>
      'Missing sent or received RST. This contact will need review.';

  @override
  String get adifPreviewChanged =>
      'The local log changed. Review this updated preview before importing.';

  @override
  String get adifSaveFailed =>
      'Import failed. No contacts from this attempt were saved. Try again.';

  @override
  String get adifNoRecords =>
      'No contacts found. Choose an ADI file (.adi or .adif).';

  @override
  String get adifInvalidEncoding =>
      'The file is unreadable as UTF-8. Export an ADI file using UTF-8 and try again.';

  @override
  String get adifReadFailed =>
      'Couldn\'t preview the ADIF file. Check the file and try again.';

  @override
  String get adifMalformedField => 'A field tag or length is invalid.';

  @override
  String get adifRepeatedField => 'A field appears more than once.';

  @override
  String get adifMissingEndOfRecord =>
      'The record is missing its <EOR> end tag.';

  @override
  String get adifInvalidCallsign => 'CALL is missing or invalid.';

  @override
  String get adifInvalidDate =>
      'QSO_DATE must be a valid UTC date in YYYYMMDD format.';

  @override
  String get adifInvalidTime =>
      'TIME_ON must be a valid UTC time in HHMM or HHMMSS format.';

  @override
  String get adifInvalidBand => 'BAND has an invalid format.';

  @override
  String get adifInvalidFrequency => 'FREQ must be a positive number in MHz.';

  @override
  String get adifBandFrequencyMismatch =>
      'BAND and FREQ indicate different bands.';

  @override
  String get adifMissingBandOrFrequency => 'BAND and FREQ are both missing.';

  @override
  String get adifInvalidMode => 'MODE is missing or MODE/SUBMODE is invalid.';

  @override
  String adifMinutePrecision(String time) {
    return '$time (minute precision)';
  }

  @override
  String adifDetail(String label, String value) {
    return '$label: $value';
  }

  @override
  String get adifMyRig => 'My rig';

  @override
  String get adifContactRig => 'Other station\'s rig';

  @override
  String get callsignHistory => 'Local callsign history';

  @override
  String get callsignHistoryDesc =>
      'History comes from confirmed contacts on this device. The current contact stays in the review form.';

  @override
  String callsignHistoryLast(String time) {
    return 'Last contact: $time';
  }

  @override
  String callsignHistoryBands(String bands) {
    return 'Past bands: $bands';
  }

  @override
  String get callsignHistoryEmpty =>
      'No past confirmed contacts for this callsign.';

  @override
  String get callsignHistoryFailed => 'Couldn\'t load local callsign history.';

  @override
  String get callsignReviewTitle => 'Review callsign evidence';

  @override
  String get callsignReviewHelp =>
      'Play the original excerpts, then pick a callsign or go back to edit it.';

  @override
  String get callsignReviewEmpty =>
      'No excerpt identifies the other station in this contact. Check the transcript or edit the callsign yourself.';

  @override
  String get callsignReviewSplit =>
      'The transcript indicates a change of station. Review the recording segments before picking a callsign.';

  @override
  String get callsignReviewUntimed => 'Current contact · Untimed excerpt';

  @override
  String callsignReviewCurrent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Current contact · $count separate excerpts',
      one: 'Current contact · 1 excerpt',
    );
    return '$_temp0';
  }

  @override
  String callsignReviewLocalHistory(String time) {
    return 'Local confirmed history · Last contact $time';
  }

  @override
  String callsignReviewUse(String callsign) {
    return 'Use $callsign in draft';
  }

  @override
  String get firstRunTitle => 'Initial Setup';

  @override
  String get firstRunSubtitle =>
      'Configure essential operating choices before logging.';

  @override
  String get language => 'Language';

  @override
  String get followSystem => 'Follow system';

  @override
  String get followSystemDesc => 'Use the device language setting';

  @override
  String get simplifiedChinese => 'Simplified Chinese';

  @override
  String get simplifiedChineseDesc => 'Use the Simplified Chinese interface';

  @override
  String get english => 'English';

  @override
  String get englishDesc => 'Use the English interface';

  @override
  String get transcriptionMode => 'Transcription mode';

  @override
  String get streamingMode => 'Real-time transcription';

  @override
  String get streamingModeDesc =>
      'Show text during the QSO with a model that supports real-time transcription.';

  @override
  String get afterQsoMode => 'Transcribe after recording';

  @override
  String get afterQsoModeDesc =>
      'Record first. After you stop, the app transcribes the audio and prepares a QSO draft.';

  @override
  String get failureHandling => 'Failure handling';

  @override
  String get showErrors => 'Show errors immediately';

  @override
  String get showErrorsDesc =>
      'Show an error if transcription or QSO structuring fails.';

  @override
  String get degradeSilently => 'Keep partial transcript';

  @override
  String get degradeSilentlyDesc =>
      'Keep any text already transcribed and continue the QSO when possible.';

  @override
  String get completeSetup => 'Complete setup';

  @override
  String get record => 'Record';

  @override
  String get logs => 'Logs';

  @override
  String get import => 'Import';

  @override
  String get export => 'Export';

  @override
  String get settings => 'Settings';

  @override
  String get settingsOverviewDesc =>
      'Manage station, AI model, and app preferences';

  @override
  String get startQso => 'Start QSO';

  @override
  String get endQso => 'End QSO';

  @override
  String get liveTranscript => 'Live transcript';

  @override
  String get recordingPlaceholder => 'Waiting for audio input…';

  @override
  String get draftEntry => 'Draft entry';

  @override
  String get callsign => 'Callsign';

  @override
  String get stationCallsign => 'My callsign';

  @override
  String get dateTime => 'Date/time';

  @override
  String get band => 'Band';

  @override
  String get frequency => 'Frequency';

  @override
  String get mode => 'Mode';

  @override
  String get sentRst => 'Sent RST';

  @override
  String get receivedRst => 'Received RST';

  @override
  String get name => 'Name';

  @override
  String get qth => 'QTH';

  @override
  String get notes => 'Notes';

  @override
  String get rig => 'Rig';

  @override
  String get antenna => 'Antenna';

  @override
  String get optionalFields => 'Optional fields';

  @override
  String get lowConfidence => 'Low confidence';

  @override
  String get reviewRequired => 'Review required';

  @override
  String get confirmFieldCorrect => 'Confirm correct';

  @override
  String get sourceExcerpt => 'Source excerpt';

  @override
  String get unreviewedFieldsRemain =>
      'Unreviewed fields remain; this QSO cannot be saved as confirmed';

  @override
  String get currentStructuredDraft => 'Current QSO draft';

  @override
  String get structuringInProgress => 'Updating QSO draft…';

  @override
  String get editField => 'Edit field';

  @override
  String get noSessionQsos => 'No QSO has been saved in this session';

  @override
  String get aiFilled => 'AI filled';

  @override
  String get userEdited => 'User edited';

  @override
  String get saveQso => 'Save QSO';

  @override
  String get reviewLater => 'Review later';

  @override
  String get reviewNow => 'Review now';

  @override
  String get clear => 'Clear';

  @override
  String get recentSession => 'Recent session';

  @override
  String get status => 'Status';

  @override
  String get draft => 'Draft';

  @override
  String get needsReview => 'Needs review';

  @override
  String get confirmed => 'Confirmed';

  @override
  String get exported => 'Exported';

  @override
  String get failed => 'Failed';

  @override
  String get searchLogs => 'Search callsign, grid, or notes';

  @override
  String get filters => 'Filters';

  @override
  String get dateRange => 'Date range';

  @override
  String get all => 'All';

  @override
  String get loadMore => 'Load more';

  @override
  String get importAudio => 'Import audio file';

  @override
  String get importAudioDesc =>
      'Select WAV, M4A, or MP3 audio for recognition.';

  @override
  String get importText => 'Paste or import text';

  @override
  String get importTextDesc =>
      'Paste raw transcript or notes to structure QSOs.';

  @override
  String get recentImports => 'Recent imports';

  @override
  String get exportLogs => 'Export logs';

  @override
  String get exportDesc => 'Generate ADIF, CSV, or raw transcript files.';

  @override
  String get format => 'Format';

  @override
  String get rawTranscript => 'Raw transcript text';

  @override
  String get selectedForExport => 'QSOs selected for export';

  @override
  String get exportToFile => 'Export to file';

  @override
  String get providerManagement => 'Provider management';

  @override
  String get providerManagementDesc => 'API keys and endpoints';

  @override
  String get modelAssignment => 'Model assignment';

  @override
  String get modelAssignmentDesc => 'Assign models to workflow tasks';

  @override
  String get modelSettingsOverviewDesc =>
      'Review workflow assignments, model capabilities, and providers';

  @override
  String get workflowModels => 'Workflow models';

  @override
  String get configuredModels => 'Configured models';

  @override
  String get manageProviders => 'Manage providers';

  @override
  String get noModelAssigned => 'Not assigned';

  @override
  String get audioRetention => 'Audio retention';

  @override
  String get audioRetentionDesc => 'Keep audio by default';

  @override
  String get localDataManagement => 'Local data management';

  @override
  String get localDataManagementDesc => 'Backups and cleanup';

  @override
  String get transcriptionModel => 'Transcription model';

  @override
  String get structuringModel => 'QSO structuring model';

  @override
  String get speech => 'Speech';

  @override
  String get streaming => 'Streaming';

  @override
  String get text => 'Text';

  @override
  String get structuring => 'Structuring';

  @override
  String get providerSetup => 'Provider setup';

  @override
  String get addProvider => 'Add provider';

  @override
  String get editProvider => 'Edit provider';

  @override
  String get providerType => 'Provider type';

  @override
  String get displayName => 'Display name';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get apiKey => 'API key';

  @override
  String get testConnection => 'Test connection';

  @override
  String get qsoReview => 'QSO review';

  @override
  String get audioLog => 'Audio log';

  @override
  String get originalTranscript => 'Raw transcript';

  @override
  String get confirmAndSave => 'Confirm and save';

  @override
  String get required => 'Required';

  @override
  String get requiredFieldsMissing =>
      'Missing required fields: callsign, date/time, frequency or band, mode, sent RST, received RST';

  @override
  String get importJobCreated => 'Import job created';

  @override
  String get noImportJobs => 'No import jobs yet';

  @override
  String get importedText => 'Imported text';

  @override
  String get fromDate => 'From date';

  @override
  String get toDate => 'To date';

  @override
  String get exportedTo => 'Exported to';

  @override
  String get keepAudio => 'Keep original audio by default';

  @override
  String get deleteAudioAfterRecognition => 'Delete audio after recognition';

  @override
  String get deleteAudioAfterConfirmation =>
      'Delete audio after log confirmation';

  @override
  String get saveProvider => 'Save provider';

  @override
  String get providerRequiredFields =>
      'Provider type and display name are required';

  @override
  String get providerSaved => 'Provider saved';

  @override
  String get modelAssignmentRequired =>
      'Select both transcription and structuring models';

  @override
  String get modelAssignmentSaved => 'Model assignment saved';

  @override
  String get noCompatibleModels =>
      'No models match the current capability requirements';

  @override
  String get pending => 'Pending';

  @override
  String get processing => 'Processing';

  @override
  String get completed => 'Completed';

  @override
  String get noStreamingTranscript => 'Waiting for speech';

  @override
  String get noAudioFile => 'No audio file retained';

  @override
  String get originalAudioDeleted =>
      'Original audio was deleted after recognition';

  @override
  String get playAudio => 'Play audio';

  @override
  String get stopAudio => 'Stop playback';

  @override
  String get audioPlaybackFailed => 'Audio playback failed';

  @override
  String get reviewPlayOriginal => 'Play original';

  @override
  String get reviewPlayReduced => 'Play with noise reduction';

  @override
  String get reviewStopOriginal => 'Stop original';

  @override
  String get reviewStopReduced => 'Stop noise-reduced audio';

  @override
  String get reviewPreparingClip => 'Preparing audio…';

  @override
  String get otherStation => 'Other station';

  @override
  String get myStation => 'My station';

  @override
  String get unknownStation => 'Needs confirmation';

  @override
  String get unrecognizedSpeech => 'No transcript recognized';

  @override
  String get switchToMyStation => 'Mark as my station';

  @override
  String get switchToOtherStation => 'Mark as other station';

  @override
  String get noRawTranscript => 'No raw transcript retained';

  @override
  String get addModel => 'Add model';

  @override
  String get modelName => 'Model name';

  @override
  String get modelRequiredFields =>
      'Select a provider, enter a model name, and choose at least one capability';

  @override
  String get modelSaved => 'Model saved';

  @override
  String get streamingAdapterNotConfigured =>
      'Real-time streaming adapter is not configured; finish the QSO and review manually';

  @override
  String get streamingConnectionFailed =>
      'Real-time transcription could not connect. Recording did not start. Switch to transcription after recording and try again.';

  @override
  String get streamingConnectionClosed =>
      'The real-time transcription connection closed; the local recording was kept.';

  @override
  String get noStreamingTranscriptProduced =>
      'No live transcript was produced for this QSO; review audio or fill fields manually';

  @override
  String get microphonePermissionDenied =>
      'Microphone permission was not granted';

  @override
  String get noTranscriptionModelAssigned =>
      'No transcription model is assigned';

  @override
  String get assignedTranscriptionProviderMissing =>
      'Assigned transcription provider was not found';

  @override
  String get transcriptionModelWithoutSpeech =>
      'Assigned transcription model does not support speech';

  @override
  String get providerNotOpenAiCompatibleHttp =>
      'This provider is not supported for OpenAI-compatible HTTP transcription in the first version';

  @override
  String get audioFileMissing => 'Audio file does not exist';

  @override
  String get transcriptionRequestFailed => 'Transcription request failed';

  @override
  String get transcriptionResponseMissingText =>
      'Transcription response did not include text';

  @override
  String get assignedStructuringProviderMissing =>
      'Assigned structuring provider was not found';

  @override
  String get structuringModelWithoutCapability =>
      'Assigned structuring model does not support structuring';

  @override
  String get structuringRequestFailed => 'Structuring request failed';

  @override
  String get structuringResponseMissingJson =>
      'Structuring response did not include valid JSON';

  @override
  String get bandOrFrequencyRequired => 'Fill either band or frequency';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get noLogs => 'No QSO logs yet. Import audio or text to get started.';

  @override
  String get noLogsMatchFilters => 'No logs match the current filters';

  @override
  String get audioImportManualReview =>
      'Audio import was kept for manual review';

  @override
  String get exportHistory => 'Export history';

  @override
  String get noExportHistory => 'No export history yet';

  @override
  String get qsoCountUnit => 'QSOs';

  @override
  String get exportPath => 'File';

  @override
  String get filterSummary => 'Filters';

  @override
  String get reviewUnsavedTitle => 'Save your edits before leaving?';

  @override
  String get recordingOpenAppPermissions => 'Open app permissions';

  @override
  String get cockpitCounterpartyPower => 'TX power';

  @override
  String get reviewKeepEditing => 'Keep editing';

  @override
  String get reviewDiscardEdits => 'Discard edits';

  @override
  String get reviewChooseDateTime => 'Choose date and time';

  @override
  String get reviewFillField => 'Enter a value to review this field';

  @override
  String get exportConfirmedPending => 'Confirmed, awaiting export';

  @override
  String get exportHistoryLoadFailed => 'Could not load export history.';

  @override
  String get exportWriteFailed => 'Could not save the export. Try again.';

  @override
  String get exportFileNameUnavailable => 'Earlier export';

  @override
  String get exportOpenFile => 'Open exported file';

  @override
  String get exportOpenFailed => 'The exported file could not be opened.';

  @override
  String get exportPreviewTruncated =>
      'This preview shows the beginning of the file.';

  @override
  String exportHistoryWriteFailed(String fileName) {
    return 'Saved $fileName. The export history could not be updated.';
  }

  @override
  String get exportBandFromFrequency => 'Band derived from frequency';

  @override
  String get generatedLog => 'Generated QSO';

  @override
  String get errorDetail => 'Error';

  @override
  String get audioSource => 'Audio import';

  @override
  String get textSource => 'Text import';

  @override
  String get delete => 'Delete';

  @override
  String get localDataOverview => 'Local data overview';

  @override
  String get retainedAudioFiles => 'Retained audio files';

  @override
  String get rawTranscriptEntries => 'Raw transcript entries';

  @override
  String get deleteAllRetainedAudio => 'Delete retained audio';

  @override
  String get clearAllRawTranscripts => 'Clear raw transcripts';

  @override
  String get deleteAllRetainedAudioConfirm =>
      'Delete app-retained audio files and clear their log references? Audio files outside app storage will not be removed.';

  @override
  String get clearAllRawTranscriptsConfirm =>
      'Clear raw transcript text from QSO logs and import records? Structured QSO fields will be kept.';

  @override
  String get localDataCleanupComplete => 'Local data cleanup completed';

  @override
  String get deleteRetainedAudio => 'Delete retained audio';

  @override
  String get deleteRawTranscript => 'Delete raw transcript';

  @override
  String get deleteRetainedAudioConfirm =>
      'Delete this app-retained audio file and clear the log reference? Audio files outside app storage will not be removed.';

  @override
  String get deleteRawTranscriptConfirm =>
      'Clear this raw transcript text? Structured QSO fields will be kept.';

  @override
  String get noConfiguredProviders =>
      'No providers have been added yet. Add a provider before assigning models.';

  @override
  String get savedModels => 'Saved models';

  @override
  String get apiKeySaved => 'API key saved';

  @override
  String get apiKeyNotSaved => 'No API key saved';

  @override
  String get fetchModels => 'Fetch models';

  @override
  String get connectionTestSucceeded => 'Connection test succeeded';

  @override
  String get modelsFetched => 'models fetched';

  @override
  String get noModelsSaved => 'No saved models for the selected provider';

  @override
  String get baseUrlRequired => 'Base URL is required';

  @override
  String get modelListRequestFailed => 'Model list request failed';

  @override
  String get modelListEmpty => 'Model list response was empty';

  @override
  String get modelListAllCandidatesFailed => 'All model list endpoints failed';

  @override
  String get undo => 'Undo';

  @override
  String get rawTranscriptDeleted => 'Raw transcript cleared';

  @override
  String get retainedAudioDeleted => 'Audio deleted';

  @override
  String get contactInfo => 'Contact';

  @override
  String get operatorInfo => 'Operator';

  @override
  String get stationInfo => 'Station';

  @override
  String get notesSection => 'Notes';

  @override
  String get suggestedBand => 'Suggested band';

  @override
  String get invalidFrequency => 'Frequency must be between 0.1 and 30000 MHz';

  @override
  String get providerTypeHint => 'Choose a supported provider';

  @override
  String get baseUrlHint => 'Ends with /v1, e.g. https://api.openai.com/v1';

  @override
  String get apiKeyHint =>
      'Paste from the provider console. The API key is stored locally and sent directly to the selected third-party provider when making AI requests.';

  @override
  String get displayNameHint => 'Any label you recognize, e.g. My OpenAI';

  @override
  String get modelNameHint => 'Model ID, e.g. gpt-4o-mini / whisper-1';

  @override
  String get providerTemplate => 'Quick template';

  @override
  String get capabilityHint => 'Pick what this model can do';

  @override
  String get softwareUpdate => 'Software update';

  @override
  String get softwareUpdateDesc => 'Check the latest version and release notes';

  @override
  String get checkUpdate => 'Check';

  @override
  String get currentVersion => 'Current version';

  @override
  String get latestVersion => 'Latest version';

  @override
  String get upToDate => 'You are on the latest version';

  @override
  String get newVersionAvailable => 'A new version is available';

  @override
  String get updateNotes => 'Notes';

  @override
  String get goToDownload => 'GitHub download';

  @override
  String get updateCheckFailed => 'Update check failed';

  @override
  String get noReleaseAvailable => 'No release is available yet';

  @override
  String get retry => 'Retry';

  @override
  String get updatePreferences => 'Update settings';

  @override
  String get checkUpdatesOnStartup => 'Check for updates on startup';

  @override
  String get checkUpdatesOnStartupDesc => 'Check GitHub Releases';

  @override
  String get viewUpdate => 'View';

  @override
  String get updatePackage => 'Package';

  @override
  String get updateAsset => 'File';

  @override
  String get updateSize => 'Size';

  @override
  String get updateDigest => 'SHA-256';

  @override
  String get downloadProgress => 'Download progress';

  @override
  String get downloadAndOpenInstaller => 'Download and install';

  @override
  String get backgroundDownload => 'Background download';

  @override
  String get downloadThenOpenInstaller => 'Install after download';

  @override
  String get backgroundDownloading => 'Downloading in background';

  @override
  String get updateDownloaded => 'Download complete';

  @override
  String get openInstaller => 'Install';

  @override
  String get updateNetworkFailed => 'Network connection failed';

  @override
  String get updateTimeout => 'Request timed out';

  @override
  String get updateBadResponse =>
      'Release metadata was not in the expected format';

  @override
  String get updateFileSystemFailed => 'Could not write the package';

  @override
  String get updateChecksumMismatch => 'Package checksum did not match';

  @override
  String get installPermissionRequired =>
      'Allow this app to install unknown apps';

  @override
  String get installerUnavailable => 'No system installer is available';

  @override
  String get invalidApkPath => 'Package path is invalid';

  @override
  String get providerWithoutAsr =>
      'This provider does not support speech recognition';

  @override
  String get connectionTestFailed => 'Connection test failed';

  @override
  String get yourCallsign => 'Your callsign';

  @override
  String get yourCallsignHint =>
      'Enter your amateur radio callsign, e.g. BV2AAA';

  @override
  String get yourQth => 'My QTH (station location)';

  @override
  String get yourQthHint => 'e.g. Shanghai, or a grid locator like PM95';

  @override
  String get save => 'Save';

  @override
  String get contestSetup => 'Contest template';

  @override
  String get contestStart => 'Start contest session';

  @override
  String get contestClear => 'Clear contest template';

  @override
  String get contestSingle => 'Single operator · One station';

  @override
  String get contestEdition => 'Contest dates (UTC)';

  @override
  String get contestProvisionalRules =>
      '2027 dates are published. This template uses the 2026 rules. Check the 2027 rules before operating.';

  @override
  String get contestOwnCall => 'Callsign used on air';

  @override
  String get contestCallIssue => 'Enter the complete callsign used on air';

  @override
  String get contestLocation => 'Station location code';

  @override
  String get contestLocationHelp =>
      'Use the official US or Canadian location code, or enter DX for other stations.';

  @override
  String get contestPower => 'Power category';

  @override
  String get contestAssistance => 'QSO alerting assistance';

  @override
  String get contestAssisted => 'Assisted';

  @override
  String get contestUnassisted => 'Unassisted';

  @override
  String get contestCategoryBand => 'Entry band category';

  @override
  String get contestSelectCategory =>
      'Select the category you are operating in';

  @override
  String get contestExchange => 'Contest exchange';

  @override
  String get contestEditExchange => 'Enter exchange';

  @override
  String get contestSent => 'Sent by this station';

  @override
  String get contestReceived => 'Received by this station';

  @override
  String get contestSentSerial => 'Serial sent';

  @override
  String get contestReceivedSerial => 'Serial received';

  @override
  String get contestSerialHelp => 'Enter a serial from 001 to 999999.';

  @override
  String get contestSuggestedSerial =>
      'Saving reserves the serial. If you have sent it, save the record even if the exchange is incomplete.';

  @override
  String get contestSerialUsed =>
      'Another contact in this session has already used that serial. Enter the number you actually sent.';

  @override
  String get contestSerialLimit =>
      'The session has reached the Cabrillo serial limit.';

  @override
  String get contestSaveAndNext => 'Save exchange and move to next';

  @override
  String get contestPause => 'Pause recording';

  @override
  String get contestDiscardConfirm =>
      'Discard this unfinished log and its recording? Any allocated serial stays reserved. Keep completed contacts in the log.';

  @override
  String get contestDuplicate =>
      'Possible duplicate on this band in this session';

  @override
  String get contestReview => 'Review contest log';

  @override
  String get contestFixFields =>
      'Check the required contest fields before confirming and exporting.';

  @override
  String get contestTimeIssue => 'Date and time within the contest (UTC)';

  @override
  String get contestBandIssue => 'WPX frequency and band';

  @override
  String get contestModeIssue => 'SSB mode (SSB, LSB or USB)';

  @override
  String get contestReviewRule =>
      'Review what you logged during the contest. WPX rules prohibit correcting callsigns or exchanges after the contest using recordings, databases or other QSO confirmations.';

  @override
  String get contestPreview => 'Preview Cabrillo';

  @override
  String get contestSaveLocal => 'Save Cabrillo locally';

  @override
  String get contestSaved => 'Cabrillo saved.';

  @override
  String get sortDate => 'Date';

  @override
  String get sortNewestFirst => 'Newest first';

  @override
  String get sortOldestFirst => 'Oldest first';

  @override
  String get filterDimensionStatus => 'Status';

  @override
  String get filterDimensionBand => 'Band';

  @override
  String get filterDimensionMode => 'Mode';

  @override
  String get paste => 'Paste';

  @override
  String get transcriptionModelAfter =>
      'Model for transcription after recording';

  @override
  String get transcriptionModelStreaming => 'Real-time transcription model';

  @override
  String get tokenUsage => 'Cloud usage';

  @override
  String get tokenUsageDesc =>
      'Provider estimates, budget reminders and recording backfill';

  @override
  String get totalTokens => 'Total tokens';

  @override
  String get requestCount => 'Requests';

  @override
  String get promptTokens => 'Prompt';

  @override
  String get completionTokens => 'Completion';

  @override
  String get clearRecords => 'Clear records';

  @override
  String get noTokenRecords => 'No usage records yet';

  @override
  String get clearRecordsConfirm =>
      'Clear all local cloud usage records? Budget progress will use future records only.';

  @override
  String get taskTranscription => 'Transcribe after recording';

  @override
  String get taskStructuring => 'QSO structuring';

  @override
  String get taskStreaming => 'Real-time';

  @override
  String get usageUnknown => '—';

  @override
  String get failedReason => 'Failure reason';

  @override
  String get retrying => 'Retrying…';

  @override
  String get statusDraft2 => 'Draft';

  @override
  String get statusNeedsReview2 => 'Review';

  @override
  String get statusConfirmed2 => 'Confirmed';

  @override
  String get importedAsDraft => 'Imported as draft';

  @override
  String get callsignSetup => 'Callsign setup';

  @override
  String get callsignSetupDesc => 'Enter your callsign for quick QSO logging';

  @override
  String get stationEquipment => 'Station equipment';

  @override
  String get stationEquipmentDesc =>
      'Manage rigs, antennas, and power settings';

  @override
  String get equipmentName => 'Equipment name';

  @override
  String get equipmentNameHint => 'e.g. IC-7300, FT-991A';

  @override
  String get antennaName => 'Antenna';

  @override
  String get antennaNameHint => 'e.g. DP-80, Hexbeam';

  @override
  String get powerOptions => 'Power options';

  @override
  String get powerOptionWatts => 'Power';

  @override
  String get addPowerOption => 'Add power';

  @override
  String get editPowerOption => 'Edit power';

  @override
  String get savePowerOption => 'Apply edit';

  @override
  String get cancelPowerEdit => 'Cancel edit';

  @override
  String get powerOptionInvalid => 'Enter a power greater than 0, such as 0.5.';

  @override
  String get powerOptionDuplicate => 'This power is already listed.';

  @override
  String editPowerOptionValue(String value) {
    return 'Edit power $value';
  }

  @override
  String deletePowerOptionValue(String value) {
    return 'Remove power $value';
  }

  @override
  String get editEquipment => 'Edit equipment';

  @override
  String get equipmentNameRequired => 'Enter an equipment name.';

  @override
  String get equipmentNameDuplicate => 'This equipment name is already used.';

  @override
  String get equipmentSaveFailed => 'Could not save equipment. Try again.';

  @override
  String get addEquipment => 'Add equipment';

  @override
  String get noEquipmentSaved => 'No equipment configured yet';

  @override
  String get equipmentSaved => 'Equipment saved';

  @override
  String get power => 'Power';

  @override
  String get selectEquipment => 'Select equipment';

  @override
  String get rawText => 'Raw text';

  @override
  String get about => 'About';

  @override
  String get aboutDesc => 'App info, privacy policy, and credits';

  @override
  String get authorCallsign => 'Author callsign';

  @override
  String get appDescription => 'Local QSO logging tool.';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get openSourceCredits => 'Open Source Credits';

  @override
  String get relatedLinks => 'Related Links';

  @override
  String get contestMode => 'Contest';

  @override
  String get contestModeDesc => 'Fast QSO entry for contest operation';

  @override
  String get filter => 'Filter';

  @override
  String get noMoreData => 'No more data';

  @override
  String get pullToRefresh => 'Pull to refresh';

  @override
  String get recording => 'Recording';

  @override
  String get afterTranscribe => 'After recording';

  @override
  String get realtimeTranscribe => 'Real-time';

  @override
  String get stationSettings => 'Station settings';

  @override
  String get stationSettingsDesc => 'Callsign, rig, antenna and power';

  @override
  String get aiModels => 'AI models';

  @override
  String get transcriptionAndStructuring => 'Transcription and structuring';

  @override
  String get aiModelsDesc => 'Provider and model configuration';

  @override
  String get appSettings => 'App settings';

  @override
  String get appSettingsDesc => 'Language, audio, and update preferences';

  @override
  String get aiProcess => 'AI Process';

  @override
  String get discardAndRestart => 'Discard & restart';

  @override
  String get afterQsoRecorderHint =>
      'When you stop recording, the app transcribes the audio and prepares a QSO draft.';

  @override
  String get streamingStoppedHint => 'Recording stopped';

  @override
  String aboutAppVersion(Object version) {
    return 'Version $version';
  }

  @override
  String get privacyPolicyBody =>
      'QSO logs, audio, transcripts, and settings are stored locally by default. When you use AI or logbook features, the data required for the request and the relevant API key are sent directly to the third-party service you selected; the app does not proxy this content through its own servers.';

  @override
  String get openSourceCreditsBody =>
      'Built with Flutter, Riverpod, sqflite, record, file_picker, and many other open-source packages. See pubspec.yaml for the full dependency list.';

  @override
  String get relatedLinksBody =>
      'Project homepage, issue tracker, and release downloads are hosted on GitHub. Visit the Software Update screen to check for the latest release.';

  @override
  String get githubLink => 'GitHub Repository';

  @override
  String get continueButton => 'Continue';

  @override
  String get logbookUploads => 'Logbook uploads';

  @override
  String get logbookUploadsDesc => 'QRZ and LoTW upload settings';

  @override
  String get logbookSettingsSaved => 'Logbook settings saved';

  @override
  String get qrzApiKey => 'QRZ API key';

  @override
  String get qrzApiKeyHint =>
      'Required for QRZ Logbook API uploads. Stored locally.';

  @override
  String get lotwTqslRequired =>
      'LoTW uploads are not supported in this version. TQSL signing must be implemented before the app can send signed files.';

  @override
  String get confirmBeforeUpload =>
      'Confirm and save this QSO before uploading';

  @override
  String get upload => 'Upload';

  @override
  String get notUploaded => 'Not uploaded';

  @override
  String get uploadSucceeded => 'Uploaded';

  @override
  String get logbookUploadStale =>
      'Local QSO changed; QRZ still has the previous version';

  @override
  String get qrzUploadPendingUnknown =>
      'Upload result unknown. Check the entry on QRZ.';

  @override
  String get qrzBatchTitle => 'Upload to QRZ';

  @override
  String get qrzBatchSelect => 'Select logs';

  @override
  String qrzBatchSelected(int count) {
    return '$count selected';
  }

  @override
  String get qrzBatchSelectEligible => 'Select all eligible logs';

  @override
  String get qrzBatchNoRecords => 'No logs are available in this selection.';

  @override
  String get qrzBatchUnavailable => 'Upload unavailable';

  @override
  String get qrzBatchPreview => 'Preview upload';

  @override
  String qrzBatchConsent(int count) {
    return 'Send $count selected logs to the configured QRZ logbook. Expand any log to review the exact ADIF data that will be sent.';
  }

  @override
  String get qrzBatchViewAdif => 'View ADIF data';

  @override
  String get qrzBatchConfirm => 'Confirm and upload';

  @override
  String get qrzBatchResults => 'Upload results';

  @override
  String qrzBatchProgress(int done, int total) {
    return '$done of $total processed';
  }

  @override
  String get qrzBatchRetry => 'Preview failed logs for retry';

  @override
  String get qrzBatchStop => 'Stop after current log';

  @override
  String get qrzBatchStopping => 'Stopping after current log…';

  @override
  String get qrzBatchSelectMore => 'Select logs again';

  @override
  String get qrzBatchQueued => 'Waiting to send';

  @override
  String get qrzBatchSending => 'Uploading…';

  @override
  String get qrzBatchNotSent => 'Stopped before sending';

  @override
  String get qrzBatchLocalError =>
      'Could not start the upload locally. Reopen the selection to check its status.';

  @override
  String get qrzBatchFailed => 'QRZ rejected the upload. You can retry.';

  @override
  String get qrzBatchReady => 'Ready to upload';

  @override
  String get qrzBatchFmo => 'FMO logs cannot be uploaded to QRZ.';

  @override
  String get qrzBatchUnknown => 'Upload result unknown';

  @override
  String get qrzBatchChanged =>
      'The log or its upload status changed. Select it again to review the current data.';

  @override
  String get qrzBatchRemoved => 'The log has been removed.';

  @override
  String qrzBatchLastAttempt(String time) {
    return 'Last attempt · $time';
  }

  @override
  String qrzBatchLastSync(String time) {
    return 'Last sync · $time';
  }

  @override
  String get qrzBatchSaveEdits =>
      'Save and confirm the edits before uploading.';

  @override
  String get qrzBatchKeyMissing =>
      'Add a QRZ API key under Logbook uploads in Settings, then reopen this preview.';

  @override
  String get qrzBatchLoadError => 'Could not load the QRZ upload data.';

  @override
  String get qrzUploadSucceeded => 'Uploaded to QRZ';

  @override
  String get qrzUploadFailed => 'QRZ upload failed';

  @override
  String get qrzUploadRejected => 'QRZ rejected the QSO';

  @override
  String get qrzApiKeyRequired => 'QRZ API key is required';

  @override
  String get audioFormatWarningTitle => 'Audio format warning';

  @override
  String audioFormatWarningBody(
    String provider,
    String format,
    String supported,
  ) {
    return 'The current ASR model ($provider) may not support .$format format. Supported: $supported. Continue anyway?';
  }

  @override
  String get fmoRelay => 'FMO relay';

  @override
  String get startRecording => 'Start recording';

  @override
  String get endRecording => 'End recording';

  @override
  String get waitingToRecord => 'Waiting to record';

  @override
  String get startingRecording => 'Starting recording…';

  @override
  String get recordingRecognition => 'Recording ended. Processing…';

  @override
  String get fmoOptionalFields =>
      'Frequency, band, mode and RST are optional for FMO records.';

  @override
  String get fmoAdifExcluded =>
      'FMO records are available as CSV or transcript text.';

  @override
  String get fmoRadioFields => 'Optional radio fields';

  @override
  String get saveDraft => 'Save draft';

  @override
  String get keepPendingReview => 'Keep pending review';

  @override
  String get saveFailedQso => 'Save failed record';

  @override
  String get savingQso => 'Saving…';

  @override
  String get qsoConfirmRequirements =>
      'Complete the required fields and review the highlighted values to confirm.';

  @override
  String qsoSavedAs(String status) {
    return 'Saved as $status';
  }

  @override
  String get qsoSaveFailed => 'Could not save this QSO. Try saving again.';

  @override
  String get importDraftPrepared =>
      'Draft ready for review. Save it to add it to Logs.';

  @override
  String get importCancelled => 'Cancelled. No QSO was saved.';

  @override
  String get importSaved => 'Saved to Logs';

  @override
  String get importNotSaved => 'No QSO was saved';

  @override
  String get importHistoryFailed => 'Processing failed. No QSO was saved.';

  @override
  String get importManualReview =>
      'Automatic processing failed. You can enter or correct the fields manually.';

  @override
  String get importPreparationFailed =>
      'Could not prepare the import. Try importing again.';

  @override
  String get importHistoryLoadFailed => 'Could not load import history.';

  @override
  String get clearLogSearch => 'Clear search';

  @override
  String removeLogFilter(String filter) {
    return 'Remove filter: $filter';
  }

  @override
  String logCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count QSOs',
      one: '1 QSO',
    );
    return '$_temp0';
  }

  @override
  String reviewSourceExcerpt(String excerpt) {
    return 'Source excerpt: $excerpt';
  }

  @override
  String get logLoadFailed => 'Could not load QSO logs.';

  @override
  String get manualQso => 'Enter QSO manually';

  @override
  String get manualRequiredFields =>
      'Fill the required fields to confirm, or save for later.';

  @override
  String get skipSetup => 'Skip setup';

  @override
  String get invalidManualCallsign =>
      'Use letters and digits, with / for portable callsigns.';

  @override
  String get recordLocally => 'Record locally';

  @override
  String get recordLocallyDetail =>
      'Save audio for review or transcription later.';

  @override
  String get recordingLocalFallback =>
      'Real-time transcription is unavailable. Recording will stay on this device.';

  @override
  String get recordingStorageError =>
      'Could not finish saving the recording. Reopen the app to check for recoverable audio.';

  @override
  String get recordingNotificationHidden =>
      'Recording notifications are off. Return to this screen to stop and save.';

  @override
  String get recordingStartVisible =>
      'Return to the app and start the recording again.';

  @override
  String get recordingServiceUnavailable =>
      'Android could not keep this recording active. Start again from the recording screen.';

  @override
  String get recordingInputUnavailable =>
      'The audio source stopped. Check the recording for any saved audio.';

  @override
  String get recordingMicrophoneSilenced =>
      'Android muted the microphone. Check microphone access before recording again.';

  @override
  String get recordingRadioInterrupted =>
      'The radio audio connection was lost. Reconnect the radio or explicitly choose the phone microphone.';

  @override
  String get satelliteManualRadio =>
      'Satellite frequencies are entered manually. The radio reading shows the current receive frequency.';

  @override
  String get interruptedRecording =>
      'Recording was interrupted. You can play or process the audio that survived.';

  @override
  String get interruptedNoAudio =>
      'Recording was interrupted and no playable audio was found. You can enter the contact details here.';

  @override
  String get interruptedRecordingShort => 'Interrupted recording';

  @override
  String get discardInterruptedRecording => 'Discard interrupted recording';

  @override
  String get discardInterruptedRecordingConfirm =>
      'Delete this recording, its transcript and its unconfirmed QSO draft?';

  @override
  String get discardInterruptedRecordingFailed =>
      'Could not discard this recording. Reopen it and try again.';

  @override
  String get recordingsRecovered =>
      'Interrupted recordings are available in Logs for review.';

  @override
  String get recordingPending =>
      'Recording saved locally. Review it or send it to your configured AI service for processing.';

  @override
  String get recordingPendingShort => 'Audio pending';

  @override
  String get recordingProcessingFailed =>
      'Processing could not finish. Check your network and AI settings, then try again.';

  @override
  String get recordingProcessingFailedShort => 'Processing failed';

  @override
  String get processRecording => 'Process recording';

  @override
  String get processRecordingConsent =>
      'The configured AI services may receive audio, transcript text, and station details. Your current audio retention setting applies.';

  @override
  String get saveBeforeProcessing =>
      'Save your edits and reopen this log to process its recording.';

  @override
  String get localBackup => 'Local backup and restore';

  @override
  String get localBackupSubtitle =>
      'Copy logs, transcripts, retained audio, and preferences';

  @override
  String get backupScope =>
      'A backup includes logs and drafts, transcripts, QRZ upload status, import history, retained audio, and station and app preferences. The limit is 1 GB per file.';

  @override
  String get backupPrivacy =>
      'The backup is unencrypted and may contain recordings and personal information. Store it somewhere private. API keys, provider connections, and model configuration are excluded.';

  @override
  String get backupPreview => 'Backup preview';

  @override
  String backupContents(int logs, int segments, int audio) {
    return 'Logs and drafts: $logs · Transcript segments: $segments · Audio files: $audio';
  }

  @override
  String backupDuplicates(int count) {
    return 'Existing records are kept. $count log IDs from this backup already exist.';
  }

  @override
  String backupMissingAudio(int count) {
    return '$count audio references were unavailable when this backup was made.';
  }

  @override
  String get backupRestoreSettings => 'Fill in default preferences';

  @override
  String get backupRestoreSettingsDetail =>
      'Use backed-up preferences where this app still has default values.';

  @override
  String get backupCreate => 'Create backup';

  @override
  String get backupChoose => 'Choose backup file';

  @override
  String get backupConfirmRestore => 'Confirm restore';

  @override
  String get backupSaved => 'Backup saved.';

  @override
  String get backupWriteFailed =>
      'Could not save the backup. Check storage space and try again.';

  @override
  String get backupInvalid =>
      'Could not verify this backup. Choose a supported, complete backup file under 1 GB.';

  @override
  String backupRestored(int added, int skipped) {
    return 'Restored $added logs and skipped $skipped existing logs.';
  }

  @override
  String get backupRestoreFailed =>
      'Restore could not finish. Your existing logs were kept.';

  @override
  String get usageEstimateNotice =>
      'Estimates use public standard rates. Discounts, free quotas, taxes and charges outside this app may differ from your provider bill.';

  @override
  String get usageMonth => 'This month';

  @override
  String get usageLastMonth => 'Last month';

  @override
  String get usageAllTime => 'All time';

  @override
  String get usagePeriod => 'Usage period (local time)';

  @override
  String get usageValueUnknown => 'Unknown';

  @override
  String get usageNoData => 'No cloud calls in this period.';

  @override
  String get usageCalls => 'Recorded calls';

  @override
  String get usageCallSummary =>
      'Each HTTP attempt or real-time connection counts once. Legacy records contain successful responses only.';

  @override
  String get usageDuration => 'Audio duration';

  @override
  String usagePartialDuration(String duration, String count) {
    return '$duration measured; $count calls unmeasured';
  }

  @override
  String usageSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get usageEstimate => 'Estimated cost';

  @override
  String usagePartialCost(String count) {
    return '$count calls with unknown cost';
  }

  @override
  String get usageAfterRecording => 'After recording';

  @override
  String get usageRealtime => 'Real-time transcription';

  @override
  String get usageBackfill => 'Recording backfill';

  @override
  String get usageStructure => 'QSO structuring';

  @override
  String get usageAudioImport => 'Audio import';

  @override
  String get usageConnectionCheck => 'Provider connection test';

  @override
  String get usageLegacy => 'Legacy calls';

  @override
  String usageUnconfirmed(String count) {
    return '$count failed or unconfirmed attempts';
  }

  @override
  String usageRateMinute(String price) {
    return '$price per audio minute · OpenAI standard API';
  }

  @override
  String usageRateSecond(String price) {
    return '$price per audio second · Alibaba Cloud Model Studio Beijing';
  }

  @override
  String usageRateTokens(String input, String output) {
    return '$input input and $output output per million text tokens · OpenAI standard API at uncached rates';
  }

  @override
  String get usageRateUnknown =>
      'Pricing basis unknown for this model or endpoint.';

  @override
  String get usageRateSource => 'Open official pricing';

  @override
  String get usageBudget => 'Monthly budget reminders';

  @override
  String get usageBudgetEdit => 'Edit budgets';

  @override
  String get usageBudgetHint =>
      'Set a limit per currency. Leave it blank to disable that reminder. The app reminds you once per currency each calendar month when known estimates reach the limit.';

  @override
  String usageBudgetProgress(String spent, String limit) {
    return '$spent estimated / $limit budget';
  }

  @override
  String usageBudgetReached(String currencies) {
    return 'Estimated cloud usage reached your $currencies monthly budget.';
  }

  @override
  String get usageBudgetInvalid =>
      'Enter an amount greater than zero, or leave blank.';

  @override
  String get usageBudgetNone => 'No monthly budget set.';

  @override
  String get usageWifiOnly => 'Wi-Fi only for recording backfill';

  @override
  String get usageWifiDesc =>
      'Queued station recordings resume on Wi-Fi while the app is open. Manual retries wait for a usable connection.';

  @override
  String get usagePause => 'Pause cloud backfill';

  @override
  String get usagePauseDesc =>
      'Keep queued recordings and audio on this device. Resume to continue previously authorized backfill.';

  @override
  String get usageDeferred =>
      'Recording kept locally. Check the connection and the cloud backfill settings before retrying.';

  @override
  String get usageReadFailed =>
      'Could not read cloud usage. Try reopening this page.';

  @override
  String get usageSaveFailed => 'Could not save the setting. Try again.';

  @override
  String get usageNetworkWifi => 'Current connection: Wi-Fi';

  @override
  String get usageNetworkOther => 'Current connection: wired, mobile or VPN';

  @override
  String get usageNetworkOffline => 'Current connection: offline';

  @override
  String get usageNetworkUnknown => 'Current connection: unverified';

  @override
  String get localAsrTab => 'Local after';

  @override
  String get localAsrTitle => 'On-device transcription';

  @override
  String get localAsrEnable => 'Use on-device transcription';

  @override
  String get localAsrSettingsHelp =>
      'Transcribe saved recordings in Chinese and English on this device, without an API key. Audio and transcript stay on the device.';

  @override
  String get localAsrRecordHelp =>
      'With the model installed, recordings are transcribed on this device after saving. Open the saved recording to retry.';

  @override
  String localAsrRequirements(String bytes) {
    return 'Multilingual ? $bytes bytes (30.7 MiB) ? 64-bit Android (arm64 or x86-64). 2 GB RAM or more recommended.';
  }

  @override
  String localAsrInstalled(String bytes) {
    return 'Installed ? $bytes bytes';
  }

  @override
  String get localAsrNotInstalled => 'Model not installed';

  @override
  String localAsrProgress(String received, String total) {
    return '$received / $total bytes';
  }

  @override
  String get localAsrProcess => 'Transcribe on device';

  @override
  String get localAsrPending =>
      'Recording saved. Use the on-device model or edit the log manually.';

  @override
  String get localAsrDownload => 'Download model';

  @override
  String get localAsrDownloadAgain => 'Download model again';

  @override
  String get localAsrSources => 'Sources and licenses';

  @override
  String get localAsrModelAttribution =>
      'Model weights · OpenAI Whisper tiny, converted to Q5_1 by the whisper.cpp project and hosted on Hugging Face. MIT license.';

  @override
  String get localAsrEngineAttribution =>
      'On-device engine · whisper.cpp v1.9.6 by the ggml authors. MIT license. Redistribution requires keeping the corresponding copyright and license notices.';

  @override
  String localAsrManualImport(String fileName) {
    return 'To install manually, save $fileName from the model source to your device, then select it with Import model file. The app verifies the file before installing it.';
  }

  @override
  String get localAsrModelSource => 'Model source file';

  @override
  String get localAsrModelLicense => 'Model MIT license';

  @override
  String get localAsrEngineLicense => 'Engine source and MIT license';

  @override
  String get localAsrLinkFailed =>
      'Could not open the link. The source and license summary is available here.';

  @override
  String get localAsrImport => 'Import model file';

  @override
  String get localAsrVerify => 'Verify model';

  @override
  String get localAsrDelete => 'Delete model';

  @override
  String get localAsrInstallSuccess => 'Model verified and installed.';

  @override
  String get localAsrVerifySuccess => 'Model integrity verified.';

  @override
  String get localAsrDeleteSuccess => 'Model deleted.';

  @override
  String get localAsrUnsupported =>
      'On-device transcription requires 64-bit Android.';

  @override
  String get localAsrMissing =>
      'Install the model in Settings ? On-device transcription, then retry.';

  @override
  String get localAsrCorrupt =>
      'Model size or checksum is incorrect. Download or import the supported file again.';

  @override
  String get localAsrBusy =>
      'The model is in use. Try again when the current operation finishes.';

  @override
  String get localAsrSpace => 'Free up storage for the model, then retry.';

  @override
  String get localAsrDownloadFailed =>
      'Model download failed. Check the connection or import the model file.';

  @override
  String get localAsrDownloadTimeout =>
      'The model connection or transfer timed out. Retry, or save the file from a computer and import it.';

  @override
  String get localAsrDownloadDns =>
      'The model host could not be resolved. Check your network or import the downloaded file.';

  @override
  String get localAsrDownloadTls =>
      'A secure connection to the model host failed. You can import a verified model file.';

  @override
  String get localAsrDownloadSource =>
      'The model host could not serve the file. Retry or import the downloaded file.';

  @override
  String get localAsrCopyDiagnostics => 'Copy model diagnostics';

  @override
  String get localAsrImportHelp =>
      'If the phone cannot download the file, save the same file to Downloads from a computer and choose Import model file. The app verifies the file.';

  @override
  String get localAsrStorage =>
      'Could not open or save the model file. Check storage and try again.';

  @override
  String get localAsrCancelled => 'Model transfer cancelled.';

  @override
  String get localAsrAudio =>
      'On-device transcription requires a 16 kHz mono PCM WAV recording.';

  @override
  String get localAsrTooLong =>
      'This recording exceeds the two-hour on-device processing limit.';

  @override
  String get localAsrEmpty =>
      'No speech was recognized. Play the recording or edit the log manually.';

  @override
  String get localAsrFailed =>
      'On-device transcription failed. The saved recording is available for retry.';

  @override
  String get segmentReviewTitle => 'Review recording segments';

  @override
  String get segmentReviewHelp =>
      'Listen to the transcript clips. Check a boundary to split, or clear it to merge. Changes apply within this recording.';

  @override
  String get segmentReviewProtected =>
      'Saved confirmations or form edits protect these boundaries. You can still check the transcript evidence.';

  @override
  String get segmentReviewUntimed =>
      'Valid transcript timing is needed to change boundaries. Review the text here and replay the recording from the draft.';

  @override
  String get segmentReviewLoadError =>
      'Could not load this recording. Reopen its current draft if it was changed.';

  @override
  String get segmentReviewSaveError =>
      'Could not save the boundaries. Try again, or reopen the recording if its draft changed.';

  @override
  String get segmentUseSuggestions => 'Select suggested boundaries';

  @override
  String segmentPartCount(int count) {
    return 'Drafts for this recording: $count';
  }

  @override
  String get segmentUseEvidence => 'Use evidence in this draft';

  @override
  String get segmentFieldEvidence => 'Field evidence in this draft';

  @override
  String get segmentUnassignedCall => 'Station unverified';

  @override
  String get segmentUnassignedReport => 'RST direction unverified';

  @override
  String get segmentSplitHere => 'Start a new contact here';

  @override
  String segmentSuggestedCall(String callsign) {
    return 'Suggested next contact: $callsign';
  }

  @override
  String get segmentCallTarget => 'Call target';

  @override
  String get segmentCallThirdParty => 'Third party';

  @override
  String get segmentCallOverheard => 'Overheard';

  @override
  String get segmentApplyBoundaries => 'Save recording boundaries';

  @override
  String get segmentOtherQth => 'Other station QTH';

  @override
  String get segmentOtherRig => 'Other station rig';

  @override
  String get segmentOtherAntenna => 'Other station antenna';

  @override
  String get segmentOtherPower => 'Other station power';

  @override
  String get fieldTemplate => 'Field activity template';

  @override
  String get fieldOrdinary => 'General QSO';

  @override
  String get fieldStartSession => 'Start field session';

  @override
  String get fieldQsoActivity => 'Field activity';

  @override
  String get fieldEditActivity => 'Edit activity details';

  @override
  String get fieldActivationNumber => 'Activation ID';

  @override
  String get fieldActivationNumberHelp =>
      'Optional identifier for this activation.';

  @override
  String get fieldHunterHelp =>
      'Leave blank when only the other station is activating.';

  @override
  String fieldOwnReference(String program) {
    return 'My $program reference';
  }

  @override
  String fieldContactReference(String program) {
    return 'Contact’s $program reference';
  }

  @override
  String fieldInvalidReference(String program, String example) {
    return 'Enter a $program reference like $example.';
  }

  @override
  String get fieldSavedCallsign => 'Callsign saved with this activity session.';

  @override
  String get fieldContactChanged =>
      'The current contact has changed. Reopen activity details to edit it.';

  @override
  String get fieldExportSession => 'Export this session';

  @override
  String get fieldExportReviewed => 'Confirmed and exported';

  @override
  String get recordingSetup => 'Recording setup';

  @override
  String get recordingSetupHelp =>
      'Choose how to capture your next contact. You can change this on Record.';

  @override
  String get recordOnly => 'Record only';

  @override
  String get deviceTranscription => 'On-device transcription';

  @override
  String get cloudTranscription => 'Cloud after recording';

  @override
  String get cloudTranscriptionTab => 'Cloud later';

  @override
  String get recordSetupLocalTab => 'On device';

  @override
  String get liveCaptions => 'Live captions';

  @override
  String get optionalLogAi => 'AI log drafting (optional)';

  @override
  String get optionalLogAiHelp =>
      'Sends transcript and station details to the chosen service. Transcription works independently. Charges may apply.';

  @override
  String get setupLocalAudio => 'Audio stays on this device.';

  @override
  String get setupDeviceHelp =>
      'Transcribe recordings on this device after saving. Retry from Review.';

  @override
  String get setupCloudAudio =>
      'Sends phone audio to the selected service when recording ends. Charges may apply.';

  @override
  String get setupLiveAudio =>
      'Sends audio to Qwen during recording. Charges may apply.';

  @override
  String get setupRadioAfter =>
      'VR-N76 audio stays on this device in this mode. Use on-device transcription from Review.';

  @override
  String get setupCurrentMode => 'Selected on Record';

  @override
  String get setupCanUse => 'Available';

  @override
  String get setupNeedsConfig => 'Needs setup';

  @override
  String get setupUnchecked => 'Configured · Unverified';

  @override
  String get setupChecked => 'Connection verified';

  @override
  String setupSelectedService(String name) {
    return 'Current service: $name';
  }

  @override
  String get setupAvailableActions => 'Set up transcription';

  @override
  String get setupManageService => 'Change service';

  @override
  String get setupUseMode => 'Use on Record';

  @override
  String get setupSavedKey => 'Saved key ••••••••';

  @override
  String get setupKeyNeeded => 'Enter an API key for this service and address.';

  @override
  String setupNewService(String name) {
    return 'Add $name';
  }

  @override
  String get setupChooseService => 'Choose a service';

  @override
  String get setupAdvanced => 'Advanced settings';

  @override
  String get setupSaveFailed =>
      'Could not save setup. Check your inputs and try again.';

  @override
  String get setupLoadFailed => 'Could not read setup. Try again.';

  @override
  String get setupNoSafeProbe =>
      'Availability is checked when you use this service.';

  @override
  String get setupDisableAi => 'Turn off AI log drafting';

  @override
  String get setupEnableDevice => 'Use on-device transcription';

  @override
  String get setupDeviceInstalledIdle => 'Installed · inactive';

  @override
  String get setupDeviceReady => 'Installed · enabled';

  @override
  String get setupDeviceLoading => 'Reading model status…';

  @override
  String get setupDeviceVerify => 'Checking the model file…';

  @override
  String get setupDeviceImport => 'Importing the model…';

  @override
  String get setupDeviceFailed =>
      'Download failed. Retry or import a model file.';

  @override
  String get setupRadioService => 'Live service';

  @override
  String get setupRadioAuthorized => 'Upload authorized';

  @override
  String get setupRadioNotAuthorized => 'Upload needs your permission';

  @override
  String get setupRadioConnect => 'Connect VR-N76';

  @override
  String get setupRadioAllow => 'Authorize live captions';

  @override
  String get setupRecordCloud => 'Start cloud recording';

  @override
  String get setupRecordLive => 'Start live captions';

  @override
  String get setupModelAdvancedHint =>
      'Enter a compatible model ID for this task.';

  @override
  String get setupProviderChanged =>
      'Enter the API key again when the service address changes.';

  @override
  String get setupConfigureAi => 'Set up AI drafting';

  @override
  String get setupManageLocal => 'Manage on-device model';

  @override
  String get setupGoToRecord => 'Go to Record';

  @override
  String get setupCurrentShort => 'Selected';

  @override
  String get setupUseShort => 'Use';

  @override
  String get setupSetUpShort => 'Set up';

  @override
  String get setupInstallShort => 'Install';

  @override
  String get setupManageShort => 'Manage';

  @override
  String get setupChangeShort => 'Change';

  @override
  String get setupLoading => 'Checking setup…';

  @override
  String get setupAiOff => 'Off';

  @override
  String get setupDeviceAudioShort => 'Transcribes saved audio on this device.';

  @override
  String get setupCloudAudioShort =>
      'Uploads after recording. Charges may apply.';

  @override
  String get setupLiveAudioShort =>
      'Uploads during recording. Charges may apply.';

  @override
  String get setupAiAudioShort =>
      'Sends text and station details. Charges may apply.';

  @override
  String setupManageTask(String task) {
    return 'Change service for $task';
  }

  @override
  String get setupRadioLinked => 'Bluetooth connected';

  @override
  String get setupRadioDisconnected => 'Bluetooth disconnected';

  @override
  String get satelliteQso => 'Satellite QSO';

  @override
  String get satelliteStartSession => 'Start satellite session';

  @override
  String get satelliteCardTx => 'Uplink TX';

  @override
  String get satelliteName => 'Satellite name';

  @override
  String get satelliteUplink => 'Uplink (local TX)';

  @override
  String get satelliteDownlink => 'Downlink (local RX)';

  @override
  String get satelliteUnknown => 'Unknown';

  @override
  String get satelliteOptional => 'Leave unknown values blank.';

  @override
  String get satelliteInvalidName =>
      'Use ASCII characters in the ADIF satellite name.';

  @override
  String get satelliteRequirements =>
      'Enter the callsign, time, and both signal reports to confirm.';

  @override
  String satelliteDirectionValue(String direction, String value) {
    return '$direction · $value';
  }
}
