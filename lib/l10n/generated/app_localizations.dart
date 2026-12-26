import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @qslTracking.
  ///
  /// In en, this message translates to:
  /// **'QSL status'**
  String get qslTracking;

  /// No description provided for @qslOutgoing.
  ///
  /// In en, this message translates to:
  /// **'Outgoing'**
  String get qslOutgoing;

  /// No description provided for @qslIncoming.
  ///
  /// In en, this message translates to:
  /// **'Incoming'**
  String get qslIncoming;

  /// No description provided for @qslUnmarked.
  ///
  /// In en, this message translates to:
  /// **'Unmarked'**
  String get qslUnmarked;

  /// No description provided for @qslPending.
  ///
  /// In en, this message translates to:
  /// **'Pending confirmation'**
  String get qslPending;

  /// No description provided for @qslSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get qslSent;

  /// No description provided for @qslReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get qslReceived;

  /// No description provided for @qslSaveTracking.
  ///
  /// In en, this message translates to:
  /// **'Save QSL status'**
  String get qslSaveTracking;

  /// No description provided for @qslTrackingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the QSL status.'**
  String get qslTrackingLoadFailed;

  /// No description provided for @qslTrackingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the QSL status. Try again.'**
  String get qslTrackingSaveFailed;

  /// No description provided for @qslTrackingChanged.
  ///
  /// In en, this message translates to:
  /// **'The QSL status changed. Close this dialog and reopen it to see the latest status.'**
  String get qslTrackingChanged;

  /// No description provided for @qsoMapTitle.
  ///
  /// In en, this message translates to:
  /// **'QSO map'**
  String get qsoMapTitle;

  /// No description provided for @qsoMapReport.
  ///
  /// In en, this message translates to:
  /// **'Report preview'**
  String get qsoMapReport;

  /// No description provided for @qsoMapLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load confirmed logs.'**
  String get qsoMapLoadFailed;

  /// No description provided for @qsoMapWorld.
  ///
  /// In en, this message translates to:
  /// **'World'**
  String get qsoMapWorld;

  /// No description provided for @qsoMapRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get qsoMapRegion;

  /// No description provided for @qsoMapGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get qsoMapGrid;

  /// No description provided for @qsoMapEastAsia.
  ///
  /// In en, this message translates to:
  /// **'East Asia'**
  String get qsoMapEastAsia;

  /// No description provided for @qsoMapLocated.
  ///
  /// In en, this message translates to:
  /// **'Stations in view'**
  String get qsoMapLocated;

  /// No description provided for @qsoMapUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown location'**
  String get qsoMapUnknown;

  /// No description provided for @qsoMapEmpty.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet'**
  String get qsoMapEmpty;

  /// No description provided for @qsoMapEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Confirm and save QSOs to see contacts, distances and grids here.'**
  String get qsoMapEmptyHint;

  /// No description provided for @qsoMapNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching contacts'**
  String get qsoMapNoResults;

  /// No description provided for @qsoMapNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Clear the filters to see contacts from all logs.'**
  String get qsoMapNoResultsHint;

  /// No description provided for @qsoMapUnknownHint.
  ///
  /// In en, this message translates to:
  /// **'Logs without a contact location are excluded from distances and grids.'**
  String get qsoMapUnknownHint;

  /// No description provided for @qsoMapUnknownAction.
  ///
  /// In en, this message translates to:
  /// **'View missing locations'**
  String get qsoMapUnknownAction;

  /// No description provided for @qsoMapBackToImport.
  ///
  /// In en, this message translates to:
  /// **'Import logs'**
  String get qsoMapBackToImport;

  /// No description provided for @qsoMapMissingOrigin.
  ///
  /// In en, this message translates to:
  /// **'Distances need the station location recorded with each QSO.'**
  String get qsoMapMissingOrigin;

  /// No description provided for @qsoMapDistanceNote.
  ///
  /// In en, this message translates to:
  /// **'Great-circle lines show contact relationships. Metrics use all matching logs.'**
  String get qsoMapDistanceNote;

  /// No description provided for @qsoMapGridNote.
  ///
  /// In en, this message translates to:
  /// **'Maidenhead cells span 2° longitude × 1° latitude. Metrics use all matching logs.'**
  String get qsoMapGridNote;

  /// No description provided for @qsoMapFarthest.
  ///
  /// In en, this message translates to:
  /// **'Farthest'**
  String get qsoMapFarthest;

  /// No description provided for @qsoMapFirst.
  ///
  /// In en, this message translates to:
  /// **'First contacts'**
  String get qsoMapFirst;

  /// No description provided for @qsoMapFirstNote.
  ///
  /// In en, this message translates to:
  /// **'First in confirmed logs'**
  String get qsoMapFirstNote;

  /// No description provided for @qsoMapStationUnit.
  ///
  /// In en, this message translates to:
  /// **'stations'**
  String get qsoMapStationUnit;

  /// No description provided for @qsoMapGridUnit.
  ///
  /// In en, this message translates to:
  /// **'grids'**
  String get qsoMapGridUnit;

  /// No description provided for @qsoMapProgress.
  ///
  /// In en, this message translates to:
  /// **'Grid progress'**
  String get qsoMapProgress;

  /// No description provided for @qsoMapLogLocation.
  ///
  /// In en, this message translates to:
  /// **'Logged location'**
  String get qsoMapLogLocation;

  /// No description provided for @qsoMapGridEstimate.
  ///
  /// In en, this message translates to:
  /// **'Grid estimate'**
  String get qsoMapGridEstimate;

  /// No description provided for @qsoMapOutlineRetry.
  ///
  /// In en, this message translates to:
  /// **'Reload offline map'**
  String get qsoMapOutlineRetry;

  /// No description provided for @qsoMapFilters.
  ///
  /// In en, this message translates to:
  /// **'Filter contacts'**
  String get qsoMapFilters;

  /// No description provided for @qsoMapFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Activity, time, band, mode and rig update the map and statistics together.'**
  String get qsoMapFilterHint;

  /// No description provided for @qsoMapActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get qsoMapActivity;

  /// No description provided for @qsoMapTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get qsoMapTime;

  /// No description provided for @qsoMapThisSession.
  ///
  /// In en, this message translates to:
  /// **'Station session'**
  String get qsoMapThisSession;

  /// No description provided for @qsoMapAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get qsoMapAllTime;

  /// No description provided for @qsoMapDates.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get qsoMapDates;

  /// No description provided for @qsoMapDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get qsoMapDone;

  /// No description provided for @qsoMapNewGrid.
  ///
  /// In en, this message translates to:
  /// **'New grid'**
  String get qsoMapNewGrid;

  /// No description provided for @qsoMapLogFields.
  ///
  /// In en, this message translates to:
  /// **'Map log details'**
  String get qsoMapLogFields;

  /// No description provided for @qsoMapLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a 4-, 6- or 8-character Maidenhead grid, or decimal latitude and longitude separated by a comma. Leave unknown fields blank.'**
  String get qsoMapLocationHint;

  /// No description provided for @qsoMapStationLocationHint.
  ///
  /// In en, this message translates to:
  /// **'For the map, enter a Maidenhead grid or decimal latitude, longitude.'**
  String get qsoMapStationLocationHint;

  /// No description provided for @qsoMapInvalidLocation.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid grid or latitude, longitude.'**
  String get qsoMapInvalidLocation;

  /// No description provided for @qsoMapContactLocation.
  ///
  /// In en, this message translates to:
  /// **'Contact location'**
  String get qsoMapContactLocation;

  /// No description provided for @qsoMapOrigin.
  ///
  /// In en, this message translates to:
  /// **'Station location'**
  String get qsoMapOrigin;

  /// No description provided for @qsoMapOriginMarker.
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get qsoMapOriginMarker;

  /// No description provided for @qsoMapDxccCode.
  ///
  /// In en, this message translates to:
  /// **'DXCC entity code'**
  String get qsoMapDxccCode;

  /// No description provided for @qsoMapStationReport.
  ///
  /// In en, this message translates to:
  /// **'Station report'**
  String get qsoMapStationReport;

  /// No description provided for @qsoMapMonthReport.
  ///
  /// In en, this message translates to:
  /// **'Monthly report'**
  String get qsoMapMonthReport;

  /// No description provided for @qsoMapYearReport.
  ///
  /// In en, this message translates to:
  /// **'Annual report'**
  String get qsoMapYearReport;

  /// No description provided for @qsoMapReportHint.
  ///
  /// In en, this message translates to:
  /// **'Monthly and annual periods use device local time. Activity, band, mode and rig filters still apply.'**
  String get qsoMapReportHint;

  /// No description provided for @qsoMapCurrentFilter.
  ///
  /// In en, this message translates to:
  /// **'Current map selection'**
  String get qsoMapCurrentFilter;

  /// No description provided for @qsoMapSaveReport.
  ///
  /// In en, this message translates to:
  /// **'Save file'**
  String get qsoMapSaveReport;

  /// No description provided for @qsoMapShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get qsoMapShare;

  /// No description provided for @qsoMapPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy preview'**
  String get qsoMapPrivacy;

  /// No description provided for @qsoMapHideCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Hide precise coordinates'**
  String get qsoMapHideCoordinates;

  /// No description provided for @qsoMapFourGrid.
  ///
  /// In en, this message translates to:
  /// **'Four-character grids only'**
  String get qsoMapFourGrid;

  /// No description provided for @qsoMapShowCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Include exact coordinates stored in the logs'**
  String get qsoMapShowCoordinates;

  /// No description provided for @qsoMapHideCalls.
  ///
  /// In en, this message translates to:
  /// **'Hide callsigns'**
  String get qsoMapHideCalls;

  /// No description provided for @qsoMapConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed QSOs'**
  String get qsoMapConfirmed;

  /// No description provided for @qsoMapBusiest.
  ///
  /// In en, this message translates to:
  /// **'Busiest hours'**
  String get qsoMapBusiest;

  /// No description provided for @qsoMapReportSaved.
  ///
  /// In en, this message translates to:
  /// **'Report saved.'**
  String get qsoMapReportSaved;

  /// No description provided for @qsoMapReportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the report action.'**
  String get qsoMapReportFailed;

  /// No description provided for @qsoMapContacts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 QSO} other{{count} QSOs}}'**
  String qsoMapContacts(int count);

  /// No description provided for @qsoMapUnknownCount.
  ///
  /// In en, this message translates to:
  /// **'{count} stations lack locations and are excluded from distances and grids'**
  String qsoMapUnknownCount(int count);

  /// No description provided for @qsoMapWorldCount.
  ///
  /// In en, this message translates to:
  /// **'World · {count, plural, =1{1 station} other{{count} stations}}'**
  String qsoMapWorldCount(int count);

  /// No description provided for @qsoMapVisibleCount.
  ///
  /// In en, this message translates to:
  /// **'{view} · {visible} / {total} stations'**
  String qsoMapVisibleCount(String view, int visible, int total);

  /// No description provided for @qsoMapExpandCluster.
  ///
  /// In en, this message translates to:
  /// **'Open region for {count} stations'**
  String qsoMapExpandCluster(int count);

  /// No description provided for @qsoMapCoincidentStations.
  ///
  /// In en, this message translates to:
  /// **'List {count} stations at this position'**
  String qsoMapCoincidentStations(int count);

  /// No description provided for @qsoMapStationAction.
  ///
  /// In en, this message translates to:
  /// **'{call}, open {count, plural, =1{1 log} other{{count} logs}}'**
  String qsoMapStationAction(String call, int count);

  /// No description provided for @qsoMapNewGrids.
  ///
  /// In en, this message translates to:
  /// **'New +{count}'**
  String qsoMapNewGrids(int count);

  /// No description provided for @qsoMapRelatedLogs.
  ///
  /// In en, this message translates to:
  /// **'Matching logs · {count}'**
  String qsoMapRelatedLogs(int count);

  /// No description provided for @qsoMapOriginSource.
  ///
  /// In en, this message translates to:
  /// **'Station location · {source} · {grid}'**
  String qsoMapOriginSource(String source, String grid);

  /// No description provided for @qsoMapDistanceLog.
  ///
  /// In en, this message translates to:
  /// **'Distance for the QSO on {time}'**
  String qsoMapDistanceLog(String time);

  /// No description provided for @qsoMapApproxDistance.
  ///
  /// In en, this message translates to:
  /// **'About {distance} km'**
  String qsoMapApproxDistance(String distance);

  /// No description provided for @qsoMapApply.
  ///
  /// In en, this message translates to:
  /// **'View {count} QSOs'**
  String qsoMapApply(int count);

  /// No description provided for @qsoMapReportTotals.
  ///
  /// In en, this message translates to:
  /// **'{total} QSOs · {first} first contacts · {grids} grids · {newGrids} new'**
  String qsoMapReportTotals(int total, int first, int grids, int newGrids);

  /// No description provided for @qsoMapEntityEvidence.
  ///
  /// In en, this message translates to:
  /// **'DXCC · {count} recorded entities ({codes}) · {missing} QSOs lack a code'**
  String qsoMapEntityEvidence(int count, String codes, int missing);

  /// No description provided for @qsoMapRemoteGrids.
  ///
  /// In en, this message translates to:
  /// **'Contact grids · {grids}'**
  String qsoMapRemoteGrids(String grids);

  /// No description provided for @qsoMapHoursEvidence.
  ///
  /// In en, this message translates to:
  /// **'Busiest local hours · {hours} ({zone}) · {count} QSOs'**
  String qsoMapHoursEvidence(String hours, String zone, int count);

  /// No description provided for @qsoMapCallList.
  ///
  /// In en, this message translates to:
  /// **'Callsigns · {calls}'**
  String qsoMapCallList(String calls);

  /// No description provided for @vrn76Title.
  ///
  /// In en, this message translates to:
  /// **'VR-N76 Bluetooth RX'**
  String get vrn76Title;

  /// No description provided for @vrn76LoadingDevices.
  ///
  /// In en, this message translates to:
  /// **'Loading paired devices…'**
  String get vrn76LoadingDevices;

  /// No description provided for @vrn76Choose.
  ///
  /// In en, this message translates to:
  /// **'Paired device'**
  String get vrn76Choose;

  /// No description provided for @vrn76Unnamed.
  ///
  /// In en, this message translates to:
  /// **'Unnamed paired device'**
  String get vrn76Unnamed;

  /// No description provided for @vrn76NoDevices.
  ///
  /// In en, this message translates to:
  /// **'No paired Bluetooth Classic devices. Pair your VR-N76 in Android settings.'**
  String get vrn76NoDevices;

  /// No description provided for @vrn76Connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get vrn76Connect;

  /// No description provided for @vrn76ConnectOnly.
  ///
  /// In en, this message translates to:
  /// **'Connect only'**
  String get vrn76ConnectOnly;

  /// No description provided for @vrn76ReconnectOnly.
  ///
  /// In en, this message translates to:
  /// **'Reconnect only'**
  String get vrn76ReconnectOnly;

  /// No description provided for @vrn76ConnectRecord.
  ///
  /// In en, this message translates to:
  /// **'Connect and record'**
  String get vrn76ConnectRecord;

  /// No description provided for @vrn76Reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get vrn76Reconnect;

  /// No description provided for @vrn76Disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get vrn76Disconnect;

  /// No description provided for @vrn76UsePhone.
  ///
  /// In en, this message translates to:
  /// **'Use phone microphone'**
  String get vrn76UsePhone;

  /// No description provided for @vrn76Monitor.
  ///
  /// In en, this message translates to:
  /// **'Listen on phone'**
  String get vrn76Monitor;

  /// No description provided for @vrn76AllowLive.
  ///
  /// In en, this message translates to:
  /// **'Allow cloud real-time transcription for this connection'**
  String get vrn76AllowLive;

  /// No description provided for @vrn76LiveHelp.
  ///
  /// In en, this message translates to:
  /// **'Starting a recording in real-time mode sends received audio to the configured provider. Authorize each connection separately.'**
  String get vrn76LiveHelp;

  /// No description provided for @vrn76RealtimeBeforeConnect.
  ///
  /// In en, this message translates to:
  /// **'Starting now records locally. For real-time transcription, connect first, authorize this connection, and set up a model.'**
  String get vrn76RealtimeBeforeConnect;

  /// No description provided for @radioChannelReceive.
  ///
  /// In en, this message translates to:
  /// **'Channel reception'**
  String get radioChannelReceive;

  /// No description provided for @radioLocalTransmit.
  ///
  /// In en, this message translates to:
  /// **'Local transmission'**
  String get radioLocalTransmit;

  /// No description provided for @radioUncertainSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Attribution unconfirmed'**
  String get radioUncertainSpeaker;

  /// No description provided for @radioTransmitNoAudio.
  ///
  /// In en, this message translates to:
  /// **'No confirmed local voice was captured'**
  String get radioTransmitNoAudio;

  /// No description provided for @vrn76RealtimePermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription is not authorized for this connection. Open the Bluetooth panel before starting the next recording.'**
  String get vrn76RealtimePermissionNeeded;

  /// No description provided for @vrn76RealtimeModelNeeded.
  ///
  /// In en, this message translates to:
  /// **'A real-time model or its credentials are missing. Finish setup in AI models.'**
  String get vrn76RealtimeModelNeeded;

  /// No description provided for @vrn76RealtimeFailed.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription stopped. Audio is still saved locally. Retry before the next recording.'**
  String get vrn76RealtimeFailed;

  /// No description provided for @vrn76SetRealtimeModel.
  ///
  /// In en, this message translates to:
  /// **'Set up real-time transcription'**
  String get vrn76SetRealtimeModel;

  /// No description provided for @vrn76StationCloudDisabled.
  ///
  /// In en, this message translates to:
  /// **'This station session is local. To transcribe in real time, allow cloud processing when starting a new session.'**
  String get vrn76StationCloudDisabled;

  /// No description provided for @vrn76LocalModeSelected.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription runs after recording. Change the processing mode before the next segment.'**
  String get vrn76LocalModeSelected;

  /// No description provided for @vrn76DiagAsr.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription'**
  String get vrn76DiagAsr;

  /// No description provided for @vrn76DiagAsrConfigured.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription setup'**
  String get vrn76DiagAsrConfigured;

  /// No description provided for @vrn76DiagAsrAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Authorized for this connection'**
  String get vrn76DiagAsrAuthorized;

  /// No description provided for @vrn76DiagAsrFrames.
  ///
  /// In en, this message translates to:
  /// **'PCM batches passed to the live service'**
  String get vrn76DiagAsrFrames;

  /// No description provided for @vrn76DiagAsrResults.
  ///
  /// In en, this message translates to:
  /// **'Partial / final subtitle events'**
  String get vrn76DiagAsrResults;

  /// No description provided for @vrn76CaptureLocal.
  ///
  /// In en, this message translates to:
  /// **'Record locally · transcribe after recording'**
  String get vrn76CaptureLocal;

  /// No description provided for @vrn76CaptureNote.
  ///
  /// In en, this message translates to:
  /// **'Incoming radio audio may only include the other station.'**
  String get vrn76CaptureNote;

  /// No description provided for @vrn76Source.
  ///
  /// In en, this message translates to:
  /// **'VR-N76 · Bluetooth RX'**
  String get vrn76Source;

  /// No description provided for @vrn76Connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to radio…'**
  String get vrn76Connecting;

  /// No description provided for @vrn76Waiting.
  ///
  /// In en, this message translates to:
  /// **'Connected · waiting for audio'**
  String get vrn76Waiting;

  /// No description provided for @vrn76Receiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving Bluetooth audio'**
  String get vrn76Receiving;

  /// No description provided for @vrn76Disconnected.
  ///
  /// In en, this message translates to:
  /// **'Radio audio disconnected'**
  String get vrn76Disconnected;

  /// No description provided for @vrn76NotConnected.
  ///
  /// In en, this message translates to:
  /// **'Connect the VR-N76 audio service before recording.'**
  String get vrn76NotConnected;

  /// No description provided for @vrn76LinkGap.
  ///
  /// In en, this message translates to:
  /// **'Radio connection broke. Audio before the gap stays in its recording segment.'**
  String get vrn76LinkGap;

  /// No description provided for @vrn76DecodedGap.
  ///
  /// In en, this message translates to:
  /// **'Some received audio frames could not be decoded.'**
  String get vrn76DecodedGap;

  /// No description provided for @vrn76Unsupported.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth Classic is unavailable on this Android device.'**
  String get vrn76Unsupported;

  /// No description provided for @vrn76Denied.
  ///
  /// In en, this message translates to:
  /// **'Allow Nearby devices in Android app permissions to connect.'**
  String get vrn76Denied;

  /// No description provided for @vrn76Off.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth in Android settings.'**
  String get vrn76Off;

  /// No description provided for @vrn76Busy.
  ///
  /// In en, this message translates to:
  /// **'The radio service did not open. Check that the radio is on and release the audio or control connection in HT if it is occupied, then retry.'**
  String get vrn76Busy;

  /// No description provided for @vrn76Unpaired.
  ///
  /// In en, this message translates to:
  /// **'Choose a device that is still paired in Android.'**
  String get vrn76Unpaired;

  /// No description provided for @vrn76TryAgain.
  ///
  /// In en, this message translates to:
  /// **'Radio connection failed. Try again.'**
  String get vrn76TryAgain;

  /// No description provided for @vrn76Diagnostic.
  ///
  /// In en, this message translates to:
  /// **'Copy connection diagnostics'**
  String get vrn76Diagnostic;

  /// No description provided for @vrn76Copied.
  ///
  /// In en, this message translates to:
  /// **'Connection diagnostics copied'**
  String get vrn76Copied;

  /// No description provided for @vrn76Display.
  ///
  /// In en, this message translates to:
  /// **'Cockpit'**
  String get vrn76Display;

  /// No description provided for @radioStyle.
  ///
  /// In en, this message translates to:
  /// **'Radio display style'**
  String get radioStyle;

  /// No description provided for @radioBoard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get radioBoard;

  /// No description provided for @radioSim.
  ///
  /// In en, this message translates to:
  /// **'Simulated radio'**
  String get radioSim;

  /// No description provided for @radioMatch.
  ///
  /// In en, this message translates to:
  /// **'Match the connected radio model'**
  String get radioMatch;

  /// No description provided for @radioHint.
  ///
  /// In en, this message translates to:
  /// **'Read-only generic display, also used for unmatched models. Bluetooth support is unchanged.'**
  String get radioHint;

  /// No description provided for @radioGeneric.
  ///
  /// In en, this message translates to:
  /// **'Generic'**
  String get radioGeneric;

  /// No description provided for @radioRecord.
  ///
  /// In en, this message translates to:
  /// **'Log frequency'**
  String get radioRecord;

  /// No description provided for @cockpitUnread.
  ///
  /// In en, this message translates to:
  /// **'Go to latest, {count} unread'**
  String cockpitUnread(Object count);

  /// No description provided for @cockpitEarliest.
  ///
  /// In en, this message translates to:
  /// **'Go to earliest'**
  String get cockpitEarliest;

  /// No description provided for @vrn76DisplayHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose which radio readings and conversation fields appear in the cockpit.'**
  String get vrn76DisplayHelp;

  /// No description provided for @vrn76Readings.
  ///
  /// In en, this message translates to:
  /// **'Radio readings'**
  String get vrn76Readings;

  /// No description provided for @vrn76Counterparty.
  ///
  /// In en, this message translates to:
  /// **'Other station'**
  String get vrn76Counterparty;

  /// No description provided for @vrn76Frequency.
  ///
  /// In en, this message translates to:
  /// **'Receive frequency'**
  String get vrn76Frequency;

  /// No description provided for @vrn76Number.
  ///
  /// In en, this message translates to:
  /// **'Channel number'**
  String get vrn76Number;

  /// No description provided for @vrn76Name.
  ///
  /// In en, this message translates to:
  /// **'Channel name'**
  String get vrn76Name;

  /// No description provided for @vrn76Side.
  ///
  /// In en, this message translates to:
  /// **'A/B and dual watch'**
  String get vrn76Side;

  /// No description provided for @vrn76Battery.
  ///
  /// In en, this message translates to:
  /// **'Radio battery'**
  String get vrn76Battery;

  /// No description provided for @vrn76Signal.
  ///
  /// In en, this message translates to:
  /// **'RF receive signal'**
  String get vrn76Signal;

  /// No description provided for @vrn76Connection.
  ///
  /// In en, this message translates to:
  /// **'Connection and audio level'**
  String get vrn76Connection;

  /// No description provided for @vrn76Updated.
  ///
  /// In en, this message translates to:
  /// **'Last tuning update'**
  String get vrn76Updated;

  /// No description provided for @vrn76NoReading.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get vrn76NoReading;

  /// No description provided for @vrn76ControlWaiting.
  ///
  /// In en, this message translates to:
  /// **'Reading radio…'**
  String get vrn76ControlWaiting;

  /// No description provided for @vrn76ControlUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Radio readings disconnected.'**
  String get vrn76ControlUnavailable;

  /// No description provided for @vrn76ControlPartial.
  ///
  /// In en, this message translates to:
  /// **'Some readings are missing. Retry in the Bluetooth panel.'**
  String get vrn76ControlPartial;

  /// No description provided for @vrn76ControlFailed.
  ///
  /// In en, this message translates to:
  /// **'Radio readings could not connect. If HT is connected, disconnect it and retry.'**
  String get vrn76ControlFailed;

  /// No description provided for @vrn76ControlUnrecognized.
  ///
  /// In en, this message translates to:
  /// **'Radio not recognized. Check the paired device in the Bluetooth panel.'**
  String get vrn76ControlUnrecognized;

  /// No description provided for @vrn76ControlReady.
  ///
  /// In en, this message translates to:
  /// **'Radio readings connected'**
  String get vrn76ControlReady;

  /// No description provided for @vrn76RetryControl.
  ///
  /// In en, this message translates to:
  /// **'Retry readings'**
  String get vrn76RetryControl;

  /// No description provided for @vrn76DiagnosticTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection diagnostics'**
  String get vrn76DiagnosticTitle;

  /// No description provided for @vrn76DiagPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview redacted summary'**
  String get vrn76DiagPreview;

  /// No description provided for @vrn76DiagRecording.
  ///
  /// In en, this message translates to:
  /// **'N76 recording'**
  String get vrn76DiagRecording;

  /// No description provided for @vrn76DiagStarted.
  ///
  /// In en, this message translates to:
  /// **'Recording started'**
  String get vrn76DiagStarted;

  /// No description provided for @vrn76DiagEnded.
  ///
  /// In en, this message translates to:
  /// **'Recording ended'**
  String get vrn76DiagEnded;

  /// No description provided for @vrn76DiagWritten.
  ///
  /// In en, this message translates to:
  /// **'Audio written locally'**
  String get vrn76DiagWritten;

  /// No description provided for @vrn76DiagLastWritten.
  ///
  /// In en, this message translates to:
  /// **'Last audio written'**
  String get vrn76DiagLastWritten;

  /// No description provided for @vrn76DiagAudioSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String vrn76DiagAudioSeconds(String seconds);

  /// No description provided for @vrn76DiagNoRecording.
  ///
  /// In en, this message translates to:
  /// **'No radio recording since the app opened.'**
  String get vrn76DiagNoRecording;

  /// No description provided for @vrn76DiagTimeline.
  ///
  /// In en, this message translates to:
  /// **'Recent events'**
  String get vrn76DiagTimeline;

  /// No description provided for @vrn76DiagNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No connection or recording events yet.'**
  String get vrn76DiagNoEvents;

  /// No description provided for @vrn76DiagFresh.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get vrn76DiagFresh;

  /// No description provided for @vrn76DiagStale.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get vrn76DiagStale;

  /// No description provided for @vrn76DiagUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Currently unavailable'**
  String get vrn76DiagUnavailable;

  /// No description provided for @vrn76DiagReconnectHelp.
  ///
  /// In en, this message translates to:
  /// **'The audio link is closed. Check Logs for any retained recording, then reconnect from the Bluetooth panel.'**
  String get vrn76DiagReconnectHelp;

  /// No description provided for @vrn76DiagControlBusy.
  ///
  /// In en, this message translates to:
  /// **'The readings link could not open. Check that the radio is on. If HT is using the link, disconnect it in HT before retrying readings.'**
  String get vrn76DiagControlBusy;

  /// No description provided for @vrn76DiagAsrRecovery.
  ///
  /// In en, this message translates to:
  /// **'Live transcription is unavailable. Play back or transcribe the retained recording from Logs.'**
  String get vrn76DiagAsrRecovery;

  /// No description provided for @vrn76DiagReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Manual reconnect'**
  String get vrn76DiagReconnecting;

  /// No description provided for @vrn76DiagAudioConnected.
  ///
  /// In en, this message translates to:
  /// **'Audio link connected'**
  String get vrn76DiagAudioConnected;

  /// No description provided for @vrn76DiagAudioClosed.
  ///
  /// In en, this message translates to:
  /// **'Audio link closed'**
  String get vrn76DiagAudioClosed;

  /// No description provided for @vrn76DiagControlConnected.
  ///
  /// In en, this message translates to:
  /// **'Readings link connected'**
  String get vrn76DiagControlConnected;

  /// No description provided for @vrn76DiagControlClosed.
  ///
  /// In en, this message translates to:
  /// **'Readings link closed'**
  String get vrn76DiagControlClosed;

  /// No description provided for @vrn76DiagRouteChanged.
  ///
  /// In en, this message translates to:
  /// **'Tuning or channel changed'**
  String get vrn76DiagRouteChanged;

  /// No description provided for @vrn76DiagLateReply.
  ///
  /// In en, this message translates to:
  /// **'Late reading reply discarded'**
  String get vrn76DiagLateReply;

  /// No description provided for @vrn76DiagInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Recording interrupted'**
  String get vrn76DiagInterrupted;

  /// No description provided for @vrn76DiagSegmentCut.
  ///
  /// In en, this message translates to:
  /// **'New recording segment'**
  String get vrn76DiagSegmentCut;

  /// No description provided for @vrn76DiagPreserved.
  ///
  /// In en, this message translates to:
  /// **'WAV preserved'**
  String get vrn76DiagPreserved;

  /// No description provided for @vrn76DiagBackground.
  ///
  /// In en, this message translates to:
  /// **'App moved to background'**
  String get vrn76DiagBackground;

  /// No description provided for @vrn76DiagForeground.
  ///
  /// In en, this message translates to:
  /// **'App returned to foreground'**
  String get vrn76DiagForeground;

  /// No description provided for @vrn76DiagRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh checks'**
  String get vrn76DiagRefresh;

  /// No description provided for @vrn76DiagSystem.
  ///
  /// In en, this message translates to:
  /// **'System Bluetooth'**
  String get vrn76DiagSystem;

  /// No description provided for @vrn76DiagPermission.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices permission'**
  String get vrn76DiagPermission;

  /// No description provided for @vrn76DiagBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth adapter'**
  String get vrn76DiagBluetooth;

  /// No description provided for @vrn76DiagAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get vrn76DiagAllowed;

  /// No description provided for @vrn76DiagDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get vrn76DiagDenied;

  /// No description provided for @vrn76DiagOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get vrn76DiagOn;

  /// No description provided for @vrn76DiagOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get vrn76DiagOff;

  /// No description provided for @vrn76DiagUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get vrn76DiagUnknown;

  /// No description provided for @vrn76DiagNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get vrn76DiagNotConnected;

  /// No description provided for @vrn76DiagPaired.
  ///
  /// In en, this message translates to:
  /// **'{count} paired'**
  String vrn76DiagPaired(int count);

  /// No description provided for @vrn76DiagSelectedPaired.
  ///
  /// In en, this message translates to:
  /// **'Selected device is still paired'**
  String get vrn76DiagSelectedPaired;

  /// No description provided for @vrn76DiagOpeningControl.
  ///
  /// In en, this message translates to:
  /// **'Opening the readings connection…'**
  String get vrn76DiagOpeningControl;

  /// No description provided for @vrn76DiagIdentifying.
  ///
  /// In en, this message translates to:
  /// **'Readings connection open. Identifying the radio…'**
  String get vrn76DiagIdentifying;

  /// No description provided for @vrn76DiagPartial.
  ///
  /// In en, this message translates to:
  /// **'Radio identified. Some readings are missing.'**
  String get vrn76DiagPartial;

  /// No description provided for @vrn76DiagCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check system Bluetooth. Refresh to try again.'**
  String get vrn76DiagCheckFailed;

  /// No description provided for @vrn76DiagChooseDevice.
  ///
  /// In en, this message translates to:
  /// **'Return to the Bluetooth panel, select your paired radio, and connect.'**
  String get vrn76DiagChooseDevice;

  /// No description provided for @vrn76DiagRetryHelp.
  ///
  /// In en, this message translates to:
  /// **'Retry readings independently to keep any recording running.'**
  String get vrn76DiagRetryHelp;

  /// No description provided for @vrn76DiagControl.
  ///
  /// In en, this message translates to:
  /// **'Readings connection and handshake'**
  String get vrn76DiagControl;

  /// No description provided for @vrn76DiagFirmware.
  ///
  /// In en, this message translates to:
  /// **'Radio firmware (protocol value)'**
  String get vrn76DiagFirmware;

  /// No description provided for @vrn76DiagIdentity.
  ///
  /// In en, this message translates to:
  /// **'Device info reply'**
  String get vrn76DiagIdentity;

  /// No description provided for @vrn76DiagReplyFormat.
  ///
  /// In en, this message translates to:
  /// **'Device info format'**
  String get vrn76DiagReplyFormat;

  /// No description provided for @vrn76DiagStatus.
  ///
  /// In en, this message translates to:
  /// **'Radio status reply'**
  String get vrn76DiagStatus;

  /// No description provided for @vrn76DiagAudio.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth audio'**
  String get vrn76DiagAudio;

  /// No description provided for @vrn76DiagAudioLink.
  ///
  /// In en, this message translates to:
  /// **'Audio connection'**
  String get vrn76DiagAudioLink;

  /// No description provided for @vrn76DiagFrames.
  ///
  /// In en, this message translates to:
  /// **'Valid / rejected frames'**
  String get vrn76DiagFrames;

  /// No description provided for @vrn76DiagLastAudio.
  ///
  /// In en, this message translates to:
  /// **'Last valid audio'**
  String get vrn76DiagLastAudio;

  /// No description provided for @vrn76DiagNoReply.
  ///
  /// In en, this message translates to:
  /// **'No valid data yet'**
  String get vrn76DiagNoReply;

  /// No description provided for @vrn76DiagAge.
  ///
  /// In en, this message translates to:
  /// **'Valid data received {seconds}s ago'**
  String vrn76DiagAge(int seconds);

  /// No description provided for @vrn76DiagTimeouts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 timeout} other{{count} timeouts}}'**
  String vrn76DiagTimeouts(int count);

  /// No description provided for @vrn76Vfo.
  ///
  /// In en, this message translates to:
  /// **'VFO'**
  String get vrn76Vfo;

  /// No description provided for @vrn76Selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get vrn76Selected;

  /// No description provided for @vrn76ActiveRx.
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get vrn76ActiveRx;

  /// No description provided for @vrn76Dual.
  ///
  /// In en, this message translates to:
  /// **'Dual watch'**
  String get vrn76Dual;

  /// No description provided for @vrn76RxUnknown.
  ///
  /// In en, this message translates to:
  /// **'Receive side unknown'**
  String get vrn76RxUnknown;

  /// No description provided for @vrn76Level.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get vrn76Level;

  /// No description provided for @vrn76Conflict.
  ///
  /// In en, this message translates to:
  /// **'Conflicting transcript evidence'**
  String get vrn76Conflict;

  /// No description provided for @vrn76CounterpartyLocal.
  ///
  /// In en, this message translates to:
  /// **'Record locally and transcribe on-device during review.'**
  String get vrn76CounterpartyLocal;

  /// No description provided for @quickRecap.
  ///
  /// In en, this message translates to:
  /// **'Quick recap'**
  String get quickRecap;

  /// No description provided for @quickRecapFromTranscript.
  ///
  /// In en, this message translates to:
  /// **'Use transcript for recap'**
  String get quickRecapFromTranscript;

  /// No description provided for @quickRecapHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter a contact in one sentence. The app reads it on this device. The time defaults to now and can be changed in review.'**
  String get quickRecapHelp;

  /// No description provided for @quickRecapTranscriptHelp.
  ///
  /// In en, this message translates to:
  /// **'Check or shorten the transcript to one contact. The app reads this text on this device.'**
  String get quickRecapTranscriptHelp;

  /// No description provided for @quickRecapRadioTranscriptHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the radio transcript for reference and enter your own contact summary. The app reads your summary on this device.'**
  String get quickRecapRadioTranscriptHelp;

  /// No description provided for @quickRecapInput.
  ///
  /// In en, this message translates to:
  /// **'Contact recap'**
  String get quickRecapInput;

  /// No description provided for @quickRecapExample.
  ///
  /// In en, this message translates to:
  /// **'Example: Worked BG4ABC, 14.270 MHz, USB, sent 59, received 57.'**
  String get quickRecapExample;

  /// No description provided for @quickRecapNoContact.
  ///
  /// In en, this message translates to:
  /// **'No clear contact found. Add the other station’s call sign or specify the frequency and a sent or received report.'**
  String get quickRecapNoContact;

  /// No description provided for @quickRecapReview.
  ///
  /// In en, this message translates to:
  /// **'Review recap'**
  String get quickRecapReview;

  /// No description provided for @quickRecapVoiceHelp.
  ///
  /// In en, this message translates to:
  /// **'To dictate, use your existing recording and transcription settings in Record. Then open the draft and choose Use transcript for recap.'**
  String get quickRecapVoiceHelp;

  /// No description provided for @cockpitTranscript.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get cockpitTranscript;

  /// No description provided for @cockpitSegmentNumber.
  ///
  /// In en, this message translates to:
  /// **'Segment {number}'**
  String cockpitSegmentNumber(int number);

  /// No description provided for @cockpitNextSegmentNumber.
  ///
  /// In en, this message translates to:
  /// **'Next segment {number}'**
  String cockpitNextSegmentNumber(int number);

  /// No description provided for @cockpitCurrentQso.
  ///
  /// In en, this message translates to:
  /// **'Current QSO'**
  String get cockpitCurrentQso;

  /// No description provided for @cockpitTitle.
  ///
  /// In en, this message translates to:
  /// **'Full-screen QSO'**
  String get cockpitTitle;

  /// No description provided for @cockpitExit.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get cockpitExit;

  /// No description provided for @cockpitDay.
  ///
  /// In en, this message translates to:
  /// **'Switch to daylight'**
  String get cockpitDay;

  /// No description provided for @cockpitNight.
  ///
  /// In en, this message translates to:
  /// **'Switch to night'**
  String get cockpitNight;

  /// No description provided for @cockpitSession.
  ///
  /// In en, this message translates to:
  /// **'Station overview'**
  String get cockpitSession;

  /// No description provided for @cockpitRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent contacts'**
  String get cockpitRecent;

  /// No description provided for @cockpitFinishSegment.
  ///
  /// In en, this message translates to:
  /// **'Finish segment'**
  String get cockpitFinishSegment;

  /// No description provided for @cockpitEndQuestion.
  ///
  /// In en, this message translates to:
  /// **'End this station session?'**
  String get cockpitEndQuestion;

  /// No description provided for @cockpitEndDetail.
  ///
  /// In en, this message translates to:
  /// **'This stops the current recording and closes this session. Saved contacts remain available.'**
  String get cockpitEndDetail;

  /// No description provided for @cockpitFollow.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get cockpitFollow;

  /// No description provided for @cockpitLatest.
  ///
  /// In en, this message translates to:
  /// **'Go to latest'**
  String get cockpitLatest;

  /// No description provided for @cockpitPartial.
  ///
  /// In en, this message translates to:
  /// **'Recognizing…'**
  String get cockpitPartial;

  /// No description provided for @cockpitStable.
  ///
  /// In en, this message translates to:
  /// **'Recognized'**
  String get cockpitStable;

  /// No description provided for @cockpitConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting for live transcription…'**
  String get cockpitConnecting;

  /// No description provided for @cockpitUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Live transcription is unavailable. Check the model and network.'**
  String get cockpitUnavailable;

  /// No description provided for @cockpitStationLive.
  ///
  /// In en, this message translates to:
  /// **'Transcribe during this session'**
  String get cockpitStationLive;

  /// No description provided for @cockpitStationLiveDetail.
  ///
  /// In en, this message translates to:
  /// **'Send audio to the configured real-time model while recording. This may use data and incur charges.'**
  String get cockpitStationLiveDetail;

  /// No description provided for @cockpitListening.
  ///
  /// In en, this message translates to:
  /// **'Listening for speech…'**
  String get cockpitListening;

  /// No description provided for @cockpitNoInput.
  ///
  /// In en, this message translates to:
  /// **'No microphone data yet'**
  String get cockpitNoInput;

  /// No description provided for @cockpitUnknownSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Unidentified speaker'**
  String get cockpitUnknownSpeaker;

  /// No description provided for @cockpitSelf.
  ///
  /// In en, this message translates to:
  /// **'My station'**
  String get cockpitSelf;

  /// No description provided for @cockpitOther.
  ///
  /// In en, this message translates to:
  /// **'Other station'**
  String get cockpitOther;

  /// No description provided for @cockpitArchive.
  ///
  /// In en, this message translates to:
  /// **'Segment transcript'**
  String get cockpitArchive;

  /// No description provided for @cockpitSessionTime.
  ///
  /// In en, this message translates to:
  /// **'Session time'**
  String get cockpitSessionTime;

  /// No description provided for @cockpitTime.
  ///
  /// In en, this message translates to:
  /// **'Segment time'**
  String get cockpitTime;

  /// No description provided for @stationPracticeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm example'**
  String get stationPracticeConfirm;

  /// No description provided for @stationNextParameters.
  ///
  /// In en, this message translates to:
  /// **'Parameters for the next contact'**
  String get stationNextParameters;

  /// No description provided for @stationServiceProbeDetail.
  ///
  /// In en, this message translates to:
  /// **'Send a short sample prompt and the API key to the selected service. The service may charge for the request.'**
  String get stationServiceProbeDetail;

  /// No description provided for @stationMode.
  ///
  /// In en, this message translates to:
  /// **'Station sessions'**
  String get stationMode;

  /// No description provided for @stationStart.
  ///
  /// In en, this message translates to:
  /// **'Start station session'**
  String get stationStart;

  /// No description provided for @stationEnd.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get stationEnd;

  /// No description provided for @stationNext.
  ///
  /// In en, this message translates to:
  /// **'Next station'**
  String get stationNext;

  /// No description provided for @stationResume.
  ///
  /// In en, this message translates to:
  /// **'Resume recording'**
  String get stationResume;

  /// No description provided for @stationReview.
  ///
  /// In en, this message translates to:
  /// **'Review this session'**
  String get stationReview;

  /// No description provided for @stationParameters.
  ///
  /// In en, this message translates to:
  /// **'Station parameters'**
  String get stationParameters;

  /// No description provided for @stationLocation.
  ///
  /// In en, this message translates to:
  /// **'My station location'**
  String get stationLocation;

  /// No description provided for @stationProfiles.
  ///
  /// In en, this message translates to:
  /// **'Presets and favorites'**
  String get stationProfiles;

  /// No description provided for @stationPreset.
  ///
  /// In en, this message translates to:
  /// **'Radio preset'**
  String get stationPreset;

  /// No description provided for @stationFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite frequency'**
  String get stationFavorite;

  /// No description provided for @stationRepeater.
  ///
  /// In en, this message translates to:
  /// **'Favorite repeater'**
  String get stationRepeater;

  /// No description provided for @stationAddProfile.
  ///
  /// In en, this message translates to:
  /// **'Add preset or favorite'**
  String get stationAddProfile;

  /// No description provided for @stationPick.
  ///
  /// In en, this message translates to:
  /// **'Use preset or favorite'**
  String get stationPick;

  /// No description provided for @stationKeepAwake.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on while recording'**
  String get stationKeepAwake;

  /// No description provided for @stationCloud.
  ///
  /// In en, this message translates to:
  /// **'Allow automatic cloud processing'**
  String get stationCloud;

  /// No description provided for @stationCloudDetail.
  ///
  /// In en, this message translates to:
  /// **'Send completed segments to the configured model services in order. This can use data and incur charges.'**
  String get stationCloudDetail;

  /// No description provided for @stationQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued for processing'**
  String get stationQueued;

  /// No description provided for @stationProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing segment…'**
  String get stationProcessing;

  /// No description provided for @stationLocal.
  ///
  /// In en, this message translates to:
  /// **'Local recording only'**
  String get stationLocal;

  /// No description provided for @stationNoAudio.
  ///
  /// In en, this message translates to:
  /// **'No playable audio'**
  String get stationNoAudio;

  /// No description provided for @stationCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct a boundary'**
  String get stationCorrect;

  /// No description provided for @stationDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard segment'**
  String get stationDiscard;

  /// No description provided for @stationDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete this segment and its recording?'**
  String get stationDiscardConfirm;

  /// No description provided for @stationJoin.
  ///
  /// In en, this message translates to:
  /// **'Join with previous segment'**
  String get stationJoin;

  /// No description provided for @stationJoinConfirm.
  ///
  /// In en, this message translates to:
  /// **'Join the audio and remove this boundary? The earlier time, parameters and reviewed fields are kept. You can process the merged audio again.'**
  String get stationJoinConfirm;

  /// No description provided for @stationNothing.
  ///
  /// In en, this message translates to:
  /// **'No completed segments yet'**
  String get stationNothing;

  /// No description provided for @stationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Callsign pending'**
  String get stationUnknown;

  /// No description provided for @microphoneInput.
  ///
  /// In en, this message translates to:
  /// **'Microphone input level'**
  String get microphoneInput;

  /// No description provided for @stationCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current segment'**
  String get stationCurrent;

  /// No description provided for @stationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed segments'**
  String get stationCompleted;

  /// No description provided for @stationPractice.
  ///
  /// In en, this message translates to:
  /// **'Practice with an example'**
  String get stationPractice;

  /// No description provided for @stationPracticeLabel.
  ///
  /// In en, this message translates to:
  /// **'Practice example'**
  String get stationPracticeLabel;

  /// No description provided for @stationPracticeDetail.
  ///
  /// In en, this message translates to:
  /// **'Complete the sample contact and confirm it. Practice stays on this screen.'**
  String get stationPracticeDetail;

  /// No description provided for @stationPracticeDone.
  ///
  /// In en, this message translates to:
  /// **'Practice contact confirmed'**
  String get stationPracticeDone;

  /// No description provided for @stationPracticeHint.
  ///
  /// In en, this message translates to:
  /// **'Example report from W1AW: sent 59, received 57.'**
  String get stationPracticeHint;

  /// No description provided for @stationServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the service. Check your connection and the service URL, then retry.'**
  String get stationServiceUnavailable;

  /// No description provided for @stationServiceDenied.
  ///
  /// In en, this message translates to:
  /// **'The service rejected the credentials. Check the API key and model access, then retry.'**
  String get stationServiceDenied;

  /// No description provided for @stationServiceRate.
  ///
  /// In en, this message translates to:
  /// **'The service is limiting requests. Check the account quota or retry later.'**
  String get stationServiceRate;

  /// No description provided for @stationServiceUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter the provider’s HTTPS address or a local HTTP address.'**
  String get stationServiceUrl;

  /// No description provided for @stationServiceModel.
  ///
  /// In en, this message translates to:
  /// **'The model is unavailable. Check its ID and endpoint, then retry.'**
  String get stationServiceModel;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'QSO Scribe'**
  String get appTitle;

  /// No description provided for @appTitleZh.
  ///
  /// In en, this message translates to:
  /// **'Tonglian Notes'**
  String get appTitleZh;

  /// No description provided for @adifImport.
  ///
  /// In en, this message translates to:
  /// **'Import ADIF logs'**
  String get adifImport;

  /// No description provided for @adifImportDesc.
  ///
  /// In en, this message translates to:
  /// **'Preview an ADI file and add contacts locally.'**
  String get adifImportDesc;

  /// No description provided for @adifPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview ADIF import'**
  String get adifPreview;

  /// No description provided for @adifPreviewDesc.
  ///
  /// In en, this message translates to:
  /// **'Uncheck rows to skip them. Open a possible duplicate to compare contacts and choose whether to keep both.'**
  String get adifPreviewDesc;

  /// No description provided for @adifNewCount.
  ///
  /// In en, this message translates to:
  /// **'New ({count})'**
  String adifNewCount(int count);

  /// No description provided for @adifDuplicateCount.
  ///
  /// In en, this message translates to:
  /// **'Possible duplicates ({count})'**
  String adifDuplicateCount(int count);

  /// No description provided for @adifInvalidCount.
  ///
  /// In en, this message translates to:
  /// **'Invalid ({count})'**
  String adifInvalidCount(int count);

  /// No description provided for @adifRow.
  ///
  /// In en, this message translates to:
  /// **'Row {number} · {callsign}'**
  String adifRow(int number, String callsign);

  /// No description provided for @adifConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import {count}'**
  String adifConfirm(int count);

  /// No description provided for @adifImported.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Imported 1 contact into the local log.} other{Imported {count} contacts into the local log.}}'**
  String adifImported(int count);

  /// No description provided for @adifKeepSeparate.
  ///
  /// In en, this message translates to:
  /// **'Import as a separate contact'**
  String get adifKeepSeparate;

  /// No description provided for @adifExactMatch.
  ///
  /// In en, this message translates to:
  /// **'An identical contact already exists in the log or file. This row will be skipped.'**
  String get adifExactMatch;

  /// No description provided for @adifPossibleMatch.
  ///
  /// In en, this message translates to:
  /// **'The callsign, time and radio fields overlap. This row is skipped unless selected.'**
  String get adifPossibleMatch;

  /// No description provided for @adifIncoming.
  ///
  /// In en, this message translates to:
  /// **'From this file'**
  String get adifIncoming;

  /// No description provided for @adifExisting.
  ///
  /// In en, this message translates to:
  /// **'Existing local contact'**
  String get adifExisting;

  /// No description provided for @adifReady.
  ///
  /// In en, this message translates to:
  /// **'No matching contact found.'**
  String get adifReady;

  /// No description provided for @adifNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Missing sent or received RST. This contact will need review.'**
  String get adifNeedsReview;

  /// No description provided for @adifPreviewChanged.
  ///
  /// In en, this message translates to:
  /// **'The local log changed. Review this updated preview before importing.'**
  String get adifPreviewChanged;

  /// No description provided for @adifSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed. No contacts from this attempt were saved. Try again.'**
  String get adifSaveFailed;

  /// No description provided for @adifNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No contacts found. Choose an ADI file (.adi or .adif).'**
  String get adifNoRecords;

  /// No description provided for @adifInvalidEncoding.
  ///
  /// In en, this message translates to:
  /// **'The file is unreadable as UTF-8. Export an ADI file using UTF-8 and try again.'**
  String get adifInvalidEncoding;

  /// No description provided for @adifReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t preview the ADIF file. Check the file and try again.'**
  String get adifReadFailed;

  /// No description provided for @adifMalformedField.
  ///
  /// In en, this message translates to:
  /// **'A field tag or length is invalid.'**
  String get adifMalformedField;

  /// No description provided for @adifRepeatedField.
  ///
  /// In en, this message translates to:
  /// **'A field appears more than once.'**
  String get adifRepeatedField;

  /// No description provided for @adifMissingEndOfRecord.
  ///
  /// In en, this message translates to:
  /// **'The record is missing its <EOR> end tag.'**
  String get adifMissingEndOfRecord;

  /// No description provided for @adifInvalidCallsign.
  ///
  /// In en, this message translates to:
  /// **'CALL is missing or invalid.'**
  String get adifInvalidCallsign;

  /// No description provided for @adifInvalidDate.
  ///
  /// In en, this message translates to:
  /// **'QSO_DATE must be a valid UTC date in YYYYMMDD format.'**
  String get adifInvalidDate;

  /// No description provided for @adifInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'TIME_ON must be a valid UTC time in HHMM or HHMMSS format.'**
  String get adifInvalidTime;

  /// No description provided for @adifInvalidBand.
  ///
  /// In en, this message translates to:
  /// **'BAND has an invalid format.'**
  String get adifInvalidBand;

  /// No description provided for @adifInvalidFrequency.
  ///
  /// In en, this message translates to:
  /// **'FREQ must be a positive number in MHz.'**
  String get adifInvalidFrequency;

  /// No description provided for @adifBandFrequencyMismatch.
  ///
  /// In en, this message translates to:
  /// **'BAND and FREQ indicate different bands.'**
  String get adifBandFrequencyMismatch;

  /// No description provided for @adifMissingBandOrFrequency.
  ///
  /// In en, this message translates to:
  /// **'BAND and FREQ are both missing.'**
  String get adifMissingBandOrFrequency;

  /// No description provided for @adifInvalidMode.
  ///
  /// In en, this message translates to:
  /// **'MODE is missing or MODE/SUBMODE is invalid.'**
  String get adifInvalidMode;

  /// No description provided for @adifMinutePrecision.
  ///
  /// In en, this message translates to:
  /// **'{time} (minute precision)'**
  String adifMinutePrecision(String time);

  /// No description provided for @adifDetail.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String adifDetail(String label, String value);

  /// No description provided for @adifMyRig.
  ///
  /// In en, this message translates to:
  /// **'My rig'**
  String get adifMyRig;

  /// No description provided for @adifContactRig.
  ///
  /// In en, this message translates to:
  /// **'Other station\'s rig'**
  String get adifContactRig;

  /// No description provided for @callsignHistory.
  ///
  /// In en, this message translates to:
  /// **'Local callsign history'**
  String get callsignHistory;

  /// No description provided for @callsignHistoryDesc.
  ///
  /// In en, this message translates to:
  /// **'History comes from confirmed contacts on this device. The current contact stays in the review form.'**
  String get callsignHistoryDesc;

  /// No description provided for @callsignHistoryLast.
  ///
  /// In en, this message translates to:
  /// **'Last contact: {time}'**
  String callsignHistoryLast(String time);

  /// No description provided for @callsignHistoryBands.
  ///
  /// In en, this message translates to:
  /// **'Past bands: {bands}'**
  String callsignHistoryBands(String bands);

  /// No description provided for @callsignHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No past confirmed contacts for this callsign.'**
  String get callsignHistoryEmpty;

  /// No description provided for @callsignHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load local callsign history.'**
  String get callsignHistoryFailed;

  /// No description provided for @callsignReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review callsign evidence'**
  String get callsignReviewTitle;

  /// No description provided for @callsignReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Play the original excerpts, then pick a callsign or go back to edit it.'**
  String get callsignReviewHelp;

  /// No description provided for @callsignReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No excerpt identifies the other station in this contact. Check the transcript or edit the callsign yourself.'**
  String get callsignReviewEmpty;

  /// No description provided for @callsignReviewSplit.
  ///
  /// In en, this message translates to:
  /// **'The transcript indicates a change of station. Review the recording segments before picking a callsign.'**
  String get callsignReviewSplit;

  /// No description provided for @callsignReviewUntimed.
  ///
  /// In en, this message translates to:
  /// **'Current contact · Untimed excerpt'**
  String get callsignReviewUntimed;

  /// No description provided for @callsignReviewCurrent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Current contact · 1 excerpt} other{Current contact · {count} separate excerpts}}'**
  String callsignReviewCurrent(int count);

  /// No description provided for @callsignReviewLocalHistory.
  ///
  /// In en, this message translates to:
  /// **'Local confirmed history · Last contact {time}'**
  String callsignReviewLocalHistory(String time);

  /// No description provided for @callsignReviewUse.
  ///
  /// In en, this message translates to:
  /// **'Use {callsign} in draft'**
  String callsignReviewUse(String callsign);

  /// No description provided for @firstRunTitle.
  ///
  /// In en, this message translates to:
  /// **'Initial Setup'**
  String get firstRunTitle;

  /// No description provided for @firstRunSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure essential operating choices before logging.'**
  String get firstRunSubtitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @followSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get followSystem;

  /// No description provided for @followSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'Use the device language setting'**
  String get followSystemDesc;

  /// No description provided for @simplifiedChinese.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get simplifiedChinese;

  /// No description provided for @simplifiedChineseDesc.
  ///
  /// In en, this message translates to:
  /// **'Use the Simplified Chinese interface'**
  String get simplifiedChineseDesc;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @englishDesc.
  ///
  /// In en, this message translates to:
  /// **'Use the English interface'**
  String get englishDesc;

  /// No description provided for @transcriptionMode.
  ///
  /// In en, this message translates to:
  /// **'Transcription mode'**
  String get transcriptionMode;

  /// No description provided for @streamingMode.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription'**
  String get streamingMode;

  /// No description provided for @streamingModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Show text during the QSO with a model that supports real-time transcription.'**
  String get streamingModeDesc;

  /// No description provided for @afterQsoMode.
  ///
  /// In en, this message translates to:
  /// **'Transcribe after recording'**
  String get afterQsoMode;

  /// No description provided for @afterQsoModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Record first. After you stop, the app transcribes the audio and prepares a QSO draft.'**
  String get afterQsoModeDesc;

  /// No description provided for @failureHandling.
  ///
  /// In en, this message translates to:
  /// **'Failure handling'**
  String get failureHandling;

  /// No description provided for @showErrors.
  ///
  /// In en, this message translates to:
  /// **'Show errors immediately'**
  String get showErrors;

  /// No description provided for @showErrorsDesc.
  ///
  /// In en, this message translates to:
  /// **'Show an error if transcription or QSO structuring fails.'**
  String get showErrorsDesc;

  /// No description provided for @degradeSilently.
  ///
  /// In en, this message translates to:
  /// **'Keep partial transcript'**
  String get degradeSilently;

  /// No description provided for @degradeSilentlyDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep any text already transcribed and continue the QSO when possible.'**
  String get degradeSilentlyDesc;

  /// No description provided for @completeSetup.
  ///
  /// In en, this message translates to:
  /// **'Complete setup'**
  String get completeSetup;

  /// No description provided for @record.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get record;

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get import;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @settingsOverviewDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage station, AI model, and app preferences'**
  String get settingsOverviewDesc;

  /// No description provided for @startQso.
  ///
  /// In en, this message translates to:
  /// **'Start QSO'**
  String get startQso;

  /// No description provided for @endQso.
  ///
  /// In en, this message translates to:
  /// **'End QSO'**
  String get endQso;

  /// No description provided for @liveTranscript.
  ///
  /// In en, this message translates to:
  /// **'Live transcript'**
  String get liveTranscript;

  /// No description provided for @recordingPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Waiting for audio input…'**
  String get recordingPlaceholder;

  /// No description provided for @draftEntry.
  ///
  /// In en, this message translates to:
  /// **'Draft entry'**
  String get draftEntry;

  /// No description provided for @callsign.
  ///
  /// In en, this message translates to:
  /// **'Callsign'**
  String get callsign;

  /// No description provided for @stationCallsign.
  ///
  /// In en, this message translates to:
  /// **'My callsign'**
  String get stationCallsign;

  /// No description provided for @dateTime.
  ///
  /// In en, this message translates to:
  /// **'Date/time'**
  String get dateTime;

  /// No description provided for @band.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get band;

  /// No description provided for @frequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get frequency;

  /// No description provided for @mode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get mode;

  /// No description provided for @sentRst.
  ///
  /// In en, this message translates to:
  /// **'Sent RST'**
  String get sentRst;

  /// No description provided for @receivedRst.
  ///
  /// In en, this message translates to:
  /// **'Received RST'**
  String get receivedRst;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @qth.
  ///
  /// In en, this message translates to:
  /// **'QTH'**
  String get qth;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @rig.
  ///
  /// In en, this message translates to:
  /// **'Rig'**
  String get rig;

  /// No description provided for @antenna.
  ///
  /// In en, this message translates to:
  /// **'Antenna'**
  String get antenna;

  /// No description provided for @optionalFields.
  ///
  /// In en, this message translates to:
  /// **'Optional fields'**
  String get optionalFields;

  /// No description provided for @lowConfidence.
  ///
  /// In en, this message translates to:
  /// **'Low confidence'**
  String get lowConfidence;

  /// No description provided for @reviewRequired.
  ///
  /// In en, this message translates to:
  /// **'Review required'**
  String get reviewRequired;

  /// No description provided for @confirmFieldCorrect.
  ///
  /// In en, this message translates to:
  /// **'Confirm correct'**
  String get confirmFieldCorrect;

  /// No description provided for @sourceExcerpt.
  ///
  /// In en, this message translates to:
  /// **'Source excerpt'**
  String get sourceExcerpt;

  /// No description provided for @unreviewedFieldsRemain.
  ///
  /// In en, this message translates to:
  /// **'Unreviewed fields remain; this QSO cannot be saved as confirmed'**
  String get unreviewedFieldsRemain;

  /// No description provided for @currentStructuredDraft.
  ///
  /// In en, this message translates to:
  /// **'Current QSO draft'**
  String get currentStructuredDraft;

  /// No description provided for @structuringInProgress.
  ///
  /// In en, this message translates to:
  /// **'Updating QSO draft…'**
  String get structuringInProgress;

  /// No description provided for @editField.
  ///
  /// In en, this message translates to:
  /// **'Edit field'**
  String get editField;

  /// No description provided for @noSessionQsos.
  ///
  /// In en, this message translates to:
  /// **'No QSO has been saved in this session'**
  String get noSessionQsos;

  /// No description provided for @aiFilled.
  ///
  /// In en, this message translates to:
  /// **'AI filled'**
  String get aiFilled;

  /// No description provided for @userEdited.
  ///
  /// In en, this message translates to:
  /// **'User edited'**
  String get userEdited;

  /// No description provided for @saveQso.
  ///
  /// In en, this message translates to:
  /// **'Save QSO'**
  String get saveQso;

  /// No description provided for @reviewLater.
  ///
  /// In en, this message translates to:
  /// **'Review later'**
  String get reviewLater;

  /// No description provided for @reviewNow.
  ///
  /// In en, this message translates to:
  /// **'Review now'**
  String get reviewNow;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @recentSession.
  ///
  /// In en, this message translates to:
  /// **'Recent session'**
  String get recentSession;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @needsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get needsReview;

  /// No description provided for @confirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get confirmed;

  /// No description provided for @exported.
  ///
  /// In en, this message translates to:
  /// **'Exported'**
  String get exported;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @searchLogs.
  ///
  /// In en, this message translates to:
  /// **'Search callsign, grid, or notes'**
  String get searchLogs;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get dateRange;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMore;

  /// No description provided for @importAudio.
  ///
  /// In en, this message translates to:
  /// **'Import audio file'**
  String get importAudio;

  /// No description provided for @importAudioDesc.
  ///
  /// In en, this message translates to:
  /// **'Select WAV, M4A, or MP3 audio for recognition.'**
  String get importAudioDesc;

  /// No description provided for @importText.
  ///
  /// In en, this message translates to:
  /// **'Paste or import text'**
  String get importText;

  /// No description provided for @importTextDesc.
  ///
  /// In en, this message translates to:
  /// **'Paste raw transcript or notes to structure QSOs.'**
  String get importTextDesc;

  /// No description provided for @recentImports.
  ///
  /// In en, this message translates to:
  /// **'Recent imports'**
  String get recentImports;

  /// No description provided for @exportLogs.
  ///
  /// In en, this message translates to:
  /// **'Export logs'**
  String get exportLogs;

  /// No description provided for @exportDesc.
  ///
  /// In en, this message translates to:
  /// **'Generate ADIF, CSV, or raw transcript files.'**
  String get exportDesc;

  /// No description provided for @format.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get format;

  /// No description provided for @rawTranscript.
  ///
  /// In en, this message translates to:
  /// **'Raw transcript text'**
  String get rawTranscript;

  /// No description provided for @selectedForExport.
  ///
  /// In en, this message translates to:
  /// **'QSOs selected for export'**
  String get selectedForExport;

  /// No description provided for @exportToFile.
  ///
  /// In en, this message translates to:
  /// **'Export to file'**
  String get exportToFile;

  /// No description provided for @providerManagement.
  ///
  /// In en, this message translates to:
  /// **'Provider management'**
  String get providerManagement;

  /// No description provided for @providerManagementDesc.
  ///
  /// In en, this message translates to:
  /// **'API keys and endpoints'**
  String get providerManagementDesc;

  /// No description provided for @modelAssignment.
  ///
  /// In en, this message translates to:
  /// **'Model assignment'**
  String get modelAssignment;

  /// No description provided for @modelAssignmentDesc.
  ///
  /// In en, this message translates to:
  /// **'Assign models to workflow tasks'**
  String get modelAssignmentDesc;

  /// No description provided for @modelSettingsOverviewDesc.
  ///
  /// In en, this message translates to:
  /// **'Review workflow assignments, model capabilities, and providers'**
  String get modelSettingsOverviewDesc;

  /// No description provided for @workflowModels.
  ///
  /// In en, this message translates to:
  /// **'Workflow models'**
  String get workflowModels;

  /// No description provided for @configuredModels.
  ///
  /// In en, this message translates to:
  /// **'Configured models'**
  String get configuredModels;

  /// No description provided for @manageProviders.
  ///
  /// In en, this message translates to:
  /// **'Manage providers'**
  String get manageProviders;

  /// No description provided for @noModelAssigned.
  ///
  /// In en, this message translates to:
  /// **'Not assigned'**
  String get noModelAssigned;

  /// No description provided for @audioRetention.
  ///
  /// In en, this message translates to:
  /// **'Audio retention'**
  String get audioRetention;

  /// No description provided for @audioRetentionDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep audio by default'**
  String get audioRetentionDesc;

  /// No description provided for @localDataManagement.
  ///
  /// In en, this message translates to:
  /// **'Local data management'**
  String get localDataManagement;

  /// No description provided for @localDataManagementDesc.
  ///
  /// In en, this message translates to:
  /// **'Backups and cleanup'**
  String get localDataManagementDesc;

  /// No description provided for @transcriptionModel.
  ///
  /// In en, this message translates to:
  /// **'Transcription model'**
  String get transcriptionModel;

  /// No description provided for @structuringModel.
  ///
  /// In en, this message translates to:
  /// **'QSO structuring model'**
  String get structuringModel;

  /// No description provided for @speech.
  ///
  /// In en, this message translates to:
  /// **'Speech'**
  String get speech;

  /// No description provided for @streaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get streaming;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @structuring.
  ///
  /// In en, this message translates to:
  /// **'Structuring'**
  String get structuring;

  /// No description provided for @providerSetup.
  ///
  /// In en, this message translates to:
  /// **'Provider setup'**
  String get providerSetup;

  /// No description provided for @addProvider.
  ///
  /// In en, this message translates to:
  /// **'Add provider'**
  String get addProvider;

  /// No description provided for @editProvider.
  ///
  /// In en, this message translates to:
  /// **'Edit provider'**
  String get editProvider;

  /// No description provided for @providerType.
  ///
  /// In en, this message translates to:
  /// **'Provider type'**
  String get providerType;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @baseUrl.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get baseUrl;

  /// No description provided for @apiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKey;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @qsoReview.
  ///
  /// In en, this message translates to:
  /// **'QSO review'**
  String get qsoReview;

  /// No description provided for @audioLog.
  ///
  /// In en, this message translates to:
  /// **'Audio log'**
  String get audioLog;

  /// No description provided for @originalTranscript.
  ///
  /// In en, this message translates to:
  /// **'Raw transcript'**
  String get originalTranscript;

  /// No description provided for @confirmAndSave.
  ///
  /// In en, this message translates to:
  /// **'Confirm and save'**
  String get confirmAndSave;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @requiredFieldsMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing required fields: callsign, date/time, frequency or band, mode, sent RST, received RST'**
  String get requiredFieldsMissing;

  /// No description provided for @importJobCreated.
  ///
  /// In en, this message translates to:
  /// **'Import job created'**
  String get importJobCreated;

  /// No description provided for @noImportJobs.
  ///
  /// In en, this message translates to:
  /// **'No import jobs yet'**
  String get noImportJobs;

  /// No description provided for @importedText.
  ///
  /// In en, this message translates to:
  /// **'Imported text'**
  String get importedText;

  /// No description provided for @fromDate.
  ///
  /// In en, this message translates to:
  /// **'From date'**
  String get fromDate;

  /// No description provided for @toDate.
  ///
  /// In en, this message translates to:
  /// **'To date'**
  String get toDate;

  /// No description provided for @exportedTo.
  ///
  /// In en, this message translates to:
  /// **'Exported to'**
  String get exportedTo;

  /// No description provided for @keepAudio.
  ///
  /// In en, this message translates to:
  /// **'Keep original audio by default'**
  String get keepAudio;

  /// No description provided for @deleteAudioAfterRecognition.
  ///
  /// In en, this message translates to:
  /// **'Delete audio after recognition'**
  String get deleteAudioAfterRecognition;

  /// No description provided for @deleteAudioAfterConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete audio after log confirmation'**
  String get deleteAudioAfterConfirmation;

  /// No description provided for @saveProvider.
  ///
  /// In en, this message translates to:
  /// **'Save provider'**
  String get saveProvider;

  /// No description provided for @providerRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Provider type and display name are required'**
  String get providerRequiredFields;

  /// No description provided for @providerSaved.
  ///
  /// In en, this message translates to:
  /// **'Provider saved'**
  String get providerSaved;

  /// No description provided for @modelAssignmentRequired.
  ///
  /// In en, this message translates to:
  /// **'Select both transcription and structuring models'**
  String get modelAssignmentRequired;

  /// No description provided for @modelAssignmentSaved.
  ///
  /// In en, this message translates to:
  /// **'Model assignment saved'**
  String get modelAssignmentSaved;

  /// No description provided for @noCompatibleModels.
  ///
  /// In en, this message translates to:
  /// **'No models match the current capability requirements'**
  String get noCompatibleModels;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get processing;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @noStreamingTranscript.
  ///
  /// In en, this message translates to:
  /// **'Waiting for speech'**
  String get noStreamingTranscript;

  /// No description provided for @noAudioFile.
  ///
  /// In en, this message translates to:
  /// **'No audio file retained'**
  String get noAudioFile;

  /// No description provided for @originalAudioDeleted.
  ///
  /// In en, this message translates to:
  /// **'Original audio was deleted after recognition'**
  String get originalAudioDeleted;

  /// No description provided for @playAudio.
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get playAudio;

  /// No description provided for @stopAudio.
  ///
  /// In en, this message translates to:
  /// **'Stop playback'**
  String get stopAudio;

  /// No description provided for @audioPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Audio playback failed'**
  String get audioPlaybackFailed;

  /// No description provided for @reviewPlayOriginal.
  ///
  /// In en, this message translates to:
  /// **'Play original'**
  String get reviewPlayOriginal;

  /// No description provided for @reviewPlayReduced.
  ///
  /// In en, this message translates to:
  /// **'Play with noise reduction'**
  String get reviewPlayReduced;

  /// No description provided for @reviewStopOriginal.
  ///
  /// In en, this message translates to:
  /// **'Stop original'**
  String get reviewStopOriginal;

  /// No description provided for @reviewStopReduced.
  ///
  /// In en, this message translates to:
  /// **'Stop noise-reduced audio'**
  String get reviewStopReduced;

  /// No description provided for @reviewPreparingClip.
  ///
  /// In en, this message translates to:
  /// **'Preparing audio…'**
  String get reviewPreparingClip;

  /// No description provided for @otherStation.
  ///
  /// In en, this message translates to:
  /// **'Other station'**
  String get otherStation;

  /// No description provided for @myStation.
  ///
  /// In en, this message translates to:
  /// **'My station'**
  String get myStation;

  /// No description provided for @unknownStation.
  ///
  /// In en, this message translates to:
  /// **'Needs confirmation'**
  String get unknownStation;

  /// No description provided for @unrecognizedSpeech.
  ///
  /// In en, this message translates to:
  /// **'No transcript recognized'**
  String get unrecognizedSpeech;

  /// No description provided for @switchToMyStation.
  ///
  /// In en, this message translates to:
  /// **'Mark as my station'**
  String get switchToMyStation;

  /// No description provided for @switchToOtherStation.
  ///
  /// In en, this message translates to:
  /// **'Mark as other station'**
  String get switchToOtherStation;

  /// No description provided for @noRawTranscript.
  ///
  /// In en, this message translates to:
  /// **'No raw transcript retained'**
  String get noRawTranscript;

  /// No description provided for @addModel.
  ///
  /// In en, this message translates to:
  /// **'Add model'**
  String get addModel;

  /// No description provided for @modelName.
  ///
  /// In en, this message translates to:
  /// **'Model name'**
  String get modelName;

  /// No description provided for @modelRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Select a provider, enter a model name, and choose at least one capability'**
  String get modelRequiredFields;

  /// No description provided for @modelSaved.
  ///
  /// In en, this message translates to:
  /// **'Model saved'**
  String get modelSaved;

  /// No description provided for @streamingAdapterNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Real-time streaming adapter is not configured; finish the QSO and review manually'**
  String get streamingAdapterNotConfigured;

  /// No description provided for @streamingConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription could not connect. Recording did not start. Switch to transcription after recording and try again.'**
  String get streamingConnectionFailed;

  /// No description provided for @streamingConnectionClosed.
  ///
  /// In en, this message translates to:
  /// **'The real-time transcription connection closed; the local recording was kept.'**
  String get streamingConnectionClosed;

  /// No description provided for @noStreamingTranscriptProduced.
  ///
  /// In en, this message translates to:
  /// **'No live transcript was produced for this QSO; review audio or fill fields manually'**
  String get noStreamingTranscriptProduced;

  /// No description provided for @microphonePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission was not granted'**
  String get microphonePermissionDenied;

  /// No description provided for @noTranscriptionModelAssigned.
  ///
  /// In en, this message translates to:
  /// **'No transcription model is assigned'**
  String get noTranscriptionModelAssigned;

  /// No description provided for @assignedTranscriptionProviderMissing.
  ///
  /// In en, this message translates to:
  /// **'Assigned transcription provider was not found'**
  String get assignedTranscriptionProviderMissing;

  /// No description provided for @transcriptionModelWithoutSpeech.
  ///
  /// In en, this message translates to:
  /// **'Assigned transcription model does not support speech'**
  String get transcriptionModelWithoutSpeech;

  /// No description provided for @providerNotOpenAiCompatibleHttp.
  ///
  /// In en, this message translates to:
  /// **'This provider is not supported for OpenAI-compatible HTTP transcription in the first version'**
  String get providerNotOpenAiCompatibleHttp;

  /// No description provided for @audioFileMissing.
  ///
  /// In en, this message translates to:
  /// **'Audio file does not exist'**
  String get audioFileMissing;

  /// No description provided for @transcriptionRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Transcription request failed'**
  String get transcriptionRequestFailed;

  /// No description provided for @transcriptionResponseMissingText.
  ///
  /// In en, this message translates to:
  /// **'Transcription response did not include text'**
  String get transcriptionResponseMissingText;

  /// No description provided for @assignedStructuringProviderMissing.
  ///
  /// In en, this message translates to:
  /// **'Assigned structuring provider was not found'**
  String get assignedStructuringProviderMissing;

  /// No description provided for @structuringModelWithoutCapability.
  ///
  /// In en, this message translates to:
  /// **'Assigned structuring model does not support structuring'**
  String get structuringModelWithoutCapability;

  /// No description provided for @structuringRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Structuring request failed'**
  String get structuringRequestFailed;

  /// No description provided for @structuringResponseMissingJson.
  ///
  /// In en, this message translates to:
  /// **'Structuring response did not include valid JSON'**
  String get structuringResponseMissingJson;

  /// No description provided for @bandOrFrequencyRequired.
  ///
  /// In en, this message translates to:
  /// **'Fill either band or frequency'**
  String get bandOrFrequencyRequired;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @noLogs.
  ///
  /// In en, this message translates to:
  /// **'No QSO logs yet. Import audio or text to get started.'**
  String get noLogs;

  /// No description provided for @noLogsMatchFilters.
  ///
  /// In en, this message translates to:
  /// **'No logs match the current filters'**
  String get noLogsMatchFilters;

  /// No description provided for @audioImportManualReview.
  ///
  /// In en, this message translates to:
  /// **'Audio import was kept for manual review'**
  String get audioImportManualReview;

  /// No description provided for @exportHistory.
  ///
  /// In en, this message translates to:
  /// **'Export history'**
  String get exportHistory;

  /// No description provided for @noExportHistory.
  ///
  /// In en, this message translates to:
  /// **'No export history yet'**
  String get noExportHistory;

  /// No description provided for @qsoCountUnit.
  ///
  /// In en, this message translates to:
  /// **'QSOs'**
  String get qsoCountUnit;

  /// No description provided for @exportPath.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get exportPath;

  /// No description provided for @filterSummary.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filterSummary;

  /// No description provided for @reviewUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Save your edits before leaving?'**
  String get reviewUnsavedTitle;

  /// No description provided for @recordingOpenAppPermissions.
  ///
  /// In en, this message translates to:
  /// **'Open app permissions'**
  String get recordingOpenAppPermissions;

  /// No description provided for @cockpitCounterpartyPower.
  ///
  /// In en, this message translates to:
  /// **'TX power'**
  String get cockpitCounterpartyPower;

  /// No description provided for @reviewKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get reviewKeepEditing;

  /// No description provided for @reviewDiscardEdits.
  ///
  /// In en, this message translates to:
  /// **'Discard edits'**
  String get reviewDiscardEdits;

  /// No description provided for @reviewChooseDateTime.
  ///
  /// In en, this message translates to:
  /// **'Choose date and time'**
  String get reviewChooseDateTime;

  /// No description provided for @reviewFillField.
  ///
  /// In en, this message translates to:
  /// **'Enter a value to review this field'**
  String get reviewFillField;

  /// No description provided for @exportConfirmedPending.
  ///
  /// In en, this message translates to:
  /// **'Confirmed, awaiting export'**
  String get exportConfirmedPending;

  /// No description provided for @exportHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load export history.'**
  String get exportHistoryLoadFailed;

  /// No description provided for @exportWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the export. Try again.'**
  String get exportWriteFailed;

  /// No description provided for @exportFileNameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Earlier export'**
  String get exportFileNameUnavailable;

  /// No description provided for @exportOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Open exported file'**
  String get exportOpenFile;

  /// No description provided for @exportOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'The exported file could not be opened.'**
  String get exportOpenFailed;

  /// No description provided for @exportPreviewTruncated.
  ///
  /// In en, this message translates to:
  /// **'This preview shows the beginning of the file.'**
  String get exportPreviewTruncated;

  /// No description provided for @exportHistoryWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Saved {fileName}. The export history could not be updated.'**
  String exportHistoryWriteFailed(String fileName);

  /// No description provided for @exportBandFromFrequency.
  ///
  /// In en, this message translates to:
  /// **'Band derived from frequency'**
  String get exportBandFromFrequency;

  /// No description provided for @generatedLog.
  ///
  /// In en, this message translates to:
  /// **'Generated QSO'**
  String get generatedLog;

  /// No description provided for @errorDetail.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorDetail;

  /// No description provided for @audioSource.
  ///
  /// In en, this message translates to:
  /// **'Audio import'**
  String get audioSource;

  /// No description provided for @textSource.
  ///
  /// In en, this message translates to:
  /// **'Text import'**
  String get textSource;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @localDataOverview.
  ///
  /// In en, this message translates to:
  /// **'Local data overview'**
  String get localDataOverview;

  /// No description provided for @retainedAudioFiles.
  ///
  /// In en, this message translates to:
  /// **'Retained audio files'**
  String get retainedAudioFiles;

  /// No description provided for @rawTranscriptEntries.
  ///
  /// In en, this message translates to:
  /// **'Raw transcript entries'**
  String get rawTranscriptEntries;

  /// No description provided for @deleteAllRetainedAudio.
  ///
  /// In en, this message translates to:
  /// **'Delete retained audio'**
  String get deleteAllRetainedAudio;

  /// No description provided for @clearAllRawTranscripts.
  ///
  /// In en, this message translates to:
  /// **'Clear raw transcripts'**
  String get clearAllRawTranscripts;

  /// No description provided for @deleteAllRetainedAudioConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete app-retained audio files and clear their log references? Audio files outside app storage will not be removed.'**
  String get deleteAllRetainedAudioConfirm;

  /// No description provided for @clearAllRawTranscriptsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear raw transcript text from QSO logs and import records? Structured QSO fields will be kept.'**
  String get clearAllRawTranscriptsConfirm;

  /// No description provided for @localDataCleanupComplete.
  ///
  /// In en, this message translates to:
  /// **'Local data cleanup completed'**
  String get localDataCleanupComplete;

  /// No description provided for @deleteRetainedAudio.
  ///
  /// In en, this message translates to:
  /// **'Delete retained audio'**
  String get deleteRetainedAudio;

  /// No description provided for @deleteRawTranscript.
  ///
  /// In en, this message translates to:
  /// **'Delete raw transcript'**
  String get deleteRawTranscript;

  /// No description provided for @deleteRetainedAudioConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this app-retained audio file and clear the log reference? Audio files outside app storage will not be removed.'**
  String get deleteRetainedAudioConfirm;

  /// No description provided for @deleteRawTranscriptConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear this raw transcript text? Structured QSO fields will be kept.'**
  String get deleteRawTranscriptConfirm;

  /// No description provided for @noConfiguredProviders.
  ///
  /// In en, this message translates to:
  /// **'No providers have been added yet. Add a provider before assigning models.'**
  String get noConfiguredProviders;

  /// No description provided for @savedModels.
  ///
  /// In en, this message translates to:
  /// **'Saved models'**
  String get savedModels;

  /// No description provided for @apiKeySaved.
  ///
  /// In en, this message translates to:
  /// **'API key saved'**
  String get apiKeySaved;

  /// No description provided for @apiKeyNotSaved.
  ///
  /// In en, this message translates to:
  /// **'No API key saved'**
  String get apiKeyNotSaved;

  /// No description provided for @fetchModels.
  ///
  /// In en, this message translates to:
  /// **'Fetch models'**
  String get fetchModels;

  /// No description provided for @connectionTestSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Connection test succeeded'**
  String get connectionTestSucceeded;

  /// No description provided for @modelsFetched.
  ///
  /// In en, this message translates to:
  /// **'models fetched'**
  String get modelsFetched;

  /// No description provided for @noModelsSaved.
  ///
  /// In en, this message translates to:
  /// **'No saved models for the selected provider'**
  String get noModelsSaved;

  /// No description provided for @baseUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Base URL is required'**
  String get baseUrlRequired;

  /// No description provided for @modelListRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Model list request failed'**
  String get modelListRequestFailed;

  /// No description provided for @modelListEmpty.
  ///
  /// In en, this message translates to:
  /// **'Model list response was empty'**
  String get modelListEmpty;

  /// No description provided for @modelListAllCandidatesFailed.
  ///
  /// In en, this message translates to:
  /// **'All model list endpoints failed'**
  String get modelListAllCandidatesFailed;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @rawTranscriptDeleted.
  ///
  /// In en, this message translates to:
  /// **'Raw transcript cleared'**
  String get rawTranscriptDeleted;

  /// No description provided for @retainedAudioDeleted.
  ///
  /// In en, this message translates to:
  /// **'Audio deleted'**
  String get retainedAudioDeleted;

  /// No description provided for @contactInfo.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get contactInfo;

  /// No description provided for @operatorInfo.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operatorInfo;

  /// No description provided for @stationInfo.
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get stationInfo;

  /// No description provided for @notesSection.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesSection;

  /// No description provided for @suggestedBand.
  ///
  /// In en, this message translates to:
  /// **'Suggested band'**
  String get suggestedBand;

  /// No description provided for @invalidFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency must be between 0.1 and 30000 MHz'**
  String get invalidFrequency;

  /// No description provided for @providerTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a supported provider'**
  String get providerTypeHint;

  /// No description provided for @baseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Ends with /v1, e.g. https://api.openai.com/v1'**
  String get baseUrlHint;

  /// No description provided for @apiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste from the provider console. The API key is stored locally and sent directly to the selected third-party provider when making AI requests.'**
  String get apiKeyHint;

  /// No description provided for @displayNameHint.
  ///
  /// In en, this message translates to:
  /// **'Any label you recognize, e.g. My OpenAI'**
  String get displayNameHint;

  /// No description provided for @modelNameHint.
  ///
  /// In en, this message translates to:
  /// **'Model ID, e.g. gpt-4o-mini / whisper-1'**
  String get modelNameHint;

  /// No description provided for @providerTemplate.
  ///
  /// In en, this message translates to:
  /// **'Quick template'**
  String get providerTemplate;

  /// No description provided for @capabilityHint.
  ///
  /// In en, this message translates to:
  /// **'Pick what this model can do'**
  String get capabilityHint;

  /// No description provided for @softwareUpdate.
  ///
  /// In en, this message translates to:
  /// **'Software update'**
  String get softwareUpdate;

  /// No description provided for @softwareUpdateDesc.
  ///
  /// In en, this message translates to:
  /// **'Check the latest version and release notes'**
  String get softwareUpdateDesc;

  /// No description provided for @checkUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get checkUpdate;

  /// No description provided for @currentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current version'**
  String get currentVersion;

  /// No description provided for @latestVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest version'**
  String get latestVersion;

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version'**
  String get upToDate;

  /// No description provided for @newVersionAvailable.
  ///
  /// In en, this message translates to:
  /// **'A new version is available'**
  String get newVersionAvailable;

  /// No description provided for @updateNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get updateNotes;

  /// No description provided for @goToDownload.
  ///
  /// In en, this message translates to:
  /// **'GitHub download'**
  String get goToDownload;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Update check failed'**
  String get updateCheckFailed;

  /// No description provided for @noReleaseAvailable.
  ///
  /// In en, this message translates to:
  /// **'No release is available yet'**
  String get noReleaseAvailable;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @updatePreferences.
  ///
  /// In en, this message translates to:
  /// **'Update settings'**
  String get updatePreferences;

  /// No description provided for @checkUpdatesOnStartup.
  ///
  /// In en, this message translates to:
  /// **'Check for updates on startup'**
  String get checkUpdatesOnStartup;

  /// No description provided for @checkUpdatesOnStartupDesc.
  ///
  /// In en, this message translates to:
  /// **'Check GitHub Releases'**
  String get checkUpdatesOnStartupDesc;

  /// No description provided for @viewUpdate.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewUpdate;

  /// No description provided for @updatePackage.
  ///
  /// In en, this message translates to:
  /// **'Package'**
  String get updatePackage;

  /// No description provided for @updateAsset.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get updateAsset;

  /// No description provided for @updateSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get updateSize;

  /// No description provided for @updateDigest.
  ///
  /// In en, this message translates to:
  /// **'SHA-256'**
  String get updateDigest;

  /// No description provided for @downloadProgress.
  ///
  /// In en, this message translates to:
  /// **'Download progress'**
  String get downloadProgress;

  /// No description provided for @downloadAndOpenInstaller.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get downloadAndOpenInstaller;

  /// No description provided for @backgroundDownload.
  ///
  /// In en, this message translates to:
  /// **'Background download'**
  String get backgroundDownload;

  /// No description provided for @downloadThenOpenInstaller.
  ///
  /// In en, this message translates to:
  /// **'Install after download'**
  String get downloadThenOpenInstaller;

  /// No description provided for @backgroundDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading in background'**
  String get backgroundDownloading;

  /// No description provided for @updateDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Download complete'**
  String get updateDownloaded;

  /// No description provided for @openInstaller.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get openInstaller;

  /// No description provided for @updateNetworkFailed.
  ///
  /// In en, this message translates to:
  /// **'Network connection failed'**
  String get updateNetworkFailed;

  /// No description provided for @updateTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out'**
  String get updateTimeout;

  /// No description provided for @updateBadResponse.
  ///
  /// In en, this message translates to:
  /// **'Release metadata was not in the expected format'**
  String get updateBadResponse;

  /// No description provided for @updateFileSystemFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not write the package'**
  String get updateFileSystemFailed;

  /// No description provided for @updateChecksumMismatch.
  ///
  /// In en, this message translates to:
  /// **'Package checksum did not match'**
  String get updateChecksumMismatch;

  /// No description provided for @installPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Allow this app to install unknown apps'**
  String get installPermissionRequired;

  /// No description provided for @installerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No system installer is available'**
  String get installerUnavailable;

  /// No description provided for @invalidApkPath.
  ///
  /// In en, this message translates to:
  /// **'Package path is invalid'**
  String get invalidApkPath;

  /// No description provided for @providerWithoutAsr.
  ///
  /// In en, this message translates to:
  /// **'This provider does not support speech recognition'**
  String get providerWithoutAsr;

  /// No description provided for @connectionTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection test failed'**
  String get connectionTestFailed;

  /// No description provided for @yourCallsign.
  ///
  /// In en, this message translates to:
  /// **'Your callsign'**
  String get yourCallsign;

  /// No description provided for @yourCallsignHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your amateur radio callsign, e.g. BV2AAA'**
  String get yourCallsignHint;

  /// No description provided for @yourQth.
  ///
  /// In en, this message translates to:
  /// **'My QTH (station location)'**
  String get yourQth;

  /// No description provided for @yourQthHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Shanghai, or a grid locator like PM95'**
  String get yourQthHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @contestSetup.
  ///
  /// In en, this message translates to:
  /// **'Contest template'**
  String get contestSetup;

  /// No description provided for @contestStart.
  ///
  /// In en, this message translates to:
  /// **'Start contest session'**
  String get contestStart;

  /// No description provided for @contestClear.
  ///
  /// In en, this message translates to:
  /// **'Clear contest template'**
  String get contestClear;

  /// No description provided for @contestSingle.
  ///
  /// In en, this message translates to:
  /// **'Single operator · One station'**
  String get contestSingle;

  /// No description provided for @contestEdition.
  ///
  /// In en, this message translates to:
  /// **'Contest dates (UTC)'**
  String get contestEdition;

  /// No description provided for @contestProvisionalRules.
  ///
  /// In en, this message translates to:
  /// **'2027 dates are published. This template uses the 2026 rules. Check the 2027 rules before operating.'**
  String get contestProvisionalRules;

  /// No description provided for @contestOwnCall.
  ///
  /// In en, this message translates to:
  /// **'Callsign used on air'**
  String get contestOwnCall;

  /// No description provided for @contestCallIssue.
  ///
  /// In en, this message translates to:
  /// **'Enter the complete callsign used on air'**
  String get contestCallIssue;

  /// No description provided for @contestLocation.
  ///
  /// In en, this message translates to:
  /// **'Station location code'**
  String get contestLocation;

  /// No description provided for @contestLocationHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the official US or Canadian location code, or enter DX for other stations.'**
  String get contestLocationHelp;

  /// No description provided for @contestPower.
  ///
  /// In en, this message translates to:
  /// **'Power category'**
  String get contestPower;

  /// No description provided for @contestAssistance.
  ///
  /// In en, this message translates to:
  /// **'QSO alerting assistance'**
  String get contestAssistance;

  /// No description provided for @contestAssisted.
  ///
  /// In en, this message translates to:
  /// **'Assisted'**
  String get contestAssisted;

  /// No description provided for @contestUnassisted.
  ///
  /// In en, this message translates to:
  /// **'Unassisted'**
  String get contestUnassisted;

  /// No description provided for @contestCategoryBand.
  ///
  /// In en, this message translates to:
  /// **'Entry band category'**
  String get contestCategoryBand;

  /// No description provided for @contestSelectCategory.
  ///
  /// In en, this message translates to:
  /// **'Select the category you are operating in'**
  String get contestSelectCategory;

  /// No description provided for @contestExchange.
  ///
  /// In en, this message translates to:
  /// **'Contest exchange'**
  String get contestExchange;

  /// No description provided for @contestEditExchange.
  ///
  /// In en, this message translates to:
  /// **'Enter exchange'**
  String get contestEditExchange;

  /// No description provided for @contestSent.
  ///
  /// In en, this message translates to:
  /// **'Sent by this station'**
  String get contestSent;

  /// No description provided for @contestReceived.
  ///
  /// In en, this message translates to:
  /// **'Received by this station'**
  String get contestReceived;

  /// No description provided for @contestSentSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial sent'**
  String get contestSentSerial;

  /// No description provided for @contestReceivedSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial received'**
  String get contestReceivedSerial;

  /// No description provided for @contestSerialHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter a serial from 001 to 999999.'**
  String get contestSerialHelp;

  /// No description provided for @contestSuggestedSerial.
  ///
  /// In en, this message translates to:
  /// **'Saving reserves the serial. If you have sent it, save the record even if the exchange is incomplete.'**
  String get contestSuggestedSerial;

  /// No description provided for @contestSerialUsed.
  ///
  /// In en, this message translates to:
  /// **'Another contact in this session has already used that serial. Enter the number you actually sent.'**
  String get contestSerialUsed;

  /// No description provided for @contestSerialLimit.
  ///
  /// In en, this message translates to:
  /// **'The session has reached the Cabrillo serial limit.'**
  String get contestSerialLimit;

  /// No description provided for @contestSaveAndNext.
  ///
  /// In en, this message translates to:
  /// **'Save exchange and move to next'**
  String get contestSaveAndNext;

  /// No description provided for @contestPause.
  ///
  /// In en, this message translates to:
  /// **'Pause recording'**
  String get contestPause;

  /// No description provided for @contestDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard this unfinished log and its recording? Any allocated serial stays reserved. Keep completed contacts in the log.'**
  String get contestDiscardConfirm;

  /// No description provided for @contestDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Possible duplicate on this band in this session'**
  String get contestDuplicate;

  /// No description provided for @contestReview.
  ///
  /// In en, this message translates to:
  /// **'Review contest log'**
  String get contestReview;

  /// No description provided for @contestFixFields.
  ///
  /// In en, this message translates to:
  /// **'Check the required contest fields before confirming and exporting.'**
  String get contestFixFields;

  /// No description provided for @contestTimeIssue.
  ///
  /// In en, this message translates to:
  /// **'Date and time within the contest (UTC)'**
  String get contestTimeIssue;

  /// No description provided for @contestBandIssue.
  ///
  /// In en, this message translates to:
  /// **'WPX frequency and band'**
  String get contestBandIssue;

  /// No description provided for @contestModeIssue.
  ///
  /// In en, this message translates to:
  /// **'SSB mode (SSB, LSB or USB)'**
  String get contestModeIssue;

  /// No description provided for @contestReviewRule.
  ///
  /// In en, this message translates to:
  /// **'Review what you logged during the contest. WPX rules prohibit correcting callsigns or exchanges after the contest using recordings, databases or other QSO confirmations.'**
  String get contestReviewRule;

  /// No description provided for @contestPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview Cabrillo'**
  String get contestPreview;

  /// No description provided for @contestSaveLocal.
  ///
  /// In en, this message translates to:
  /// **'Save Cabrillo locally'**
  String get contestSaveLocal;

  /// No description provided for @contestSaved.
  ///
  /// In en, this message translates to:
  /// **'Cabrillo saved.'**
  String get contestSaved;

  /// No description provided for @sortDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get sortDate;

  /// No description provided for @sortNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewestFirst;

  /// No description provided for @sortOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sortOldestFirst;

  /// No description provided for @filterDimensionStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get filterDimensionStatus;

  /// No description provided for @filterDimensionBand.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get filterDimensionBand;

  /// No description provided for @filterDimensionMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get filterDimensionMode;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @transcriptionModelAfter.
  ///
  /// In en, this message translates to:
  /// **'Model for transcription after recording'**
  String get transcriptionModelAfter;

  /// No description provided for @transcriptionModelStreaming.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription model'**
  String get transcriptionModelStreaming;

  /// No description provided for @tokenUsage.
  ///
  /// In en, this message translates to:
  /// **'Cloud usage'**
  String get tokenUsage;

  /// No description provided for @tokenUsageDesc.
  ///
  /// In en, this message translates to:
  /// **'Provider estimates, budget reminders and recording backfill'**
  String get tokenUsageDesc;

  /// No description provided for @totalTokens.
  ///
  /// In en, this message translates to:
  /// **'Total tokens'**
  String get totalTokens;

  /// No description provided for @requestCount.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get requestCount;

  /// No description provided for @promptTokens.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get promptTokens;

  /// No description provided for @completionTokens.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get completionTokens;

  /// No description provided for @clearRecords.
  ///
  /// In en, this message translates to:
  /// **'Clear records'**
  String get clearRecords;

  /// No description provided for @noTokenRecords.
  ///
  /// In en, this message translates to:
  /// **'No usage records yet'**
  String get noTokenRecords;

  /// No description provided for @clearRecordsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all local cloud usage records? Budget progress will use future records only.'**
  String get clearRecordsConfirm;

  /// No description provided for @taskTranscription.
  ///
  /// In en, this message translates to:
  /// **'Transcribe after recording'**
  String get taskTranscription;

  /// No description provided for @taskStructuring.
  ///
  /// In en, this message translates to:
  /// **'QSO structuring'**
  String get taskStructuring;

  /// No description provided for @taskStreaming.
  ///
  /// In en, this message translates to:
  /// **'Real-time'**
  String get taskStreaming;

  /// No description provided for @usageUnknown.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get usageUnknown;

  /// No description provided for @failedReason.
  ///
  /// In en, this message translates to:
  /// **'Failure reason'**
  String get failedReason;

  /// No description provided for @retrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying…'**
  String get retrying;

  /// No description provided for @statusDraft2.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft2;

  /// No description provided for @statusNeedsReview2.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get statusNeedsReview2;

  /// No description provided for @statusConfirmed2.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusConfirmed2;

  /// No description provided for @importedAsDraft.
  ///
  /// In en, this message translates to:
  /// **'Imported as draft'**
  String get importedAsDraft;

  /// No description provided for @callsignSetup.
  ///
  /// In en, this message translates to:
  /// **'Callsign setup'**
  String get callsignSetup;

  /// No description provided for @callsignSetupDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your callsign for quick QSO logging'**
  String get callsignSetupDesc;

  /// No description provided for @stationEquipment.
  ///
  /// In en, this message translates to:
  /// **'Station equipment'**
  String get stationEquipment;

  /// No description provided for @stationEquipmentDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage rigs, antennas, and power settings'**
  String get stationEquipmentDesc;

  /// No description provided for @equipmentName.
  ///
  /// In en, this message translates to:
  /// **'Equipment name'**
  String get equipmentName;

  /// No description provided for @equipmentNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. IC-7300, FT-991A'**
  String get equipmentNameHint;

  /// No description provided for @antennaName.
  ///
  /// In en, this message translates to:
  /// **'Antenna'**
  String get antennaName;

  /// No description provided for @antennaNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. DP-80, Hexbeam'**
  String get antennaNameHint;

  /// No description provided for @powerOptions.
  ///
  /// In en, this message translates to:
  /// **'Power options'**
  String get powerOptions;

  /// No description provided for @powerOptionWatts.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get powerOptionWatts;

  /// No description provided for @addPowerOption.
  ///
  /// In en, this message translates to:
  /// **'Add power'**
  String get addPowerOption;

  /// No description provided for @editPowerOption.
  ///
  /// In en, this message translates to:
  /// **'Edit power'**
  String get editPowerOption;

  /// No description provided for @savePowerOption.
  ///
  /// In en, this message translates to:
  /// **'Apply edit'**
  String get savePowerOption;

  /// No description provided for @cancelPowerEdit.
  ///
  /// In en, this message translates to:
  /// **'Cancel edit'**
  String get cancelPowerEdit;

  /// No description provided for @powerOptionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a power greater than 0, such as 0.5.'**
  String get powerOptionInvalid;

  /// No description provided for @powerOptionDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This power is already listed.'**
  String get powerOptionDuplicate;

  /// No description provided for @editPowerOptionValue.
  ///
  /// In en, this message translates to:
  /// **'Edit power {value}'**
  String editPowerOptionValue(String value);

  /// No description provided for @deletePowerOptionValue.
  ///
  /// In en, this message translates to:
  /// **'Remove power {value}'**
  String deletePowerOptionValue(String value);

  /// No description provided for @editEquipment.
  ///
  /// In en, this message translates to:
  /// **'Edit equipment'**
  String get editEquipment;

  /// No description provided for @equipmentNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an equipment name.'**
  String get equipmentNameRequired;

  /// No description provided for @equipmentNameDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This equipment name is already used.'**
  String get equipmentNameDuplicate;

  /// No description provided for @equipmentSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save equipment. Try again.'**
  String get equipmentSaveFailed;

  /// No description provided for @addEquipment.
  ///
  /// In en, this message translates to:
  /// **'Add equipment'**
  String get addEquipment;

  /// No description provided for @noEquipmentSaved.
  ///
  /// In en, this message translates to:
  /// **'No equipment configured yet'**
  String get noEquipmentSaved;

  /// No description provided for @equipmentSaved.
  ///
  /// In en, this message translates to:
  /// **'Equipment saved'**
  String get equipmentSaved;

  /// No description provided for @power.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get power;

  /// No description provided for @selectEquipment.
  ///
  /// In en, this message translates to:
  /// **'Select equipment'**
  String get selectEquipment;

  /// No description provided for @rawText.
  ///
  /// In en, this message translates to:
  /// **'Raw text'**
  String get rawText;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutDesc.
  ///
  /// In en, this message translates to:
  /// **'App info, privacy policy, and credits'**
  String get aboutDesc;

  /// No description provided for @authorCallsign.
  ///
  /// In en, this message translates to:
  /// **'Author callsign'**
  String get authorCallsign;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'Local QSO logging tool.'**
  String get appDescription;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @openSourceCredits.
  ///
  /// In en, this message translates to:
  /// **'Open Source Credits'**
  String get openSourceCredits;

  /// No description provided for @relatedLinks.
  ///
  /// In en, this message translates to:
  /// **'Related Links'**
  String get relatedLinks;

  /// No description provided for @contestMode.
  ///
  /// In en, this message translates to:
  /// **'Contest'**
  String get contestMode;

  /// No description provided for @contestModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Fast QSO entry for contest operation'**
  String get contestModeDesc;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @noMoreData.
  ///
  /// In en, this message translates to:
  /// **'No more data'**
  String get noMoreData;

  /// No description provided for @pullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get pullToRefresh;

  /// No description provided for @recording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recording;

  /// No description provided for @afterTranscribe.
  ///
  /// In en, this message translates to:
  /// **'After recording'**
  String get afterTranscribe;

  /// No description provided for @realtimeTranscribe.
  ///
  /// In en, this message translates to:
  /// **'Real-time'**
  String get realtimeTranscribe;

  /// No description provided for @stationSettings.
  ///
  /// In en, this message translates to:
  /// **'Station settings'**
  String get stationSettings;

  /// No description provided for @stationSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Callsign, rig, antenna and power'**
  String get stationSettingsDesc;

  /// No description provided for @aiModels.
  ///
  /// In en, this message translates to:
  /// **'AI models'**
  String get aiModels;

  /// No description provided for @transcriptionAndStructuring.
  ///
  /// In en, this message translates to:
  /// **'Transcription and structuring'**
  String get transcriptionAndStructuring;

  /// No description provided for @aiModelsDesc.
  ///
  /// In en, this message translates to:
  /// **'Provider and model configuration'**
  String get aiModelsDesc;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettings;

  /// No description provided for @appSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Language, audio, and update preferences'**
  String get appSettingsDesc;

  /// No description provided for @aiProcess.
  ///
  /// In en, this message translates to:
  /// **'AI Process'**
  String get aiProcess;

  /// No description provided for @discardAndRestart.
  ///
  /// In en, this message translates to:
  /// **'Discard & restart'**
  String get discardAndRestart;

  /// No description provided for @afterQsoRecorderHint.
  ///
  /// In en, this message translates to:
  /// **'When you stop recording, the app transcribes the audio and prepares a QSO draft.'**
  String get afterQsoRecorderHint;

  /// No description provided for @streamingStoppedHint.
  ///
  /// In en, this message translates to:
  /// **'Recording stopped'**
  String get streamingStoppedHint;

  /// No description provided for @aboutAppVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutAppVersion(Object version);

  /// No description provided for @privacyPolicyBody.
  ///
  /// In en, this message translates to:
  /// **'QSO logs, audio, transcripts, and settings are stored locally by default. When you use AI or logbook features, the data required for the request and the relevant API key are sent directly to the third-party service you selected; the app does not proxy this content through its own servers.'**
  String get privacyPolicyBody;

  /// No description provided for @openSourceCreditsBody.
  ///
  /// In en, this message translates to:
  /// **'Built with Flutter, Riverpod, sqflite, record, file_picker, and many other open-source packages. See pubspec.yaml for the full dependency list.'**
  String get openSourceCreditsBody;

  /// No description provided for @relatedLinksBody.
  ///
  /// In en, this message translates to:
  /// **'Project homepage, issue tracker, and release downloads are hosted on GitHub. Visit the Software Update screen to check for the latest release.'**
  String get relatedLinksBody;

  /// No description provided for @githubLink.
  ///
  /// In en, this message translates to:
  /// **'GitHub Repository'**
  String get githubLink;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @logbookUploads.
  ///
  /// In en, this message translates to:
  /// **'Logbook uploads'**
  String get logbookUploads;

  /// No description provided for @logbookUploadsDesc.
  ///
  /// In en, this message translates to:
  /// **'QRZ and LoTW upload settings'**
  String get logbookUploadsDesc;

  /// No description provided for @logbookSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Logbook settings saved'**
  String get logbookSettingsSaved;

  /// No description provided for @qrzApiKey.
  ///
  /// In en, this message translates to:
  /// **'QRZ API key'**
  String get qrzApiKey;

  /// No description provided for @qrzApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Required for QRZ Logbook API uploads. Stored locally.'**
  String get qrzApiKeyHint;

  /// No description provided for @lotwTqslRequired.
  ///
  /// In en, this message translates to:
  /// **'LoTW uploads are not supported in this version. TQSL signing must be implemented before the app can send signed files.'**
  String get lotwTqslRequired;

  /// No description provided for @confirmBeforeUpload.
  ///
  /// In en, this message translates to:
  /// **'Confirm and save this QSO before uploading'**
  String get confirmBeforeUpload;

  /// No description provided for @upload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get upload;

  /// No description provided for @notUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded'**
  String get notUploaded;

  /// No description provided for @uploadSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get uploadSucceeded;

  /// No description provided for @logbookUploadStale.
  ///
  /// In en, this message translates to:
  /// **'Local QSO changed; QRZ still has the previous version'**
  String get logbookUploadStale;

  /// No description provided for @qrzUploadPendingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Upload result unknown. Check the entry on QRZ.'**
  String get qrzUploadPendingUnknown;

  /// No description provided for @qrzBatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload to QRZ'**
  String get qrzBatchTitle;

  /// No description provided for @qrzBatchSelect.
  ///
  /// In en, this message translates to:
  /// **'Select logs'**
  String get qrzBatchSelect;

  /// No description provided for @qrzBatchSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String qrzBatchSelected(int count);

  /// No description provided for @qrzBatchSelectEligible.
  ///
  /// In en, this message translates to:
  /// **'Select all eligible logs'**
  String get qrzBatchSelectEligible;

  /// No description provided for @qrzBatchNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No logs are available in this selection.'**
  String get qrzBatchNoRecords;

  /// No description provided for @qrzBatchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Upload unavailable'**
  String get qrzBatchUnavailable;

  /// No description provided for @qrzBatchPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview upload'**
  String get qrzBatchPreview;

  /// No description provided for @qrzBatchConsent.
  ///
  /// In en, this message translates to:
  /// **'Send {count} selected logs to the configured QRZ logbook. Expand any log to review the exact ADIF data that will be sent.'**
  String qrzBatchConsent(int count);

  /// No description provided for @qrzBatchViewAdif.
  ///
  /// In en, this message translates to:
  /// **'View ADIF data'**
  String get qrzBatchViewAdif;

  /// No description provided for @qrzBatchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm and upload'**
  String get qrzBatchConfirm;

  /// No description provided for @qrzBatchResults.
  ///
  /// In en, this message translates to:
  /// **'Upload results'**
  String get qrzBatchResults;

  /// No description provided for @qrzBatchProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} processed'**
  String qrzBatchProgress(int done, int total);

  /// No description provided for @qrzBatchRetry.
  ///
  /// In en, this message translates to:
  /// **'Preview failed logs for retry'**
  String get qrzBatchRetry;

  /// No description provided for @qrzBatchStop.
  ///
  /// In en, this message translates to:
  /// **'Stop after current log'**
  String get qrzBatchStop;

  /// No description provided for @qrzBatchStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping after current log…'**
  String get qrzBatchStopping;

  /// No description provided for @qrzBatchSelectMore.
  ///
  /// In en, this message translates to:
  /// **'Select logs again'**
  String get qrzBatchSelectMore;

  /// No description provided for @qrzBatchQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting to send'**
  String get qrzBatchQueued;

  /// No description provided for @qrzBatchSending.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get qrzBatchSending;

  /// No description provided for @qrzBatchNotSent.
  ///
  /// In en, this message translates to:
  /// **'Stopped before sending'**
  String get qrzBatchNotSent;

  /// No description provided for @qrzBatchLocalError.
  ///
  /// In en, this message translates to:
  /// **'Could not start the upload locally. Reopen the selection to check its status.'**
  String get qrzBatchLocalError;

  /// No description provided for @qrzBatchFailed.
  ///
  /// In en, this message translates to:
  /// **'QRZ rejected the upload. You can retry.'**
  String get qrzBatchFailed;

  /// No description provided for @qrzBatchReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to upload'**
  String get qrzBatchReady;

  /// No description provided for @qrzBatchFmo.
  ///
  /// In en, this message translates to:
  /// **'FMO logs cannot be uploaded to QRZ.'**
  String get qrzBatchFmo;

  /// No description provided for @qrzBatchUnknown.
  ///
  /// In en, this message translates to:
  /// **'Upload result unknown'**
  String get qrzBatchUnknown;

  /// No description provided for @qrzBatchChanged.
  ///
  /// In en, this message translates to:
  /// **'The log or its upload status changed. Select it again to review the current data.'**
  String get qrzBatchChanged;

  /// No description provided for @qrzBatchRemoved.
  ///
  /// In en, this message translates to:
  /// **'The log has been removed.'**
  String get qrzBatchRemoved;

  /// No description provided for @qrzBatchLastAttempt.
  ///
  /// In en, this message translates to:
  /// **'Last attempt · {time}'**
  String qrzBatchLastAttempt(String time);

  /// No description provided for @qrzBatchLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync · {time}'**
  String qrzBatchLastSync(String time);

  /// No description provided for @qrzBatchSaveEdits.
  ///
  /// In en, this message translates to:
  /// **'Save and confirm the edits before uploading.'**
  String get qrzBatchSaveEdits;

  /// No description provided for @qrzBatchKeyMissing.
  ///
  /// In en, this message translates to:
  /// **'Add a QRZ API key under Logbook uploads in Settings, then reopen this preview.'**
  String get qrzBatchKeyMissing;

  /// No description provided for @qrzBatchLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load the QRZ upload data.'**
  String get qrzBatchLoadError;

  /// No description provided for @qrzUploadSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded to QRZ'**
  String get qrzUploadSucceeded;

  /// No description provided for @qrzUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'QRZ upload failed'**
  String get qrzUploadFailed;

  /// No description provided for @qrzUploadRejected.
  ///
  /// In en, this message translates to:
  /// **'QRZ rejected the QSO'**
  String get qrzUploadRejected;

  /// No description provided for @qrzApiKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'QRZ API key is required'**
  String get qrzApiKeyRequired;

  /// No description provided for @audioFormatWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio format warning'**
  String get audioFormatWarningTitle;

  /// No description provided for @audioFormatWarningBody.
  ///
  /// In en, this message translates to:
  /// **'The current ASR model ({provider}) may not support .{format} format. Supported: {supported}. Continue anyway?'**
  String audioFormatWarningBody(
    String provider,
    String format,
    String supported,
  );

  /// No description provided for @fmoRelay.
  ///
  /// In en, this message translates to:
  /// **'FMO relay'**
  String get fmoRelay;

  /// No description provided for @startRecording.
  ///
  /// In en, this message translates to:
  /// **'Start recording'**
  String get startRecording;

  /// No description provided for @endRecording.
  ///
  /// In en, this message translates to:
  /// **'End recording'**
  String get endRecording;

  /// No description provided for @waitingToRecord.
  ///
  /// In en, this message translates to:
  /// **'Waiting to record'**
  String get waitingToRecord;

  /// No description provided for @startingRecording.
  ///
  /// In en, this message translates to:
  /// **'Starting recording…'**
  String get startingRecording;

  /// No description provided for @recordingRecognition.
  ///
  /// In en, this message translates to:
  /// **'Recording ended. Processing…'**
  String get recordingRecognition;

  /// No description provided for @fmoOptionalFields.
  ///
  /// In en, this message translates to:
  /// **'Frequency, band, mode and RST are optional for FMO records.'**
  String get fmoOptionalFields;

  /// No description provided for @fmoAdifExcluded.
  ///
  /// In en, this message translates to:
  /// **'FMO records are available as CSV or transcript text.'**
  String get fmoAdifExcluded;

  /// No description provided for @fmoRadioFields.
  ///
  /// In en, this message translates to:
  /// **'Optional radio fields'**
  String get fmoRadioFields;

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @keepPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Keep pending review'**
  String get keepPendingReview;

  /// No description provided for @saveFailedQso.
  ///
  /// In en, this message translates to:
  /// **'Save failed record'**
  String get saveFailedQso;

  /// No description provided for @savingQso.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get savingQso;

  /// No description provided for @qsoConfirmRequirements.
  ///
  /// In en, this message translates to:
  /// **'Complete the required fields and review the highlighted values to confirm.'**
  String get qsoConfirmRequirements;

  /// No description provided for @qsoSavedAs.
  ///
  /// In en, this message translates to:
  /// **'Saved as {status}'**
  String qsoSavedAs(String status);

  /// No description provided for @qsoSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this QSO. Try saving again.'**
  String get qsoSaveFailed;

  /// No description provided for @importDraftPrepared.
  ///
  /// In en, this message translates to:
  /// **'Draft ready for review. Save it to add it to Logs.'**
  String get importDraftPrepared;

  /// No description provided for @importCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. No QSO was saved.'**
  String get importCancelled;

  /// No description provided for @importSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to Logs'**
  String get importSaved;

  /// No description provided for @importNotSaved.
  ///
  /// In en, this message translates to:
  /// **'No QSO was saved'**
  String get importNotSaved;

  /// No description provided for @importHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Processing failed. No QSO was saved.'**
  String get importHistoryFailed;

  /// No description provided for @importManualReview.
  ///
  /// In en, this message translates to:
  /// **'Automatic processing failed. You can enter or correct the fields manually.'**
  String get importManualReview;

  /// No description provided for @importPreparationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the import. Try importing again.'**
  String get importPreparationFailed;

  /// No description provided for @importHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load import history.'**
  String get importHistoryLoadFailed;

  /// No description provided for @clearLogSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearLogSearch;

  /// No description provided for @removeLogFilter.
  ///
  /// In en, this message translates to:
  /// **'Remove filter: {filter}'**
  String removeLogFilter(String filter);

  /// No description provided for @logCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 QSO} other{{count} QSOs}}'**
  String logCount(int count);

  /// No description provided for @reviewSourceExcerpt.
  ///
  /// In en, this message translates to:
  /// **'Source excerpt: {excerpt}'**
  String reviewSourceExcerpt(String excerpt);

  /// No description provided for @logLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load QSO logs.'**
  String get logLoadFailed;

  /// No description provided for @manualQso.
  ///
  /// In en, this message translates to:
  /// **'Enter QSO manually'**
  String get manualQso;

  /// No description provided for @manualRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Fill the required fields to confirm, or save for later.'**
  String get manualRequiredFields;

  /// No description provided for @skipSetup.
  ///
  /// In en, this message translates to:
  /// **'Skip setup'**
  String get skipSetup;

  /// No description provided for @invalidManualCallsign.
  ///
  /// In en, this message translates to:
  /// **'Use letters and digits, with / for portable callsigns.'**
  String get invalidManualCallsign;

  /// No description provided for @recordLocally.
  ///
  /// In en, this message translates to:
  /// **'Record locally'**
  String get recordLocally;

  /// No description provided for @recordLocallyDetail.
  ///
  /// In en, this message translates to:
  /// **'Save audio for review or transcription later.'**
  String get recordLocallyDetail;

  /// No description provided for @recordingLocalFallback.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription is unavailable. Recording will stay on this device.'**
  String get recordingLocalFallback;

  /// No description provided for @recordingStorageError.
  ///
  /// In en, this message translates to:
  /// **'Could not finish saving the recording. Reopen the app to check for recoverable audio.'**
  String get recordingStorageError;

  /// No description provided for @recordingNotificationHidden.
  ///
  /// In en, this message translates to:
  /// **'Recording notifications are off. Return to this screen to stop and save.'**
  String get recordingNotificationHidden;

  /// No description provided for @recordingStartVisible.
  ///
  /// In en, this message translates to:
  /// **'Return to the app and start the recording again.'**
  String get recordingStartVisible;

  /// No description provided for @recordingServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android could not keep this recording active. Start again from the recording screen.'**
  String get recordingServiceUnavailable;

  /// No description provided for @recordingInputUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The audio source stopped. Check the recording for any saved audio.'**
  String get recordingInputUnavailable;

  /// No description provided for @recordingMicrophoneSilenced.
  ///
  /// In en, this message translates to:
  /// **'Android muted the microphone. Check microphone access before recording again.'**
  String get recordingMicrophoneSilenced;

  /// No description provided for @recordingRadioInterrupted.
  ///
  /// In en, this message translates to:
  /// **'The radio audio connection was lost. Reconnect the radio or explicitly choose the phone microphone.'**
  String get recordingRadioInterrupted;

  /// No description provided for @satelliteManualRadio.
  ///
  /// In en, this message translates to:
  /// **'Satellite frequencies are entered manually. The radio reading shows the current receive frequency.'**
  String get satelliteManualRadio;

  /// No description provided for @interruptedRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording was interrupted. You can play or process the audio that survived.'**
  String get interruptedRecording;

  /// No description provided for @interruptedNoAudio.
  ///
  /// In en, this message translates to:
  /// **'Recording was interrupted and no playable audio was found. You can enter the contact details here.'**
  String get interruptedNoAudio;

  /// No description provided for @interruptedRecordingShort.
  ///
  /// In en, this message translates to:
  /// **'Interrupted recording'**
  String get interruptedRecordingShort;

  /// No description provided for @discardInterruptedRecording.
  ///
  /// In en, this message translates to:
  /// **'Discard interrupted recording'**
  String get discardInterruptedRecording;

  /// No description provided for @discardInterruptedRecordingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this recording, its transcript and its unconfirmed QSO draft?'**
  String get discardInterruptedRecordingConfirm;

  /// No description provided for @discardInterruptedRecordingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not discard this recording. Reopen it and try again.'**
  String get discardInterruptedRecordingFailed;

  /// No description provided for @recordingsRecovered.
  ///
  /// In en, this message translates to:
  /// **'Interrupted recordings are available in Logs for review.'**
  String get recordingsRecovered;

  /// No description provided for @recordingPending.
  ///
  /// In en, this message translates to:
  /// **'Recording saved locally. Review it or send it to your configured AI service for processing.'**
  String get recordingPending;

  /// No description provided for @recordingPendingShort.
  ///
  /// In en, this message translates to:
  /// **'Audio pending'**
  String get recordingPendingShort;

  /// No description provided for @recordingProcessingFailed.
  ///
  /// In en, this message translates to:
  /// **'Processing could not finish. Check your network and AI settings, then try again.'**
  String get recordingProcessingFailed;

  /// No description provided for @recordingProcessingFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Processing failed'**
  String get recordingProcessingFailedShort;

  /// No description provided for @processRecording.
  ///
  /// In en, this message translates to:
  /// **'Process recording'**
  String get processRecording;

  /// No description provided for @processRecordingConsent.
  ///
  /// In en, this message translates to:
  /// **'The configured AI services may receive audio, transcript text, and station details. Your current audio retention setting applies.'**
  String get processRecordingConsent;

  /// No description provided for @saveBeforeProcessing.
  ///
  /// In en, this message translates to:
  /// **'Save your edits and reopen this log to process its recording.'**
  String get saveBeforeProcessing;

  /// No description provided for @localBackup.
  ///
  /// In en, this message translates to:
  /// **'Local backup and restore'**
  String get localBackup;

  /// No description provided for @localBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Copy logs, transcripts, retained audio, and preferences'**
  String get localBackupSubtitle;

  /// No description provided for @backupScope.
  ///
  /// In en, this message translates to:
  /// **'A backup includes logs and drafts, transcripts, QRZ upload status, import history, retained audio, and station and app preferences. The limit is 1 GB per file.'**
  String get backupScope;

  /// No description provided for @backupPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The backup is unencrypted and may contain recordings and personal information. Store it somewhere private. API keys, provider connections, and model configuration are excluded.'**
  String get backupPrivacy;

  /// No description provided for @backupPreview.
  ///
  /// In en, this message translates to:
  /// **'Backup preview'**
  String get backupPreview;

  /// No description provided for @backupContents.
  ///
  /// In en, this message translates to:
  /// **'Logs and drafts: {logs} · Transcript segments: {segments} · Audio files: {audio}'**
  String backupContents(int logs, int segments, int audio);

  /// No description provided for @backupDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Existing records are kept. {count} log IDs from this backup already exist.'**
  String backupDuplicates(int count);

  /// No description provided for @backupMissingAudio.
  ///
  /// In en, this message translates to:
  /// **'{count} audio references were unavailable when this backup was made.'**
  String backupMissingAudio(int count);

  /// No description provided for @backupRestoreSettings.
  ///
  /// In en, this message translates to:
  /// **'Fill in default preferences'**
  String get backupRestoreSettings;

  /// No description provided for @backupRestoreSettingsDetail.
  ///
  /// In en, this message translates to:
  /// **'Use backed-up preferences where this app still has default values.'**
  String get backupRestoreSettingsDetail;

  /// No description provided for @backupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get backupCreate;

  /// No description provided for @backupChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose backup file'**
  String get backupChoose;

  /// No description provided for @backupConfirmRestore.
  ///
  /// In en, this message translates to:
  /// **'Confirm restore'**
  String get backupConfirmRestore;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved.'**
  String get backupSaved;

  /// No description provided for @backupWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the backup. Check storage space and try again.'**
  String get backupWriteFailed;

  /// No description provided for @backupInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not verify this backup. Choose a supported, complete backup file under 1 GB.'**
  String get backupInvalid;

  /// No description provided for @backupRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored {added} logs and skipped {skipped} existing logs.'**
  String backupRestored(int added, int skipped);

  /// No description provided for @backupRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore could not finish. Your existing logs were kept.'**
  String get backupRestoreFailed;

  /// No description provided for @usageEstimateNotice.
  ///
  /// In en, this message translates to:
  /// **'Estimates use public standard rates. Discounts, free quotas, taxes and charges outside this app may differ from your provider bill.'**
  String get usageEstimateNotice;

  /// No description provided for @usageMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get usageMonth;

  /// No description provided for @usageLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get usageLastMonth;

  /// No description provided for @usageAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get usageAllTime;

  /// No description provided for @usagePeriod.
  ///
  /// In en, this message translates to:
  /// **'Usage period (local time)'**
  String get usagePeriod;

  /// No description provided for @usageValueUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get usageValueUnknown;

  /// No description provided for @usageNoData.
  ///
  /// In en, this message translates to:
  /// **'No cloud calls in this period.'**
  String get usageNoData;

  /// No description provided for @usageCalls.
  ///
  /// In en, this message translates to:
  /// **'Recorded calls'**
  String get usageCalls;

  /// No description provided for @usageCallSummary.
  ///
  /// In en, this message translates to:
  /// **'Each HTTP attempt or real-time connection counts once. Legacy records contain successful responses only.'**
  String get usageCallSummary;

  /// No description provided for @usageDuration.
  ///
  /// In en, this message translates to:
  /// **'Audio duration'**
  String get usageDuration;

  /// No description provided for @usagePartialDuration.
  ///
  /// In en, this message translates to:
  /// **'{duration} measured; {count} calls unmeasured'**
  String usagePartialDuration(String duration, String count);

  /// No description provided for @usageSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String usageSeconds(String seconds);

  /// No description provided for @usageEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimated cost'**
  String get usageEstimate;

  /// No description provided for @usagePartialCost.
  ///
  /// In en, this message translates to:
  /// **'{count} calls with unknown cost'**
  String usagePartialCost(String count);

  /// No description provided for @usageAfterRecording.
  ///
  /// In en, this message translates to:
  /// **'After recording'**
  String get usageAfterRecording;

  /// No description provided for @usageRealtime.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcription'**
  String get usageRealtime;

  /// No description provided for @usageBackfill.
  ///
  /// In en, this message translates to:
  /// **'Recording backfill'**
  String get usageBackfill;

  /// No description provided for @usageStructure.
  ///
  /// In en, this message translates to:
  /// **'QSO structuring'**
  String get usageStructure;

  /// No description provided for @usageAudioImport.
  ///
  /// In en, this message translates to:
  /// **'Audio import'**
  String get usageAudioImport;

  /// No description provided for @usageConnectionCheck.
  ///
  /// In en, this message translates to:
  /// **'Provider connection test'**
  String get usageConnectionCheck;

  /// No description provided for @usageLegacy.
  ///
  /// In en, this message translates to:
  /// **'Legacy calls'**
  String get usageLegacy;

  /// No description provided for @usageUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed or unconfirmed attempts'**
  String usageUnconfirmed(String count);

  /// No description provided for @usageRateMinute.
  ///
  /// In en, this message translates to:
  /// **'{price} per audio minute · OpenAI standard API'**
  String usageRateMinute(String price);

  /// No description provided for @usageRateSecond.
  ///
  /// In en, this message translates to:
  /// **'{price} per audio second · Alibaba Cloud Model Studio Beijing'**
  String usageRateSecond(String price);

  /// No description provided for @usageRateTokens.
  ///
  /// In en, this message translates to:
  /// **'{input} input and {output} output per million text tokens · OpenAI standard API at uncached rates'**
  String usageRateTokens(String input, String output);

  /// No description provided for @usageRateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Pricing basis unknown for this model or endpoint.'**
  String get usageRateUnknown;

  /// No description provided for @usageRateSource.
  ///
  /// In en, this message translates to:
  /// **'Open official pricing'**
  String get usageRateSource;

  /// No description provided for @usageBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget reminders'**
  String get usageBudget;

  /// No description provided for @usageBudgetEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit budgets'**
  String get usageBudgetEdit;

  /// No description provided for @usageBudgetHint.
  ///
  /// In en, this message translates to:
  /// **'Set a limit per currency. Leave it blank to disable that reminder. The app reminds you once per currency each calendar month when known estimates reach the limit.'**
  String get usageBudgetHint;

  /// No description provided for @usageBudgetProgress.
  ///
  /// In en, this message translates to:
  /// **'{spent} estimated / {limit} budget'**
  String usageBudgetProgress(String spent, String limit);

  /// No description provided for @usageBudgetReached.
  ///
  /// In en, this message translates to:
  /// **'Estimated cloud usage reached your {currencies} monthly budget.'**
  String usageBudgetReached(String currencies);

  /// No description provided for @usageBudgetInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount greater than zero, or leave blank.'**
  String get usageBudgetInvalid;

  /// No description provided for @usageBudgetNone.
  ///
  /// In en, this message translates to:
  /// **'No monthly budget set.'**
  String get usageBudgetNone;

  /// No description provided for @usageWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only for recording backfill'**
  String get usageWifiOnly;

  /// No description provided for @usageWifiDesc.
  ///
  /// In en, this message translates to:
  /// **'Queued station recordings resume on Wi-Fi while the app is open. Manual retries wait for a usable connection.'**
  String get usageWifiDesc;

  /// No description provided for @usagePause.
  ///
  /// In en, this message translates to:
  /// **'Pause cloud backfill'**
  String get usagePause;

  /// No description provided for @usagePauseDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep queued recordings and audio on this device. Resume to continue previously authorized backfill.'**
  String get usagePauseDesc;

  /// No description provided for @usageDeferred.
  ///
  /// In en, this message translates to:
  /// **'Recording kept locally. Check the connection and the cloud backfill settings before retrying.'**
  String get usageDeferred;

  /// No description provided for @usageReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read cloud usage. Try reopening this page.'**
  String get usageReadFailed;

  /// No description provided for @usageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the setting. Try again.'**
  String get usageSaveFailed;

  /// No description provided for @usageNetworkWifi.
  ///
  /// In en, this message translates to:
  /// **'Current connection: Wi-Fi'**
  String get usageNetworkWifi;

  /// No description provided for @usageNetworkOther.
  ///
  /// In en, this message translates to:
  /// **'Current connection: wired, mobile or VPN'**
  String get usageNetworkOther;

  /// No description provided for @usageNetworkOffline.
  ///
  /// In en, this message translates to:
  /// **'Current connection: offline'**
  String get usageNetworkOffline;

  /// No description provided for @usageNetworkUnknown.
  ///
  /// In en, this message translates to:
  /// **'Current connection: unverified'**
  String get usageNetworkUnknown;

  /// No description provided for @localAsrTab.
  ///
  /// In en, this message translates to:
  /// **'Local after'**
  String get localAsrTab;

  /// No description provided for @localAsrTitle.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription'**
  String get localAsrTitle;

  /// No description provided for @localAsrEnable.
  ///
  /// In en, this message translates to:
  /// **'Use on-device transcription'**
  String get localAsrEnable;

  /// No description provided for @localAsrSettingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Transcribe saved recordings in Chinese and English on this device, without an API key. Audio and transcript stay on the device.'**
  String get localAsrSettingsHelp;

  /// No description provided for @localAsrRecordHelp.
  ///
  /// In en, this message translates to:
  /// **'With the model installed, recordings are transcribed on this device after saving. Open the saved recording to retry.'**
  String get localAsrRecordHelp;

  /// No description provided for @localAsrRequirements.
  ///
  /// In en, this message translates to:
  /// **'Multilingual ? {bytes} bytes (30.7 MiB) ? 64-bit Android (arm64 or x86-64). 2 GB RAM or more recommended.'**
  String localAsrRequirements(String bytes);

  /// No description provided for @localAsrInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed ? {bytes} bytes'**
  String localAsrInstalled(String bytes);

  /// No description provided for @localAsrNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Model not installed'**
  String get localAsrNotInstalled;

  /// No description provided for @localAsrProgress.
  ///
  /// In en, this message translates to:
  /// **'{received} / {total} bytes'**
  String localAsrProgress(String received, String total);

  /// No description provided for @localAsrProcess.
  ///
  /// In en, this message translates to:
  /// **'Transcribe on device'**
  String get localAsrProcess;

  /// No description provided for @localAsrPending.
  ///
  /// In en, this message translates to:
  /// **'Recording saved. Use the on-device model or edit the log manually.'**
  String get localAsrPending;

  /// No description provided for @localAsrDownload.
  ///
  /// In en, this message translates to:
  /// **'Download model'**
  String get localAsrDownload;

  /// No description provided for @localAsrDownloadAgain.
  ///
  /// In en, this message translates to:
  /// **'Download model again'**
  String get localAsrDownloadAgain;

  /// No description provided for @localAsrSources.
  ///
  /// In en, this message translates to:
  /// **'Sources and licenses'**
  String get localAsrSources;

  /// No description provided for @localAsrModelAttribution.
  ///
  /// In en, this message translates to:
  /// **'Model weights · OpenAI Whisper tiny, converted to Q5_1 by the whisper.cpp project and hosted on Hugging Face. MIT license.'**
  String get localAsrModelAttribution;

  /// No description provided for @localAsrEngineAttribution.
  ///
  /// In en, this message translates to:
  /// **'On-device engine · whisper.cpp v1.9.6 by the ggml authors. MIT license. Redistribution requires keeping the corresponding copyright and license notices.'**
  String get localAsrEngineAttribution;

  /// No description provided for @localAsrManualImport.
  ///
  /// In en, this message translates to:
  /// **'To install manually, save {fileName} from the model source to your device, then select it with Import model file. The app verifies the file before installing it.'**
  String localAsrManualImport(String fileName);

  /// No description provided for @localAsrModelSource.
  ///
  /// In en, this message translates to:
  /// **'Model source file'**
  String get localAsrModelSource;

  /// No description provided for @localAsrModelLicense.
  ///
  /// In en, this message translates to:
  /// **'Model MIT license'**
  String get localAsrModelLicense;

  /// No description provided for @localAsrEngineLicense.
  ///
  /// In en, this message translates to:
  /// **'Engine source and MIT license'**
  String get localAsrEngineLicense;

  /// No description provided for @localAsrLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link. The source and license summary is available here.'**
  String get localAsrLinkFailed;

  /// No description provided for @localAsrImport.
  ///
  /// In en, this message translates to:
  /// **'Import model file'**
  String get localAsrImport;

  /// No description provided for @localAsrVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify model'**
  String get localAsrVerify;

  /// No description provided for @localAsrDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete model'**
  String get localAsrDelete;

  /// No description provided for @localAsrInstallSuccess.
  ///
  /// In en, this message translates to:
  /// **'Model verified and installed.'**
  String get localAsrInstallSuccess;

  /// No description provided for @localAsrVerifySuccess.
  ///
  /// In en, this message translates to:
  /// **'Model integrity verified.'**
  String get localAsrVerifySuccess;

  /// No description provided for @localAsrDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Model deleted.'**
  String get localAsrDeleteSuccess;

  /// No description provided for @localAsrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription requires 64-bit Android.'**
  String get localAsrUnsupported;

  /// No description provided for @localAsrMissing.
  ///
  /// In en, this message translates to:
  /// **'Install the model in Settings ? On-device transcription, then retry.'**
  String get localAsrMissing;

  /// No description provided for @localAsrCorrupt.
  ///
  /// In en, this message translates to:
  /// **'Model size or checksum is incorrect. Download or import the supported file again.'**
  String get localAsrCorrupt;

  /// No description provided for @localAsrBusy.
  ///
  /// In en, this message translates to:
  /// **'The model is in use. Try again when the current operation finishes.'**
  String get localAsrBusy;

  /// No description provided for @localAsrSpace.
  ///
  /// In en, this message translates to:
  /// **'Free up storage for the model, then retry.'**
  String get localAsrSpace;

  /// No description provided for @localAsrDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Model download failed. Check the connection or import the model file.'**
  String get localAsrDownloadFailed;

  /// No description provided for @localAsrDownloadTimeout.
  ///
  /// In en, this message translates to:
  /// **'The model connection or transfer timed out. Retry, or save the file from a computer and import it.'**
  String get localAsrDownloadTimeout;

  /// No description provided for @localAsrDownloadDns.
  ///
  /// In en, this message translates to:
  /// **'The model host could not be resolved. Check your network or import the downloaded file.'**
  String get localAsrDownloadDns;

  /// No description provided for @localAsrDownloadTls.
  ///
  /// In en, this message translates to:
  /// **'A secure connection to the model host failed. You can import a verified model file.'**
  String get localAsrDownloadTls;

  /// No description provided for @localAsrDownloadSource.
  ///
  /// In en, this message translates to:
  /// **'The model host could not serve the file. Retry or import the downloaded file.'**
  String get localAsrDownloadSource;

  /// No description provided for @localAsrCopyDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Copy model diagnostics'**
  String get localAsrCopyDiagnostics;

  /// No description provided for @localAsrImportHelp.
  ///
  /// In en, this message translates to:
  /// **'If the phone cannot download the file, save the same file to Downloads from a computer and choose Import model file. The app verifies the file.'**
  String get localAsrImportHelp;

  /// No description provided for @localAsrStorage.
  ///
  /// In en, this message translates to:
  /// **'Could not open or save the model file. Check storage and try again.'**
  String get localAsrStorage;

  /// No description provided for @localAsrCancelled.
  ///
  /// In en, this message translates to:
  /// **'Model transfer cancelled.'**
  String get localAsrCancelled;

  /// No description provided for @localAsrAudio.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription requires a 16 kHz mono PCM WAV recording.'**
  String get localAsrAudio;

  /// No description provided for @localAsrTooLong.
  ///
  /// In en, this message translates to:
  /// **'This recording exceeds the two-hour on-device processing limit.'**
  String get localAsrTooLong;

  /// No description provided for @localAsrEmpty.
  ///
  /// In en, this message translates to:
  /// **'No speech was recognized. Play the recording or edit the log manually.'**
  String get localAsrEmpty;

  /// No description provided for @localAsrFailed.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription failed. The saved recording is available for retry.'**
  String get localAsrFailed;

  /// No description provided for @segmentReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review recording segments'**
  String get segmentReviewTitle;

  /// No description provided for @segmentReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Listen to the transcript clips. Check a boundary to split, or clear it to merge. Changes apply within this recording.'**
  String get segmentReviewHelp;

  /// No description provided for @segmentReviewProtected.
  ///
  /// In en, this message translates to:
  /// **'Saved confirmations or form edits protect these boundaries. You can still check the transcript evidence.'**
  String get segmentReviewProtected;

  /// No description provided for @segmentReviewUntimed.
  ///
  /// In en, this message translates to:
  /// **'Valid transcript timing is needed to change boundaries. Review the text here and replay the recording from the draft.'**
  String get segmentReviewUntimed;

  /// No description provided for @segmentReviewLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load this recording. Reopen its current draft if it was changed.'**
  String get segmentReviewLoadError;

  /// No description provided for @segmentReviewSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the boundaries. Try again, or reopen the recording if its draft changed.'**
  String get segmentReviewSaveError;

  /// No description provided for @segmentUseSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Select suggested boundaries'**
  String get segmentUseSuggestions;

  /// No description provided for @segmentPartCount.
  ///
  /// In en, this message translates to:
  /// **'Drafts for this recording: {count}'**
  String segmentPartCount(int count);

  /// No description provided for @segmentUseEvidence.
  ///
  /// In en, this message translates to:
  /// **'Use evidence in this draft'**
  String get segmentUseEvidence;

  /// No description provided for @segmentFieldEvidence.
  ///
  /// In en, this message translates to:
  /// **'Field evidence in this draft'**
  String get segmentFieldEvidence;

  /// No description provided for @segmentUnassignedCall.
  ///
  /// In en, this message translates to:
  /// **'Station unverified'**
  String get segmentUnassignedCall;

  /// No description provided for @segmentUnassignedReport.
  ///
  /// In en, this message translates to:
  /// **'RST direction unverified'**
  String get segmentUnassignedReport;

  /// No description provided for @segmentSplitHere.
  ///
  /// In en, this message translates to:
  /// **'Start a new contact here'**
  String get segmentSplitHere;

  /// No description provided for @segmentSuggestedCall.
  ///
  /// In en, this message translates to:
  /// **'Suggested next contact: {callsign}'**
  String segmentSuggestedCall(String callsign);

  /// No description provided for @segmentCallTarget.
  ///
  /// In en, this message translates to:
  /// **'Call target'**
  String get segmentCallTarget;

  /// No description provided for @segmentCallThirdParty.
  ///
  /// In en, this message translates to:
  /// **'Third party'**
  String get segmentCallThirdParty;

  /// No description provided for @segmentCallOverheard.
  ///
  /// In en, this message translates to:
  /// **'Overheard'**
  String get segmentCallOverheard;

  /// No description provided for @segmentApplyBoundaries.
  ///
  /// In en, this message translates to:
  /// **'Save recording boundaries'**
  String get segmentApplyBoundaries;

  /// No description provided for @segmentOtherQth.
  ///
  /// In en, this message translates to:
  /// **'Other station QTH'**
  String get segmentOtherQth;

  /// No description provided for @segmentOtherRig.
  ///
  /// In en, this message translates to:
  /// **'Other station rig'**
  String get segmentOtherRig;

  /// No description provided for @segmentOtherAntenna.
  ///
  /// In en, this message translates to:
  /// **'Other station antenna'**
  String get segmentOtherAntenna;

  /// No description provided for @segmentOtherPower.
  ///
  /// In en, this message translates to:
  /// **'Other station power'**
  String get segmentOtherPower;

  /// No description provided for @fieldTemplate.
  ///
  /// In en, this message translates to:
  /// **'Field activity template'**
  String get fieldTemplate;

  /// No description provided for @fieldOrdinary.
  ///
  /// In en, this message translates to:
  /// **'General QSO'**
  String get fieldOrdinary;

  /// No description provided for @fieldStartSession.
  ///
  /// In en, this message translates to:
  /// **'Start field session'**
  String get fieldStartSession;

  /// No description provided for @fieldQsoActivity.
  ///
  /// In en, this message translates to:
  /// **'Field activity'**
  String get fieldQsoActivity;

  /// No description provided for @fieldEditActivity.
  ///
  /// In en, this message translates to:
  /// **'Edit activity details'**
  String get fieldEditActivity;

  /// No description provided for @fieldActivationNumber.
  ///
  /// In en, this message translates to:
  /// **'Activation ID'**
  String get fieldActivationNumber;

  /// No description provided for @fieldActivationNumberHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional identifier for this activation.'**
  String get fieldActivationNumberHelp;

  /// No description provided for @fieldHunterHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank when only the other station is activating.'**
  String get fieldHunterHelp;

  /// No description provided for @fieldOwnReference.
  ///
  /// In en, this message translates to:
  /// **'My {program} reference'**
  String fieldOwnReference(String program);

  /// No description provided for @fieldContactReference.
  ///
  /// In en, this message translates to:
  /// **'Contact’s {program} reference'**
  String fieldContactReference(String program);

  /// No description provided for @fieldInvalidReference.
  ///
  /// In en, this message translates to:
  /// **'Enter a {program} reference like {example}.'**
  String fieldInvalidReference(String program, String example);

  /// No description provided for @fieldSavedCallsign.
  ///
  /// In en, this message translates to:
  /// **'Callsign saved with this activity session.'**
  String get fieldSavedCallsign;

  /// No description provided for @fieldContactChanged.
  ///
  /// In en, this message translates to:
  /// **'The current contact has changed. Reopen activity details to edit it.'**
  String get fieldContactChanged;

  /// No description provided for @fieldExportSession.
  ///
  /// In en, this message translates to:
  /// **'Export this session'**
  String get fieldExportSession;

  /// No description provided for @fieldExportReviewed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed and exported'**
  String get fieldExportReviewed;

  /// No description provided for @recordingSetup.
  ///
  /// In en, this message translates to:
  /// **'Recording setup'**
  String get recordingSetup;

  /// No description provided for @recordingSetupHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose how to capture your next contact. You can change this on Record.'**
  String get recordingSetupHelp;

  /// No description provided for @recordOnly.
  ///
  /// In en, this message translates to:
  /// **'Record only'**
  String get recordOnly;

  /// No description provided for @deviceTranscription.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription'**
  String get deviceTranscription;

  /// No description provided for @cloudTranscription.
  ///
  /// In en, this message translates to:
  /// **'Cloud after recording'**
  String get cloudTranscription;

  /// No description provided for @cloudTranscriptionTab.
  ///
  /// In en, this message translates to:
  /// **'Cloud later'**
  String get cloudTranscriptionTab;

  /// No description provided for @recordSetupLocalTab.
  ///
  /// In en, this message translates to:
  /// **'On device'**
  String get recordSetupLocalTab;

  /// No description provided for @liveCaptions.
  ///
  /// In en, this message translates to:
  /// **'Live captions'**
  String get liveCaptions;

  /// No description provided for @optionalLogAi.
  ///
  /// In en, this message translates to:
  /// **'AI log drafting (optional)'**
  String get optionalLogAi;

  /// No description provided for @optionalLogAiHelp.
  ///
  /// In en, this message translates to:
  /// **'Sends transcript and station details to the chosen service. Transcription works independently. Charges may apply.'**
  String get optionalLogAiHelp;

  /// No description provided for @setupLocalAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio stays on this device.'**
  String get setupLocalAudio;

  /// No description provided for @setupDeviceHelp.
  ///
  /// In en, this message translates to:
  /// **'Transcribe recordings on this device after saving. Retry from Review.'**
  String get setupDeviceHelp;

  /// No description provided for @setupCloudAudio.
  ///
  /// In en, this message translates to:
  /// **'Sends phone audio to the selected service when recording ends. Charges may apply.'**
  String get setupCloudAudio;

  /// No description provided for @setupLiveAudio.
  ///
  /// In en, this message translates to:
  /// **'Sends audio to Qwen during recording. Charges may apply.'**
  String get setupLiveAudio;

  /// No description provided for @setupRadioAfter.
  ///
  /// In en, this message translates to:
  /// **'VR-N76 audio stays on this device in this mode. Use on-device transcription from Review.'**
  String get setupRadioAfter;

  /// No description provided for @setupCurrentMode.
  ///
  /// In en, this message translates to:
  /// **'Selected on Record'**
  String get setupCurrentMode;

  /// No description provided for @setupCanUse.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get setupCanUse;

  /// No description provided for @setupNeedsConfig.
  ///
  /// In en, this message translates to:
  /// **'Needs setup'**
  String get setupNeedsConfig;

  /// No description provided for @setupUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Configured · Unverified'**
  String get setupUnchecked;

  /// No description provided for @setupChecked.
  ///
  /// In en, this message translates to:
  /// **'Connection verified'**
  String get setupChecked;

  /// No description provided for @setupSelectedService.
  ///
  /// In en, this message translates to:
  /// **'Current service: {name}'**
  String setupSelectedService(String name);

  /// No description provided for @setupAvailableActions.
  ///
  /// In en, this message translates to:
  /// **'Set up transcription'**
  String get setupAvailableActions;

  /// No description provided for @setupManageService.
  ///
  /// In en, this message translates to:
  /// **'Change service'**
  String get setupManageService;

  /// No description provided for @setupUseMode.
  ///
  /// In en, this message translates to:
  /// **'Use on Record'**
  String get setupUseMode;

  /// No description provided for @setupSavedKey.
  ///
  /// In en, this message translates to:
  /// **'Saved key ••••••••'**
  String get setupSavedKey;

  /// No description provided for @setupKeyNeeded.
  ///
  /// In en, this message translates to:
  /// **'Enter an API key for this service and address.'**
  String get setupKeyNeeded;

  /// No description provided for @setupNewService.
  ///
  /// In en, this message translates to:
  /// **'Add {name}'**
  String setupNewService(String name);

  /// No description provided for @setupChooseService.
  ///
  /// In en, this message translates to:
  /// **'Choose a service'**
  String get setupChooseService;

  /// No description provided for @setupAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced settings'**
  String get setupAdvanced;

  /// No description provided for @setupSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save setup. Check your inputs and try again.'**
  String get setupSaveFailed;

  /// No description provided for @setupLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read setup. Try again.'**
  String get setupLoadFailed;

  /// No description provided for @setupNoSafeProbe.
  ///
  /// In en, this message translates to:
  /// **'Availability is checked when you use this service.'**
  String get setupNoSafeProbe;

  /// No description provided for @setupDisableAi.
  ///
  /// In en, this message translates to:
  /// **'Turn off AI log drafting'**
  String get setupDisableAi;

  /// No description provided for @setupEnableDevice.
  ///
  /// In en, this message translates to:
  /// **'Use on-device transcription'**
  String get setupEnableDevice;

  /// No description provided for @setupDeviceInstalledIdle.
  ///
  /// In en, this message translates to:
  /// **'Installed · inactive'**
  String get setupDeviceInstalledIdle;

  /// No description provided for @setupDeviceReady.
  ///
  /// In en, this message translates to:
  /// **'Installed · enabled'**
  String get setupDeviceReady;

  /// No description provided for @setupDeviceLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading model status…'**
  String get setupDeviceLoading;

  /// No description provided for @setupDeviceVerify.
  ///
  /// In en, this message translates to:
  /// **'Checking the model file…'**
  String get setupDeviceVerify;

  /// No description provided for @setupDeviceImport.
  ///
  /// In en, this message translates to:
  /// **'Importing the model…'**
  String get setupDeviceImport;

  /// No description provided for @setupDeviceFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Retry or import a model file.'**
  String get setupDeviceFailed;

  /// No description provided for @setupRadioService.
  ///
  /// In en, this message translates to:
  /// **'Live service'**
  String get setupRadioService;

  /// No description provided for @setupRadioAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Upload authorized'**
  String get setupRadioAuthorized;

  /// No description provided for @setupRadioNotAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Upload needs your permission'**
  String get setupRadioNotAuthorized;

  /// No description provided for @setupRadioConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect VR-N76'**
  String get setupRadioConnect;

  /// No description provided for @setupRadioAllow.
  ///
  /// In en, this message translates to:
  /// **'Authorize live captions'**
  String get setupRadioAllow;

  /// No description provided for @setupRecordCloud.
  ///
  /// In en, this message translates to:
  /// **'Start cloud recording'**
  String get setupRecordCloud;

  /// No description provided for @setupRecordLive.
  ///
  /// In en, this message translates to:
  /// **'Start live captions'**
  String get setupRecordLive;

  /// No description provided for @setupModelAdvancedHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a compatible model ID for this task.'**
  String get setupModelAdvancedHint;

  /// No description provided for @setupProviderChanged.
  ///
  /// In en, this message translates to:
  /// **'Enter the API key again when the service address changes.'**
  String get setupProviderChanged;

  /// No description provided for @setupConfigureAi.
  ///
  /// In en, this message translates to:
  /// **'Set up AI drafting'**
  String get setupConfigureAi;

  /// No description provided for @setupManageLocal.
  ///
  /// In en, this message translates to:
  /// **'Manage on-device model'**
  String get setupManageLocal;

  /// No description provided for @setupGoToRecord.
  ///
  /// In en, this message translates to:
  /// **'Go to Record'**
  String get setupGoToRecord;

  /// No description provided for @setupCurrentShort.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get setupCurrentShort;

  /// No description provided for @setupUseShort.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get setupUseShort;

  /// No description provided for @setupSetUpShort.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get setupSetUpShort;

  /// No description provided for @setupInstallShort.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get setupInstallShort;

  /// No description provided for @setupManageShort.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get setupManageShort;

  /// No description provided for @setupChangeShort.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get setupChangeShort;

  /// No description provided for @setupLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking setup…'**
  String get setupLoading;

  /// No description provided for @setupAiOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get setupAiOff;

  /// No description provided for @setupDeviceAudioShort.
  ///
  /// In en, this message translates to:
  /// **'Transcribes saved audio on this device.'**
  String get setupDeviceAudioShort;

  /// No description provided for @setupCloudAudioShort.
  ///
  /// In en, this message translates to:
  /// **'Uploads after recording. Charges may apply.'**
  String get setupCloudAudioShort;

  /// No description provided for @setupLiveAudioShort.
  ///
  /// In en, this message translates to:
  /// **'Uploads during recording. Charges may apply.'**
  String get setupLiveAudioShort;

  /// No description provided for @setupAiAudioShort.
  ///
  /// In en, this message translates to:
  /// **'Sends text and station details. Charges may apply.'**
  String get setupAiAudioShort;

  /// No description provided for @setupManageTask.
  ///
  /// In en, this message translates to:
  /// **'Change service for {task}'**
  String setupManageTask(String task);

  /// No description provided for @setupRadioLinked.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connected'**
  String get setupRadioLinked;

  /// No description provided for @setupRadioDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth disconnected'**
  String get setupRadioDisconnected;

  /// No description provided for @satelliteQso.
  ///
  /// In en, this message translates to:
  /// **'Satellite QSO'**
  String get satelliteQso;

  /// No description provided for @satelliteStartSession.
  ///
  /// In en, this message translates to:
  /// **'Start satellite session'**
  String get satelliteStartSession;

  /// No description provided for @satelliteCardTx.
  ///
  /// In en, this message translates to:
  /// **'Uplink TX'**
  String get satelliteCardTx;

  /// No description provided for @satelliteName.
  ///
  /// In en, this message translates to:
  /// **'Satellite name'**
  String get satelliteName;

  /// No description provided for @satelliteUplink.
  ///
  /// In en, this message translates to:
  /// **'Uplink (local TX)'**
  String get satelliteUplink;

  /// No description provided for @satelliteDownlink.
  ///
  /// In en, this message translates to:
  /// **'Downlink (local RX)'**
  String get satelliteDownlink;

  /// No description provided for @satelliteUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get satelliteUnknown;

  /// No description provided for @satelliteOptional.
  ///
  /// In en, this message translates to:
  /// **'Leave unknown values blank.'**
  String get satelliteOptional;

  /// No description provided for @satelliteInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Use ASCII characters in the ADIF satellite name.'**
  String get satelliteInvalidName;

  /// No description provided for @satelliteRequirements.
  ///
  /// In en, this message translates to:
  /// **'Enter the callsign, time, and both signal reports to confirm.'**
  String get satelliteRequirements;

  /// No description provided for @satelliteDirectionValue.
  ///
  /// In en, this message translates to:
  /// **'{direction} · {value}'**
  String satelliteDirectionValue(String direction, String value);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
