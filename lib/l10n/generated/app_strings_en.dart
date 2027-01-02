// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppStringsEn extends AppStrings {
  AppStringsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Orion';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDone => 'Done';

  @override
  String get actionSave => 'Save';

  @override
  String get actionClose => 'Close';

  @override
  String get actionBack => 'Back';

  @override
  String get authSignInTitle => 'Welcome to Orion';

  @override
  String get authSignInSubtitle => 'Lap timing and telemetry for track days.';

  @override
  String get authSignUpTitle => 'Create your account';

  @override
  String get authSignUpSubtitle =>
      'Track days, laps and telemetry.\nAll in one place.';

  @override
  String get authResetTitle => 'Reset your password';

  @override
  String get authResetSubtitle =>
      'We\'ll email you a link to set a new password.';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordHint => 'Enter password';

  @override
  String get authConfirmPasswordLabel => 'Confirm password';

  @override
  String get authSignInAction => 'Sign in';

  @override
  String get authSignUpAction => 'Create account';

  @override
  String get authResetAction => 'Send reset link';

  @override
  String get authSignOutAction => 'Sign out';

  @override
  String get authForgotPasswordAction => 'Forgot password?';

  @override
  String get authBackToSignInAction => 'Back to sign in';

  @override
  String get authNoAccountPrompt => 'No account yet?';

  @override
  String get authHasAccountPrompt => 'Already have an account?';

  @override
  String get authResetSentTitle => 'Check your inbox';

  @override
  String authResetSentBody(String email) {
    return 'If $email has an account, a reset link is on its way.';
  }

  @override
  String get authResetResendPrompt => 'Nothing there?';

  @override
  String get authResetResendAction => 'Send it again';

  @override
  String authResetResendWait(int seconds) {
    return 'Sent. You can send it again in ${seconds}s.';
  }

  @override
  String get authSignOutSheetTitle => 'Sign out?';

  @override
  String authSignOutSheetBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions haven\'t uploaded yet. They stay on this phone.',
      one: '1 session hasn\'t uploaded yet. It stays on this phone.',
    );
    return '$_temp0';
  }

  @override
  String get authVerifyTitle => 'Verify your email';

  @override
  String authVerifySubtitle(String email) {
    return 'We sent a link to $email.';
  }

  @override
  String get authVerifyWaiting => 'Waiting for verification…';

  @override
  String get authVerifyResendPrompt => 'Nothing in your inbox? Check spam, or';

  @override
  String get authVerifyResendAction => 'send it again.';

  @override
  String authVerifyResendWait(int seconds) {
    return 'Nothing in your inbox? Check spam. You can send it again in ${seconds}s.';
  }

  @override
  String get authVerifyCheckAction => 'Verify email';

  @override
  String get authVerifyNotVerifiedYet =>
      'Not verified yet. Open the link, then try again.';

  @override
  String get authVerifyUseAnotherAccount => 'Use a different account';

  @override
  String get authVerifiedTitle => 'Email verified';

  @override
  String get authVerifiedBody => 'You\'re signed in.';

  @override
  String get authContinueAction => 'Continue';

  @override
  String get validationEmailRequired => 'Enter your email address';

  @override
  String get validationEmailInvalid =>
      'That doesn\'t look like an email address';

  @override
  String get validationPasswordRequired => 'Enter a password';

  @override
  String get validationPasswordTooShort => 'Use at least 8 characters';

  @override
  String get validationPasswordMismatch => 'Passwords don\'t match';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorNetwork => 'No connection. Check your network and try again.';

  @override
  String get errorNetworkTitle => 'No connection';

  @override
  String get errorNetworkBody => 'Check your network and try again.';

  @override
  String get errorUnauthorized => 'Your session expired. Sign in again.';

  @override
  String get errorNotFound => 'We couldn\'t find what you were looking for.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get errorUnknownBody => 'Please try again.';

  @override
  String get errorLocationPermission =>
      'Orion needs location access to time your laps.';

  @override
  String get errorStorage =>
      'Couldn\'t save to this device. Free up some space.';

  @override
  String get errorInvalidCredentials => 'That email and password don\'t match.';

  @override
  String get errorEmailInUse => 'An account already uses that email.';

  @override
  String get errorWeakPassword => 'Pick a stronger password.';

  @override
  String get errorUserDisabled => 'This account has been disabled.';

  @override
  String get errorTooManyRequests =>
      'Too many attempts. Wait a moment and try again.';

  @override
  String get errorRequiresRecentLogin =>
      'For your security, sign out and back in, then try again.';

  @override
  String get errorAuthConfigMissing =>
      'Auth isn\'t configured yet. Fill in the Firebase placeholders.';

  @override
  String get errorBluetoothPermission =>
      'Orion needs Bluetooth access to find your device.';

  @override
  String get errorBluetoothOff =>
      'Bluetooth is switched off. Turn it on to continue.';

  @override
  String get errorBluetoothUnsupported =>
      'This phone doesn\'t support Bluetooth Low Energy.';

  @override
  String get errorBluetoothConnect =>
      'Couldn\'t reach that device. Move closer and try again.';

  @override
  String get errorBluetoothNotFound =>
      'Couldn\'t find that device nearby. Check it\'s powered on and in range.';

  @override
  String get errorBluetoothWrongDevice =>
      'That doesn\'t look like the device you picked.';

  @override
  String get tabTracks => 'Tracks';

  @override
  String get tabTimer => 'Timer';

  @override
  String get tabSessions => 'Sessions';

  @override
  String get menuTitle => 'Menu';

  @override
  String get menuProfile => 'Profile';

  @override
  String get menuDevices => 'Devices';

  @override
  String get menuSettings => 'Settings';

  @override
  String get menuSignedOutName => 'Your profile';

  @override
  String get tracksTitle => 'Tracks';

  @override
  String get tracksEmptyTitle => 'No tracks yet';

  @override
  String get tracksEmptyBody =>
      'Browse the catalog or draw your own start/finish line to get going.';

  @override
  String get tracksSearchHint => 'Search circuits';

  @override
  String get tracksSearchClear => 'Clear search';

  @override
  String get tracksLoadingTitle => 'Loading circuits';

  @override
  String get tracksLoadingBody =>
      'Fetching the track catalog. This happens once.';

  @override
  String get tracksNoMatchTitle => 'No circuits match';

  @override
  String get tracksNoMatchBody =>
      'Try a different search, or clear the filters you\'ve set.';

  @override
  String get tracksLocationUnavailable =>
      'Sorted A–Z. Allow location access to sort by distance.';

  @override
  String get tracksLocationDeniedForever =>
      'Sorted A–Z. Location is turned off for Orion, so nearest-first isn\'t available.';

  @override
  String get tracksLocationAllow => 'Allow location';

  @override
  String get tracksLocationSettings => 'Open settings';

  @override
  String get tracksSortFilterAction => 'Filter';

  @override
  String get tracksSortFilterTitle => 'Filter';

  @override
  String get tracksSortSection => 'Sort by';

  @override
  String get tracksSortDistance => 'Distance';

  @override
  String get tracksSortAlphabetical => 'Name (A–Z)';

  @override
  String get tracksSortAlphabeticalDescending => 'Name (Z–A)';

  @override
  String get tracksFilterCreatorSection => 'Source';

  @override
  String get tracksCreatorAll => 'All tracks';

  @override
  String get tracksCreatorMine => 'My tracks';

  @override
  String get tracksFilterClear => 'Clear filters';

  @override
  String get tracksFilterApply => 'Show results';

  @override
  String get trackTypeCar => 'Car';

  @override
  String get trackTypeKart => 'Kart';

  @override
  String get trackTypeRc => 'RC';

  @override
  String get trackConfigsEmptyTitle => 'No layouts';

  @override
  String get trackConfigsEmptyBody => 'This track has no layouts yet.';

  @override
  String get trackEditorAction => 'Draw a track';

  @override
  String get trackEditorNoLocationTitle => 'Where are you?';

  @override
  String get trackEditorNoLocationBody =>
      'Drawing a track needs a map of where you are, so Orion needs location access.';

  @override
  String get trackEditorZoomIn => 'Zoom in';

  @override
  String get trackEditorZoomOut => 'Zoom out';

  @override
  String get trackMapNotDriven => 'Not driven';

  @override
  String get trackMapLegendStart => 'Start: solid line';

  @override
  String get trackMapLegendFinish => 'Finish: checkered band';

  @override
  String get trackMapLegendSector => 'Sector: dashed, numbered';

  @override
  String get trackMapOutlinePending =>
      'The outline appears after your first lap here.';

  @override
  String get trackEditTrackTitle => 'Edit track';

  @override
  String get trackDeleteTrackTitle => 'Delete this track?';

  @override
  String get trackDeleteTrackBody =>
      'The track and all of its layouts will be deleted.';

  @override
  String get trackDeleteTrackKeepsSessions =>
      'The track and all of its layouts will be deleted. Your sessions here are kept, but lose the track\'s name.';

  @override
  String get trackDeleteTrackConfirm => 'Delete';

  @override
  String get trackEditorDiscardTitle => 'Discard this track?';

  @override
  String get trackEditorDiscardBody => 'Nothing you\'ve drawn will be kept.';

  @override
  String get trackEditorDiscardConfirm => 'Discard';

  @override
  String get trackSessionsSection => 'Sessions';

  @override
  String get trackSessionsEmpty => 'No sessions recorded on this track yet.';

  @override
  String get trackSessionsShowMore => 'Show more';

  @override
  String get trackMapSelect => 'Use this layout';

  @override
  String get trackMapDeselect => 'Stop using';

  @override
  String trackMapOpenSemantics(String name) {
    return 'Preview $name on the map';
  }

  @override
  String get trackMapEmptyTitle => 'Nothing to map';

  @override
  String get trackMapEmptyBody => 'No outline recorded for this layout.';

  @override
  String get mapAttribution => '© OpenStreetMap contributors';

  @override
  String get mapAttributionSemantics => 'Open the OpenStreetMap copyright page';

  @override
  String get mapboxAttribution => '© Mapbox';

  @override
  String get mapboxAttributionSemantics => 'Open the Mapbox copyright page';

  @override
  String get mapboxLogo => 'Mapbox';

  @override
  String get mapCreditOpenFreeMap => 'OpenFreeMap';

  @override
  String get mapCreditOpenMapTiles => '© OpenMapTiles';

  @override
  String get mapCreditOsm => '© OpenStreetMap';

  @override
  String get mapCreditMaxar => '© Maxar';

  @override
  String get mapCreditImprove => 'Improve this map';

  @override
  String get mapRecentre => 'Frame the layout again';

  @override
  String trackDistanceMiles(String miles) {
    return '$miles mi';
  }

  @override
  String trackDistanceKilometres(String kilometres) {
    return '$kilometres km';
  }

  @override
  String trackLengthMiles(String miles) {
    return '$miles mi';
  }

  @override
  String trackLengthKilometres(String kilometres) {
    return '$kilometres km';
  }

  @override
  String trackLengthFeet(String feet) {
    return '$feet ft';
  }

  @override
  String trackLengthMetres(String metres) {
    return '$metres m';
  }

  @override
  String get sessionsTitle => 'Sessions';

  @override
  String get sessionsEmptyTitle => 'No sessions recorded';

  @override
  String get sessionsEmptyBody =>
      'Pick a track, connect your adapter and your first session will show up here.';

  @override
  String get sessionsImportAction => 'Import a session';

  @override
  String get sessionsImportTitle => 'Import a session';

  @override
  String get sessionsImportBody =>
      'Bring in a recording from another lap timer. You can also share one to Orion from another app.';

  @override
  String get sessionsImportChoose => 'Choose a file';

  @override
  String get sessionsImportChooseAnother => 'Choose another file';

  @override
  String get sessionsImportConfirm => 'Import';

  @override
  String get sessionsImportOpen => 'Open session';

  @override
  String get sessionsImportTrack => 'Track';

  @override
  String get sessionsImportTrackNew => 'New track';

  @override
  String get sessionsImportTrackNone => 'None';

  @override
  String get sessionsImportLayout => 'Layout';

  @override
  String get sessionsImportDate => 'Date';

  @override
  String get sessionsImportDateMissing => 'Not in the file';

  @override
  String sessionsImportMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get sessionsImportAlready => 'You\'ve already imported this file.';

  @override
  String get sessionsImportNoLaps =>
      'No complete laps found. This will be saved as a free drive.';

  @override
  String get sessionsImportTrackName => 'Track name (optional)';

  @override
  String get sessionsImportLayoutName => 'Layout name (optional)';

  @override
  String get sessionsImportUnopenable =>
      'Couldn\'t open that file. Make sure it\'s downloaded, then try again.';

  @override
  String get sessionsImportTooLarge =>
      'That file is too big. The limit is 64 MB.';

  @override
  String get sessionsImportUnreadable =>
      'Couldn\'t read that file. Try a different one.';

  @override
  String get sessionsSearchHint => 'Search track or layout';

  @override
  String get sessionsSearchClear => 'Clear search';

  @override
  String get sessionsLoadingTitle => 'Loading sessions';

  @override
  String get sessionsLoadingBody =>
      'Fetching your session history. This happens once.';

  @override
  String get sessionsNoMatchTitle => 'No sessions match';

  @override
  String get sessionsNoMatchBody =>
      'Try a different search, or clear the filters you\'ve set.';

  @override
  String get sessionsRemoveSheetTitle => 'Delete this session?';

  @override
  String sessionsRemoveSheetBody(String name) {
    return '$name\nThis can\'t be undone.';
  }

  @override
  String get sessionsRemoveConfirm => 'Delete';

  @override
  String get sessionsSortFilterTitle => 'Filter';

  @override
  String get sessionsSortSection => 'Sort by';

  @override
  String get sessionsSortDate => 'Newest first';

  @override
  String get sessionsSortDateAscending => 'Oldest first';

  @override
  String get sessionsSortTrackName => 'Track name (A–Z)';

  @override
  String get sessionsSortTrackNameDescending => 'Track name (Z–A)';

  @override
  String get sessionsPersonalBestsOnly => 'Personal bests';

  @override
  String get sessionsPersonalBest => 'Personal best';

  @override
  String get sessionsFilterSection => 'Filter by';

  @override
  String get sessionsDateRangeAny => 'All time';

  @override
  String get sessionsDateRangeLast7Days => 'Last 7 days';

  @override
  String get sessionsDateRangeLast30Days => 'Last 30 days';

  @override
  String get sessionsDateRangeThisYear => 'This year';

  @override
  String get sessionsDateRangeCustom => 'Custom range';

  @override
  String get sessionsDateRangeFromSheetTitle => 'From';

  @override
  String get sessionsDateRangeToSheetTitle => 'To';

  @override
  String get sessionsFilterClear => 'Clear filters';

  @override
  String get sessionsFilterApply => 'Show results';

  @override
  String get sessionsUnknownTrack => 'Unknown track';

  @override
  String get sessionsScoring => 'Scoring…';

  @override
  String get sessionsGroupPending => 'Not uploaded yet';

  @override
  String get sessionsGroupUndated => 'No date';

  @override
  String get sessionsPendingWaiting => 'Waiting';

  @override
  String get sessionsPendingFailed => 'Not uploaded';

  @override
  String get sessionsPendingUploading => 'Uploading';

  @override
  String get sessionsPendingProcessing => 'Processing';

  @override
  String sessionsLapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count laps',
      one: '1 lap',
    );
    return '$_temp0';
  }

  @override
  String get sessionsPendingSheetTitle => 'Not uploaded yet';

  @override
  String get sessionsPendingSheetBody =>
      'Saved on your phone. Orion keeps trying to upload it.';

  @override
  String get sessionsPendingSheetFailedBody => 'Saved on your phone.';

  @override
  String get sessionsPendingSheetProcessingBody =>
      'Uploaded. It appears here once scored.';

  @override
  String get sessionSummaryLapCount => 'Laps';

  @override
  String get sessionSummaryTotalTime => 'Total time';

  @override
  String get sessionSummaryTopSpeed => 'Top speed';

  @override
  String sessionSummaryTopSpeedMph(String speed) {
    return '$speed mph';
  }

  @override
  String sessionSummaryTopSpeedKph(String speed) {
    return '$speed km/h';
  }

  @override
  String get sessionSummaryOptimalLap => 'Optimal lap';

  @override
  String get sessionSummaryOutLap => 'Out lap';

  @override
  String get sessionSummaryScoringTitle => 'Scoring in progress';

  @override
  String get sessionSummaryScoringBody => 'This can take a minute.';

  @override
  String get sessionSummaryScoringStalledTitle => 'Scoring didn\'t finish';

  @override
  String get sessionSummaryScoringStalledBody => 'Your laps are saved.';

  @override
  String sessionSummaryLapNumber(int number) {
    return 'Lap $number';
  }

  @override
  String get analysisTitle => 'Coaching';

  @override
  String analysisSector(int number) {
    return 'Sector $number';
  }

  @override
  String get lapPlaybackPlay => 'Play';

  @override
  String get lapPlaybackPause => 'Pause';

  @override
  String get lapPlaybackGap => 'Gap';

  @override
  String get lapPlaybackTime => 'Lap time';

  @override
  String playbackSpeed(String speed) {
    return '${speed}x';
  }

  @override
  String get playbackSpeedLabel => 'Playback speed';

  @override
  String get compareAction => 'Compare';

  @override
  String get compareTitle => 'Compare with';

  @override
  String get compareOff => 'Stop comparing';

  @override
  String get compareThisSession => 'This session';

  @override
  String get comparePersonalBest => 'Personal best';

  @override
  String get compareNoLaps => 'No other timed laps.';

  @override
  String get compareUnavailable => 'Couldn\'t load that lap.';

  @override
  String get lapPlaybackLaps => 'Laps';

  @override
  String lapPlaybackChooseLap(String lap, String time) {
    return '$lap, $time. Choose another lap';
  }

  @override
  String compareChangeLap(String lap) {
    return 'Compared with $lap. Change';
  }

  @override
  String get playbackViewLabel => 'View';

  @override
  String get playbackViewDrive => 'Drive';

  @override
  String get driveSceneLabel => 'The road ahead of the car';

  @override
  String get driveTrackMap => 'Where the car is';

  @override
  String get driveSpeedDial => 'Speed';

  @override
  String get driveRevDial => 'RPM';

  @override
  String get driveGMeter => 'G meter';

  @override
  String driveBehind(String gap) {
    return '$gap s behind';
  }

  @override
  String driveAhead(String gap) {
    return '$gap s ahead';
  }

  @override
  String driveVersus(String value) {
    return 'vs $value';
  }

  @override
  String get playbackViewLine => 'Line';

  @override
  String get playbackViewGraphs => 'Graphs';

  @override
  String get playbackBraking => 'Braking';

  @override
  String get playbackSteady => 'Steady';

  @override
  String get playbackAccelerating => 'Accelerating';

  @override
  String get playbackMapPhases => 'Braking and acceleration';

  @override
  String turnNumber(int number) {
    return 'Turn $number';
  }

  @override
  String get turnPrevious => 'Previous turn';

  @override
  String get turnNext => 'Next turn';

  @override
  String get turnEntry => 'Entry';

  @override
  String get turnSlowest => 'Slowest';

  @override
  String get turnExit => 'Exit';

  @override
  String get turnBrakesAt => 'Brakes at';

  @override
  String get turnNoBraking => 'None';

  @override
  String get turnBrakePin => 'Brakes';

  @override
  String get playbackMapToggle => 'Show the map';

  @override
  String compareLapOn(String lap, String date) {
    return '$lap, $date';
  }

  @override
  String get playbackFollowToggle => 'Follow the car';

  @override
  String get playbackMapRecentre => 'Frame the route again';

  @override
  String get lapPlaybackTimelineLabel => 'Lap timeline';

  @override
  String get lapPlaybackEmptyTitle => 'No telemetry for this lap';

  @override
  String get lapPlaybackEmptyBody =>
      'This lap doesn\'t have recorded position data to play back.';

  @override
  String get playbackDisplayTitle => 'Display';

  @override
  String get playbackTabMap => 'Map';

  @override
  String get playbackMapColourBy => 'Color the map by';

  @override
  String get playbackTabGraph => 'Graph';

  @override
  String get playbackGraphsCustomHint => 'Choose your own';

  @override
  String get playbackGraphsClear => 'Clear';

  @override
  String playbackGraphsCount(int count, int max) {
    return '$count of $max';
  }

  @override
  String get lapPlaybackPresetHandling => 'Handling';

  @override
  String get lapPlaybackPresetShifting => 'Shifting';

  @override
  String get lapPlaybackPresetInputs => 'Inputs';

  @override
  String get lapPlaybackPresetPower => 'Power';

  @override
  String get lapPlaybackPresetTemperatures => 'Temperatures';

  @override
  String get lapPlaybackPresetElevation => 'Elevation';

  @override
  String get playbackGraphsCustom => 'Custom';

  @override
  String get playbackGraphsPickEmpty =>
      'No graphs up. Choose some with the button at the top right.';

  @override
  String get playbackGapGained => 'Gained';

  @override
  String get playbackGapLost => 'Lost';

  @override
  String get playbackLapShape => 'The lap from above';

  @override
  String turnCostLost(String seconds) {
    return 'Lost ${seconds}s';
  }

  @override
  String turnCostGained(String seconds) {
    return 'Gained ${seconds}s';
  }

  @override
  String get turnCostEven => 'Even';

  @override
  String playbackMoveChannel(String channel) {
    return 'Hold and drag to reorder $channel';
  }

  @override
  String get lapPlaybackMapNone => 'Lap time';

  @override
  String get sessionTypeSection => 'Discipline';

  @override
  String get sessionTypeCircuit => 'Circuit';

  @override
  String get sessionTypeHillClimb => 'Hill climb';

  @override
  String get sessionTypeFreeDrive => 'Free drive';

  @override
  String get sessionTypeDrag => 'Drag';

  @override
  String get lapTimerEmptyTitle => 'No track selected';

  @override
  String get lapTimerEmptyLocate => 'Find nearest track';

  @override
  String get lapTimerEmptyBody =>
      'Pick a track and layout from the Tracks tab to start timing laps.';

  @override
  String get lapTimerEmptyNoLocationBody =>
      'Couldn\'t find your location. Try again, or pick a track from the Tracks tab.';

  @override
  String get lapTimerNoStartLineTitle => 'This layout can\'t be timed';

  @override
  String get lapTimerNoStartLineBody =>
      'There\'s no recorded start/finish line for this layout, so the timer has nothing to trigger against.';

  @override
  String get lapTimerStart => 'Start session';

  @override
  String get sessionsPendingDiscardTitle => 'Discard this session?';

  @override
  String get sessionsPendingDiscardBody => 'This can\'t be undone.';

  @override
  String get sessionsPendingDiscard => 'Discard';

  @override
  String get timerReadyGps => 'GPS';

  @override
  String get timerReadyPhoneGps => 'Phone GPS';

  @override
  String get timerReadyNotPaired => 'Not paired';

  @override
  String get timerReadyTapToPair => 'Tap to pair';

  @override
  String get timerReadyConnecting => 'Connecting…';

  @override
  String get timerReadyNoFix => 'No GPS fix yet';

  @override
  String get timerReadyNoCarData => 'Turn on the ignition';

  @override
  String get timerReadyTapToConnect => 'Tap to connect';

  @override
  String get timerReadyBluetoothOff => 'Turn on Bluetooth';

  @override
  String get timerReadyLocationOff => 'Location off';

  @override
  String get timerReadyNoPermission => 'Permission needed';

  @override
  String timerReadyAccuracyMetres(int metres) {
    return '±$metres m';
  }

  @override
  String timerReadyAccuracyFeet(int feet) {
    return '±$feet ft';
  }

  @override
  String timerReadySatellites(int count) {
    return '$count sats';
  }

  @override
  String get timerReadyConnected => 'Connected';

  @override
  String timerReadyCharge(int percent) {
    return '$percent%';
  }

  @override
  String timerTrackNearbyTitle(String name) {
    return 'You\'re at $name';
  }

  @override
  String get timerTrackSwitch => 'Switch';

  @override
  String get timerTrackSuggested => 'Nearest track';

  @override
  String get timerTrackBestLap => 'Best lap';

  @override
  String get timerFarTitle => 'Location warning';

  @override
  String timerFarBody(String name, String distance) {
    return 'You don\'t seem to be at the circuit.';
  }

  @override
  String get timerFarStart => 'Start anyway';

  @override
  String get preflightTitle => 'Getting ready';

  @override
  String get preflightBody => 'The timer opens as soon as everything is ready.';

  @override
  String get preflightReceiving => 'Receiving data';

  @override
  String get preflightWaitingCar => 'Waiting for the car';

  @override
  String get preflightCheckIgnition => 'No answer yet. Is the ignition on?';

  @override
  String get preflightCheckGpsDevice => 'No answer yet. Is it switched on?';

  @override
  String get preflightSkipped => 'Skipped';

  @override
  String get preflightSkipObd => 'Start without OBD';

  @override
  String get preflightFixBluetooth => 'Fix Bluetooth';

  @override
  String get timerPhoneGpsConfirm => 'Use phone GPS';

  @override
  String get timerPhoneGpsNeedsPermission =>
      'Allow location so Orion can time laps with this phone.';

  @override
  String get timerPhoneGpsNeedsService =>
      'Location is switched off on this phone, so there\'s nothing to record from.';

  @override
  String get timerPhoneGpsAllow => 'Allow location';

  @override
  String get timerPhoneGpsSettings => 'Open settings';

  @override
  String get stopwatchLastLap => 'Last lap';

  @override
  String get stopwatchSessionBest => 'Session best';

  @override
  String get stopwatchPersonalBest => 'Personal best';

  @override
  String get stopwatchCurrentLap => 'Current lap';

  @override
  String get stopwatchEndConfirmTitle => 'End this session?';

  @override
  String get stopwatchEndConfirmBody =>
      'Your laps are saved and upload when you have a connection.';

  @override
  String get stopwatchEndNoLapsBody =>
      'You haven\'t crossed the start line yet.';

  @override
  String get stopwatchEndDriveBody =>
      'Your drive is saved and uploads when you have a connection.';

  @override
  String get stopwatchNothingSavedTitle => 'Nothing was saved';

  @override
  String get stopwatchNothingSavedBody => 'Orion never got a GPS signal.';

  @override
  String get stopwatchEndParkedBody => 'Drive off to keep going.';

  @override
  String stopwatchEndParkedTitle(String time) {
    return 'Ending in $time';
  }

  @override
  String get stopwatchEndConfirmAction => 'End session';

  @override
  String get stopwatchEndConfirmCancel => 'Keep driving';

  @override
  String get stopwatchTooShortTitle => 'Too short to save';

  @override
  String get stopwatchTooShortBody =>
      'There\'s very little driving in this session. Discarding it can\'t be undone.';

  @override
  String get stopwatchTooShortDiscard => 'Discard';

  @override
  String get stopwatchTooShortKeep => 'Save anyway';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileEmptyTitle => 'Set up your profile';

  @override
  String get profileEmptyBody =>
      'Add your name so your lap times have someone attached to them.';

  @override
  String get profileEmptyAction => 'Create profile';

  @override
  String get profileCreateTitle => 'Create profile';

  @override
  String get profileEditTitle => 'Edit profile';

  @override
  String profileSessionsSince(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0 since $month';
  }

  @override
  String get profileNotSetLabel => 'Not set';

  @override
  String get profileEditAction => 'Edit';

  @override
  String get profileBestScoreSection => 'Best score';

  @override
  String get profileAverageScore => 'Average score';

  @override
  String get profileNoScores =>
      'Finish a session with timed laps to get your first score.';

  @override
  String get profileAllTimeSection => 'All time';

  @override
  String get profileDrivingTime => 'Driving time';

  @override
  String get profileLaps => 'Laps';

  @override
  String profileHoursMinutes(String hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String profileMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String profileTracksSection(int tracks, int layouts) {
    String _temp0 = intl.Intl.pluralLogic(
      tracks,
      locale: localeName,
      other: '$tracks tracks',
      one: '1 track',
    );
    String _temp1 = intl.Intl.pluralLogic(
      layouts,
      locale: localeName,
      other: '$layouts layouts',
      one: '1 layout',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get profileSeeAll => 'See all';

  @override
  String profileSessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String get drivenTracksTitle => 'Your tracks';

  @override
  String get drivenTracksOrder => 'Most driven first';

  @override
  String get drivenTracksBestLap => 'Best lap';

  @override
  String get scoreHistoryTitle => 'Scores';

  @override
  String get scoreHistoryAverage => 'Average';

  @override
  String get scoreHistoryHighest => 'Highest';

  @override
  String get scoreHistorySession => 'Session';

  @override
  String get scoreHistoryOrder => 'Highest first';

  @override
  String scoreHistoryChart(int count, int average, int highest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return 'Scores of $_temp0, average $average, highest $highest';
  }

  @override
  String get whereYouDroveTitle => 'Where you drove';

  @override
  String get whereYouDroveDistance => 'Distance';

  @override
  String get whereYouDroveTime => 'Time';

  @override
  String get whereYouDroveFreeDrives => 'Free drives';

  @override
  String get profileUsernameLabel => 'Username';

  @override
  String get profileFirstNameLabel => 'First name';

  @override
  String get profileLastNameLabel => 'Last name';

  @override
  String get profilePhotoSheetTitle => 'Profile photo';

  @override
  String get profilePhotoTakePhoto => 'Take a photo';

  @override
  String get profilePhotoChooseFromLibrary => 'Choose from library';

  @override
  String get profilePhotoRemove => 'Remove photo';

  @override
  String get profilePhotoNotSaved =>
      'Your details were saved, but your photo wasn\'t. Tap Save to try again.';

  @override
  String get profilePhotoFailed =>
      'That photo couldn\'t be used. Check the app\'s camera and photo permissions.';

  @override
  String get unitGShort => 'g';

  @override
  String get unitRpmShort => 'rpm';

  @override
  String get unitSecondsShort => 's';

  @override
  String get unitMinutesShort => 'min';

  @override
  String get unitHoursShort => 'hr';

  @override
  String get unitFeetShort => 'ft';

  @override
  String get unitMetresShort => 'm';

  @override
  String get unitMphShort => 'mph';

  @override
  String get unitKphShort => 'km/h';

  @override
  String get validationUsernameRequired => 'Pick a username';

  @override
  String get validationUsernameTooShort => 'Use at least 3 characters';

  @override
  String get validationUsernameTooLong => 'Use 30 characters or fewer';

  @override
  String get errorUsernameTaken => 'That username is unavailable';

  @override
  String get validationFirstNameRequired => 'Enter your first name';

  @override
  String get validationLastNameRequired => 'Enter your last name';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get gpsSourceTitle => 'GPS';

  @override
  String get gpsSourceNoDeviceTitle => 'No GPS device paired';

  @override
  String get gpsSourceNoDeviceBody => 'Pair one to improve GPS accuracy.';

  @override
  String get gpsSourcePairAction => 'Pair a GPS device';

  @override
  String get gpsSourceDevice => 'GPS device';

  @override
  String get gpsSourcePhoneRate => '1 Hz';

  @override
  String get gpsSourceRaceBoxRate => '25 Hz';

  @override
  String get gpsSourceDragyRate => '10 Hz';

  @override
  String gpsSourceInUse(String rate) {
    return '$rate · In use';
  }

  @override
  String gpsSourceUse(String name) {
    return 'Use $name';
  }

  @override
  String get gpsStatusAcquiring => 'Acquiring';

  @override
  String get gpsStatusWeakFix => 'Weak fix';

  @override
  String get gpsStatusNotConnected => 'Not connected';

  @override
  String get gpsAccuracyLabel => 'Accuracy';

  @override
  String get gpsSatellitesLabel => 'Satellites';

  @override
  String get gpsFixLabel => 'Fix';

  @override
  String get gpsFixThreeD => '3D';

  @override
  String get gpsFixTwoD => '2D';

  @override
  String get gpsValueUnknown => '—';

  @override
  String gpsSignalSemantics(int lit, int total) {
    return 'Signal $lit of $total';
  }

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeSystem => 'Match system';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsColors => 'Color';

  @override
  String get settingsColorSafe => 'Colorblind-friendly colors';

  @override
  String get settingsColorSafeDetail =>
      'Blue and orange, with extra labels and shapes';

  @override
  String get settingsUnits => 'Units';

  @override
  String get settingsUnitsImperial => 'Imperial · mph, ft, lb';

  @override
  String get settingsUnitsMetric => 'Metric · km/h, cm, kg';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAccountEmailLabel => 'Email';

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String get settingsChangePasswordSentTitle => 'Check your inbox';

  @override
  String settingsChangePasswordSentBody(String email) {
    return 'We sent a link to $email to set a new password.';
  }

  @override
  String get settingsDeleteAccount => 'Delete account';

  @override
  String get settingsDeleteAccountSheetTitle => 'Delete your account?';

  @override
  String get settingsDeleteAccountSheetBody =>
      'Your account, sessions and tracks are deleted, and you can’t get them back.';

  @override
  String get settingsDeleteAccountConfirm => 'Delete account';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAboutLegalNotice => 'Legal Notice';

  @override
  String get settingsAboutTermsOfService => 'Terms of Service';

  @override
  String get settingsAboutPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsAboutCaliforniaPrivacyNotice =>
      'California Privacy Notice';

  @override
  String get settingsAboutShareLog => 'Share App Log';

  @override
  String get settingsAboutLinkFailed => 'Couldn\'t open that link.';

  @override
  String settingsAboutVersionLabel(String version, String buildNumber) {
    return 'Version $version ($buildNumber)';
  }

  @override
  String get devicesStatusConnected => 'Connected';

  @override
  String get devicesStatusConnecting => 'Connecting';

  @override
  String get devicesBatteryLabel => 'Battery';

  @override
  String devicesBatteryPercent(int percent) {
    return '$percent%';
  }

  @override
  String get devicesRemoveSheetTitle => 'Remove this device?';

  @override
  String devicesRemoveSheetBody(String name) {
    return '$name will be unpaired from your account.';
  }

  @override
  String get devicesRemoveConfirm => 'Remove';

  @override
  String get devicesBrandRaceBox => 'RaceBox';

  @override
  String get devicesBrandRaceBoxModels => 'Mini, Mini S, Micro';

  @override
  String get devicesBrandDragy => 'Dragy';

  @override
  String get devicesBrandDragyModels => 'Pro, DRG70';

  @override
  String get devicesTypeAdapter => 'OBD-II adapter';

  @override
  String get devicesTypeUnknown => 'Unsupported device';

  @override
  String get devicesConnectAction => 'Connect';

  @override
  String get devicesDisconnectAction => 'Disconnect';

  @override
  String devicesPairAction(String name) {
    return 'Pair $name';
  }

  @override
  String get devicesInfoAction => 'Device info';

  @override
  String get devicesRemoveAction => 'Remove device';

  @override
  String get devicesInfoTitle => 'Device Info';

  @override
  String get devicesNameLabel => 'Name';

  @override
  String get devicesSerialNumberLabel => 'Serial number';

  @override
  String get devicesModelLabel => 'Model';

  @override
  String get devicesFirmwareLabel => 'Firmware revision';

  @override
  String get devicesHardwareLabel => 'Hardware revision';

  @override
  String get devicesManufacturerLabel => 'Manufacturer';

  @override
  String get devicesValuePlaceholder => '--';

  @override
  String get bluetoothOffSheetTitle => 'Bluetooth is off';

  @override
  String get bluetoothOffSheetBody =>
      'Turn on Bluetooth on your phone, then try again.';

  @override
  String get bluetoothAccessSheetTitle => 'Bluetooth access is off';

  @override
  String get bluetoothAccessSheetBody => 'Let Orion use Bluetooth in Settings.';

  @override
  String get bluetoothUnsupportedSheetTitle => 'No Bluetooth here';

  @override
  String get bluetoothSettingsAction => 'Open settings';

  @override
  String get pairingGpsTitle => 'Add GPS device';

  @override
  String get pairingShowAllHint =>
      'Don’t see your adapter? Some use an unrelated Bluetooth name.';

  @override
  String get pairingShowAllAction => 'Show all devices';

  @override
  String pairingNotAnAdapter(String name) {
    return '$name didn’t answer as an OBD-II adapter.';
  }

  @override
  String pairingAdapterButton(String name) {
    return '$name isn’t paired with this phone yet. Hold its button for 3 seconds until the green light flashes quickly, then tap it again and accept the pairing request.';
  }

  @override
  String get pairingScanningLabel => 'Scanning…';

  @override
  String get pairingScanDoneLabel => 'Scan finished';

  @override
  String get pairingRescanAction => 'Scan again';

  @override
  String get pairingSearchingTitle => 'Looking for devices';

  @override
  String get pairingSearchingBody =>
      'Keep the device powered on and within a few meters.';

  @override
  String get pairingNoDevicesTitle => 'No devices found';

  @override
  String get pairingNoDevicesBody =>
      'Check if the device is powered on and nearby, then scan again.';

  @override
  String pairingConnectingLabel(String name) {
    return 'Connecting to $name…';
  }

  @override
  String get pairingTypeAlreadyPaired =>
      'You already have one of these paired. Remove it first.';

  @override
  String pairingSignalLabel(int rssi) {
    return '$rssi dBm';
  }

  @override
  String get obdTitle => 'OBD-II';

  @override
  String get obdChannelsTitle => 'Engine channels';

  @override
  String get obdNoAdapterBody =>
      'Pair an OBD-II adapter to log engine data alongside your laps.';

  @override
  String get obdAdapterNotPaired => 'No adapter paired';

  @override
  String get obdAdapterNotConnected => 'Not connected';

  @override
  String obdChannelsOnValue(int on, int total) {
    return '$on/$total';
  }

  @override
  String obdChannelReading(String value, String unit) {
    return '$value $unit';
  }

  @override
  String obdChannelEdit(String channel) {
    return 'Edit $channel';
  }

  @override
  String get obdChannelsStandard => 'Standard';

  @override
  String get obdChannelsCustom => 'Custom';

  @override
  String get obdChannelsAdd => 'Add a channel';

  @override
  String get obdChannelsEmptyBody =>
      'Pick at least one channel and your next session will log it alongside your laps.';

  @override
  String get obdChannelsRetired => 'No answer';

  @override
  String get obdChannelsSkipped => 'Adapter too slow';

  @override
  String obdChannelDetail(String request, String unit) {
    return '$request · $unit';
  }

  @override
  String get obdChannelName => 'Name';

  @override
  String get obdChannelNameHint => 'Boost (psi)';

  @override
  String get obdChannelNameHelp =>
      'This becomes the column heading in an exported file.';

  @override
  String get obdChannelUnit => 'Unit';

  @override
  String get obdChannelMode => 'Mode';

  @override
  String get obdChannelPid => 'PID';

  @override
  String get obdChannelPidHint => '1E1C';

  @override
  String get obdChannelBytes => 'Bytes';

  @override
  String get obdChannelSigned => 'Signed';

  @override
  String get obdChannelScale => 'Scale';

  @override
  String get obdChannelOffset => 'Offset';

  @override
  String get obdChannelHeader => 'ECU header';

  @override
  String get obdChannelHeaderHint => '7E0, optional';

  @override
  String get obdChannelFormulaHelp => 'Value = raw × scale + offset.';

  @override
  String get obdChannelSave => 'Save channel';

  @override
  String get obdChannelDelete => 'Delete channel';

  @override
  String get obdChannelDeleteTitle => 'Delete this channel?';

  @override
  String obdChannelDeleteBody(String channel) {
    return '$channel\nThis can\'t be undone.';
  }

  @override
  String get obdChannelInvalidName => 'Give the channel a name.';

  @override
  String get obdChannelInvalidPid =>
      'A PID is whole bytes of hex, like 0C or 1E1C.';

  @override
  String get obdChannelInvalidNumber => 'That is not a number.';

  @override
  String get obdChannelDuplicateName => 'A channel already uses that name.';

  @override
  String stopwatchDebugDistance(String metres) {
    return '$metres m to line';
  }

  @override
  String stopwatchDebugCounts(int crossings, int lap) {
    return '$crossings crossings · lap $lap';
  }

  @override
  String stopwatchDebugFix(String speed, String accuracy) {
    return '$speed mph · ±$accuracy m';
  }

  @override
  String stopwatchDebugLastCrossing(String time) {
    return 'last crossing $time';
  }

  @override
  String stopwatchDebugStride(String metres, String seconds) {
    return '$metres m every $seconds s';
  }

  @override
  String stopwatchDebugCrossedAt(String latitude, String longitude) {
    return 'at $latitude, $longitude';
  }

  @override
  String get stopwatchDebugAwaitingFix => 'waiting for the first fix';

  @override
  String get stopwatchDebugCrossed => 'CROSSED';

  @override
  String get stopwatchDebugFirstFix => 'first fix — no segment yet';

  @override
  String get stopwatchDebugOutOfOrder => 'fix out of order';

  @override
  String get stopwatchDebugInaccurate => 'fix too inaccurate to judge';

  @override
  String get stopwatchDebugTooSlow => 'below the minimum speed';

  @override
  String get stopwatchDebugNoIntersection => 'not across the line';

  @override
  String get stopwatchDebugTooSoon => 'too soon after the last crossing';

  @override
  String get stopwatchDebugWrongWay => 'crossed the wrong way';

  @override
  String get scorePace => 'Pace';

  @override
  String get scoreConsistency => 'Consistency';

  @override
  String get scoreControl => 'Control';

  @override
  String get scoreExecution => 'Execution';

  @override
  String get scoreImprovement => 'Improvement';

  @override
  String get scoreOverall => 'Overall';

  @override
  String get scoreUnavailable => 'Not scored';

  @override
  String get scoreLowConfidence => 'Low confidence';

  @override
  String get scoreReasonNoLaps => 'Not applicable to a free drive';

  @override
  String get scoreReasonInsufficientLaps => 'Not enough clean laps';

  @override
  String get scoreReasonInsufficientSamples => 'Not enough telemetry';

  @override
  String get scoreReasonNoSegments => 'This layout has no sectors to compare';

  @override
  String get scoreReasonNoReference => 'No personal best here yet';

  @override
  String get scoreReasonNoGripEnvelope => 'Not enough cornering data';

  @override
  String get scoreReasonLowConfidence => 'Not enough data for an overall score';

  @override
  String get scoreReasonNoSubscores => 'Not enough data to score this session';

  @override
  String get scoreReasonUnknown => 'Not enough data for this one';

  @override
  String get freeDriveDistance => 'Distance';

  @override
  String get freeDriveDuration => 'Duration';

  @override
  String get freeDriveRecentre => 'Back to the car';

  @override
  String get freeDriveReplay => 'Replay drive';

  @override
  String get freeDriveReplayTitle => 'Replay';

  @override
  String get freeDriveReplayTime => 'Time of day';

  @override
  String get freeDriveReplayElapsed => 'Time into the drive';

  @override
  String get freeDriveReplayTimelineLabel => 'Drive timeline';

  @override
  String get freeDriveReplayEmptyTitle => 'Nothing to replay';

  @override
  String get freeDriveReplayEmptyBody =>
      'This drive has no recorded position data.';

  @override
  String get freeDriveDriven => 'driven';

  @override
  String freeDriveTimeRange(String start, String end) {
    return '$start to $end';
  }

  @override
  String get unitMilesShort => 'mi';

  @override
  String get unitKilometresShort => 'km';

  @override
  String get lapQualityClean => 'Clean';

  @override
  String get lapQualityOut => 'Out lap';

  @override
  String get lapQualityIn => 'In lap';

  @override
  String get lapQualityTraffic => 'Traffic';

  @override
  String get lapQualityIncident => 'Incident';

  @override
  String get lapQualityInvalid => 'Invalid';

  @override
  String get lapQualityUnclassified => 'Unjudged';

  @override
  String lapQualitySheetTitle(int number) {
    return 'Lap $number';
  }

  @override
  String get lapQualityCleanBody => 'A normal lap. Comparisons use these.';

  @override
  String get lapQualityOutBody => 'Started from rest.';

  @override
  String get lapQualityInBody => 'Never crossed the finish line.';

  @override
  String get lapQualityTrafficBody =>
      'Slowed by something other than your driving.';

  @override
  String get lapQualityIncidentBody => 'A spin or an off.';

  @override
  String get lapQualityInvalidBody => 'The data on this lap can\'t be trusted.';

  @override
  String get lapQualityUnclassifiedBody => 'Not judged yet.';

  @override
  String get lapInvalidTooFewSamples =>
      'Too few GPS points were recorded on this lap.';

  @override
  String get lapInvalidPoorGpsAccuracy =>
      'GPS accuracy was too poor on this lap.';

  @override
  String get lapInvalidLowSampleRate =>
      'The recording had gaps too long to trust.';

  @override
  String get lapInvalidShortDistance =>
      'It covered too little distance to be a full lap.';

  @override
  String get lapInvalidGpsLostAtLine =>
      'GPS dropped out at the start line, so the time is uncertain.';

  @override
  String get analysisNoRacingLine =>
      'Lap comparison isn\'t available at this track yet. This layout has no racing line, so two laps can\'t be lined up against each other.';

  @override
  String get analysisInvalidComparison =>
      'Those two laps can\'t be compared. They don\'t cover the same stretch of track.';

  @override
  String get analysisNoCleanLaps => 'Not enough clean laps to compare.';

  @override
  String get analysisNotAvailableHere =>
      'This analysis isn\'t available on the server yet.';

  @override
  String cornerGForce(String value) {
    return '${value}g';
  }

  @override
  String get segmentsEmptyBody =>
      'No splits or corners recorded for this layout.';

  @override
  String ggDirection(String direction) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'power': 'Accelerating',
      'powerLeft': 'Accelerating + left',
      'powerRight': 'Accelerating + right',
      'brake': 'Braking',
      'brakeLeft': 'Braking + left',
      'brakeRight': 'Braking + right',
      'left': 'Left',
      'other': 'Right',
    });
    return '$_temp0';
  }

  @override
  String get ggNoteUnaligned =>
      'We couldn\'t tell which way your device was facing, so directions aren\'t labeled.';

  @override
  String get sessionsEmptyAction => 'Start timing';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get sessionsFilterSemantic => 'Filter sessions';

  @override
  String get summaryAvgSpeed => 'Avg speed';

  @override
  String get summaryDriverScore => 'Driver score';

  @override
  String get summaryBestLapTitle => 'Best lap';

  @override
  String summaryBestLapOnLap(int number) {
    return 'Best lap · Lap $number';
  }

  @override
  String summaryReplayLap(int number) {
    return 'Replay lap $number';
  }

  @override
  String get summaryVsPreviousBest => 'vs previous best';

  @override
  String get summaryFirstTimeHere => 'First time here';

  @override
  String get summaryFirstTimeInCar => 'First time in this car';

  @override
  String get summaryTimeToBeat => 'Now your time to beat';

  @override
  String get summaryLaps => 'Laps';

  @override
  String get summaryLapAxis => 'Lap';

  @override
  String get summaryLapsChartLabel => 'Lap times by lap. Higher is quicker.';

  @override
  String get summaryTimeLost => 'Time lost';

  @override
  String summaryVsBestSectors(int number) {
    return 'Lap $number vs best sectors';
  }

  @override
  String summaryGForce(String value) {
    return '$value g';
  }

  @override
  String get summaryHeading => 'Summary';

  @override
  String summaryOnLap(int number) {
    return 'On lap $number';
  }

  @override
  String get summaryOnOutLap => 'On the out lap';

  @override
  String get summaryTopSpeedMapLabel => 'Where top speed was reached';

  @override
  String get summaryMaxG => 'Max G';

  @override
  String get summaryLateral => 'Lat';

  @override
  String get summaryLongitudinal => 'Long';

  @override
  String freeDriveSpeedIn(String unit) {
    return 'Speed, $unit';
  }

  @override
  String get freeDriveSpeedChartLabel => 'Speed over the drive';

  @override
  String get summaryMoreOptions => 'More options';

  @override
  String get summaryShare => 'Share';

  @override
  String get summaryExport => 'Export';

  @override
  String get summaryDelete => 'Delete';

  @override
  String get shareSheetLabel => 'Share';

  @override
  String get sharePictureTall => 'Tall picture';

  @override
  String get sharePictureSquare => 'Square picture';

  @override
  String get shareBackgroundDark => 'Dark background';

  @override
  String get shareBackgroundBlue => 'Blue background';

  @override
  String get shareBackgroundLight => 'Light background';

  @override
  String get shareRouteTrimmed =>
      'The start and end of your route are left off.';

  @override
  String get shareRouteTooShort => 'This drive is too short to show its route.';

  @override
  String get shareFailed => 'Couldn\'t share this picture.';

  @override
  String get shareAppMessages => 'Messages';

  @override
  String get shareAppInstagram => 'Instagram';

  @override
  String get shareAppWhatsapp => 'WhatsApp';

  @override
  String get shareAppSnapchat => 'Snapchat';

  @override
  String get shareAppFacebook => 'Facebook';

  @override
  String get shareAppX => 'X';

  @override
  String get shareMore => 'More';

  @override
  String get shareVsPreviousBest => 'vs previous best';

  @override
  String shareLapTitle(String time, String track) {
    return '$time at $track';
  }

  @override
  String shareDriveTitle(String distance) {
    return '$distance drive';
  }

  @override
  String get scoreBandExcellent => 'Excellent';

  @override
  String get scoreBandGood => 'Good';

  @override
  String get scoreBandFair => 'Fair';

  @override
  String get scoreBandNeedsWork => 'Needs work';

  @override
  String scoreHeadlineNewBest(String strength) {
    return 'New best, $strength';
  }

  @override
  String get scoreHeadlineNewBestOnly => 'New best lap';

  @override
  String scoreHeadlineFirstVisit(String strength) {
    return 'First visit, $strength';
  }

  @override
  String get scoreHeadlineFirstVisitOnly => 'First visit done';

  @override
  String get scoreHeadlineNothing => 'Time to find';

  @override
  String get scoreStrengthAllRound => 'strong all round';

  @override
  String get scoreStrengthConsistency => 'consistent laps';

  @override
  String get scoreStrengthConsistencyGreat => 'very consistent';

  @override
  String get scoreStrengthControl => 'good car control';

  @override
  String get scoreStrengthControlGreat => 'great car control';

  @override
  String get scoreStrengthExecution => 'close to the best sectors';

  @override
  String get scoreStrengthExecutionGreat => 'best sectors in one lap';

  @override
  String get scorePacePreviousBest => 'Previous best';

  @override
  String scoreChartLapNumber(int number) {
    return 'Lap $number';
  }

  @override
  String get driverScoreTitle => 'Driver score';

  @override
  String scoreG(String g) {
    return '$g g';
  }

  @override
  String scoreGPeak(String g) {
    return '$g g peak';
  }

  @override
  String get ggPeak => 'Typical peak, all directions';

  @override
  String get ggPeakUnaligned => 'Typical peak, this direction';

  @override
  String ggPeakDirection(String direction) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'power': 'Typical peak, accelerating',
      'powerLeft': 'Typical peak, accelerating left',
      'powerRight': 'Typical peak, accelerating right',
      'brake': 'Typical peak, braking',
      'brakeLeft': 'Typical peak, braking left',
      'brakeRight': 'Typical peak, braking right',
      'left': 'Typical peak, turning left',
      'other': 'Typical peak, turning right',
    });
    return '$_temp0';
  }

  @override
  String ggPeakOverall(String peak) {
    return '$peak g overall';
  }

  @override
  String get scoreSecondsUnit => 's';

  @override
  String get scorePaceVsPrevious => 'vs previous best';

  @override
  String get scorePaceVsEstimate => 'vs estimated best';

  @override
  String scorePaceSince(String date) {
    return 'Since $date';
  }

  @override
  String scorePaceSessionsOn(String date) {
    return 'Sessions on $date';
  }

  @override
  String get scoreLapTimes => 'Lap times';

  @override
  String get scoreAverage => 'Average';

  @override
  String get scoreSpread => 'Spread';

  @override
  String get scoreBySector => 'By sector';

  @override
  String scoreSector(int number) {
    return 'Sector $number';
  }

  @override
  String scoreSectorShort(int number) {
    return 'S$number';
  }

  @override
  String scoreTurnShort(int number) {
    return 'T$number';
  }

  @override
  String scoreSectorGraph(String sector) {
    return '$sector, every lap';
  }

  @override
  String get scoreSectorLosses => 'Time lost in each sector';

  @override
  String get scoreSectorRange => 'Sector range';

  @override
  String get scoreCornerSpeed => 'Corner speed';

  @override
  String get scoreCornerSpeedGap => 'Lap-to-lap gap';

  @override
  String scoreFirstLaps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'First $count laps',
      one: 'First lap',
    );
    return '$_temp0';
  }

  @override
  String scoreLastLaps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last $count laps',
      one: 'Last lap',
    );
    return '$_temp0';
  }

  @override
  String scorePerLap(String change) {
    return '${change}s a lap';
  }

  @override
  String get scoreLoadBraking => 'Braking';

  @override
  String get scoreLoadCornering => 'Cornering';

  @override
  String get scoreLoadAccelerating => 'Accelerating';

  @override
  String scoreShareOfLap(int percent) {
    return '$percent% of lap';
  }

  @override
  String get scoreZoneLap => 'Lap';

  @override
  String get scoreBest => 'Best';

  @override
  String get scoreBestLap => 'Best lap';

  @override
  String get scoreBestSectors => 'Best sectors';

  @override
  String get scoreOptimalLap => 'Optimal lap';

  @override
  String scoreSpeedChart(int lap) {
    return 'Speed on lap $lap and on the best sectors';
  }

  @override
  String get scoreNoLaps => 'Not enough clean laps to chart.';

  @override
  String get scorePaceChart => 'Best lap by day';

  @override
  String get scorePaceChartBySession => 'Best lap by session';

  @override
  String scoreSignedSeconds(String delta) {
    return '${delta}s';
  }

  @override
  String get scoreGgAccel => 'Accelerate';

  @override
  String get scoreGgBrake => 'Brake';

  @override
  String get scoreGgLeft => 'Left';

  @override
  String get scoreGgRight => 'Right';

  @override
  String scoreGgDiagramLabel(String g) {
    return 'Grip used in each direction, peak ${g}g';
  }

  @override
  String get scoreGgDiagramLabelNoPeak => 'Grip used in each direction';

  @override
  String get scoreControlGrip => 'Grip used';

  @override
  String get scoreControlSmoothness => 'Smoothness';

  @override
  String scoreDrilldownOpen(String score, String value) {
    return '$score, $value. Open details';
  }

  @override
  String lapsSplitsSegment(int number) {
    return 'S$number';
  }

  @override
  String lapsSplitsPair(int first, int last) {
    return 'S$first and S$last together';
  }

  @override
  String lapsSplitsRun(int first, int last) {
    return 'S$first to S$last together';
  }

  @override
  String get lapsSplitsTogetherNote =>
      '“Together” means the GPS cut out where one sector ends and the next begins, so only their combined time is known.';

  @override
  String get lapPlay => 'Play lap';

  @override
  String get timeLostTitle => 'Time lost';

  @override
  String timeLostLap(int number) {
    return 'Lap $number lost';
  }

  @override
  String timeLostLapGained(int number) {
    return 'Lap $number gained';
  }

  @override
  String timeLostSeconds(String seconds) {
    return '${seconds}s';
  }

  @override
  String timeLostOptimal(String time) {
    return 'Optimal $time';
  }

  @override
  String timeLostSectorBest(String time, String best, int number) {
    return '$time, best is $best on lap $number';
  }

  @override
  String timeLostSectorIsBest(String time) {
    return '$time, the best';
  }

  @override
  String timeLostSectorMissing(String best, int number) {
    return 'Not timed, best is $best on lap $number';
  }

  @override
  String timeLostSectorPair(int first, int last) {
    return 'Sectors $first and $last together';
  }

  @override
  String timeLostSectorRun(int first, int last) {
    return 'Sectors $first to $last together';
  }

  @override
  String timeLostSectorsBest(String time, String best) {
    return '$time, best times add up to $best';
  }

  @override
  String timeLostSectorsMissing(String best) {
    return 'Not timed, best times add up to $best';
  }

  @override
  String get timeLostPerLap => 'Time lost per lap';

  @override
  String get timeLostAlongLap => 'Time lost along the lap';

  @override
  String get timeLostPerTurn => 'Time lost per turn';

  @override
  String get timeLostBest => 'Best';

  @override
  String timeLostChart(int number) {
    return 'Time lost along lap $number';
  }

  @override
  String get timeLostEmptyTitle => 'No sectors to compare';

  @override
  String get timeLostEmptyBody =>
      'This needs a layout with sectors and a clean lap through each one.';

  @override
  String get turnsTitle => 'Turns';

  @override
  String get turnsNeedGpsDevice => 'Timing a single turn needs a GPS device.';

  @override
  String get turnsVsQuickest => 'vs the quickest';

  @override
  String get turnsUsual => 'Usual';

  @override
  String get turnsQuickest => 'Quickest';

  @override
  String get turnsGoingIn => 'Going in';

  @override
  String get turnsMiddle => 'Middle';

  @override
  String get turnsComingOut => 'Coming out';

  @override
  String get turnsSpeedGraph => 'Speed through the turn, usual and quickest';

  @override
  String turnsQuickestDid(String gain) {
    return 'The quickest pass $gain.';
  }

  @override
  String turnsQuickestDidBoth(String first, String second) {
    return 'The quickest pass $first and $second.';
  }

  @override
  String turnsFasterIn(String speed) {
    return 'came in $speed faster';
  }

  @override
  String turnsBrakesLater(String distance) {
    return 'braked $distance later';
  }

  @override
  String turnsBrakesEarlier(String distance) {
    return 'braked $distance earlier';
  }

  @override
  String turnsFasterMiddle(String speed) {
    return 'carried $speed more through the middle';
  }

  @override
  String turnsSoonerOnPower(String distance) {
    return 'picked up speed $distance sooner';
  }

  @override
  String turnsFasterOut(String speed) {
    return 'left $speed faster';
  }

  @override
  String get turnsSeeLine => 'See the line';

  @override
  String get turnsMap => 'Track map';

  @override
  String get turnsEmptyTitle => 'No turns to compare';

  @override
  String get turnsEmptyBody =>
      'This needs a layout with turns, at least three clean laps, and a faster GPS than the phone’s.';

  @override
  String get lapTimesColumnLap => 'Lap';

  @override
  String tracksConfigCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count layouts',
      one: '1 layout',
    );
    return '$_temp0';
  }

  @override
  String tracksDistanceAway(String distance) {
    return '$distance away';
  }

  @override
  String get timerTitle => 'Timer';

  @override
  String get lapTimesLegendBest => 'Best';

  @override
  String get settingsAppearanceSubtitle => 'Theme and units';

  @override
  String get settingsAccountSubtitle => 'Email, password and sign-out';

  @override
  String get settingsAboutSubtitle => 'Version and legal';

  @override
  String get settingsCircuit => 'Driving';

  @override
  String get settingsCircuitSubtitle => 'Ending when you park';

  @override
  String get settingsEndWhenParked => 'End when parked';

  @override
  String get settingsEndWhenParkedDetail =>
      'Ends the session when you\'ve stopped driving.';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get settingsPrivacySubtitle =>
      'Who can see your profile, and app reports';

  @override
  String get settingsShareUsage => 'Share usage and crash reports';

  @override
  String get settingsShareUsageDetail =>
      'How you use the app, and a report when it fails. They carry your account ID, but not your name or email.';

  @override
  String get usageConsentTitle => 'Help improve Orion?';

  @override
  String get usageConsentBody =>
      'Share how you use the app, and a report when it fails. They carry your account ID, but not your name or email. You can change this in Settings.';

  @override
  String get usageConsentAllow => 'Allow';

  @override
  String get usageConsentDecline => 'No thanks';

  @override
  String get reportProblemTitle => 'Report a problem';

  @override
  String get reportProblemSubtitle => 'Tell us what went wrong';

  @override
  String get reportProblemNoteLabel => 'What went wrong?';

  @override
  String get reportProblemNoteHint => 'What you were doing, and what happened';

  @override
  String get reportProblemNoteRequired => 'Tell us what went wrong first.';

  @override
  String get reportProblemLogDetail =>
      'Your note goes to us with the app’s log. That holds what the app did recently, data from your car, which can include its VIN, and the places where you crossed a timing line.';

  @override
  String get reportProblemSend => 'Send report';

  @override
  String get reportProblemSent => 'Thanks. We have your report.';

  @override
  String get settingsUnitsImperialName => 'Imperial';

  @override
  String get settingsUnitsImperialDetail => 'mph, ft, lb';

  @override
  String get settingsUnitsMetricName => 'Metric';

  @override
  String get settingsUnitsMetricDetail => 'km/h, cm, kg';

  @override
  String get stopwatchFaster => 'Faster';

  @override
  String get stopwatchSlower => 'Slower';

  @override
  String get stopwatchGapToSessionBest => 'Gap to best lap';

  @override
  String get stopwatchGapToBest => 'Gap to personal best';

  @override
  String get stopwatchBestLap => 'Best lap';

  @override
  String get stopwatchPredictedLap => 'Predicted';

  @override
  String get stopwatchSessionClock => 'Session';

  @override
  String get stopwatchEndSession => 'End session';

  @override
  String get stopwatchOutLapTitle => 'Out lap';

  @override
  String get stopwatchOutLapHint => 'Cross the line to start timing';

  @override
  String get stopwatchWaitingForGps => 'Waiting for GPS…';

  @override
  String get stopwatchGpsSignalLost => 'GPS signal lost';

  @override
  String get stopwatchGpsAcquiringLong => 'Acquiring GPS…';

  @override
  String get sessionSavedTitle => 'Session saved';

  @override
  String get sessionSavedAutoEnded => 'Ended when you left the track.';

  @override
  String get sessionSavedNoLaps =>
      'You didn\'t cross the start line. Saved as a free drive.';

  @override
  String get sessionSavedParked => 'Ended after you parked.';

  @override
  String get sessionSavedBestLap => 'best lap';

  @override
  String get sessionSavedUploading => 'Uploading…';

  @override
  String sessionSavedUploadingPercent(int percent) {
    return 'Uploading $percent%';
  }

  @override
  String get sessionSavedUploadFinishing => 'Finishing upload…';

  @override
  String get sessionSavedUploadingBody =>
      'You can leave this screen. If you close Orion, it uploads next time you open it.';

  @override
  String get sessionSavedUploaded => 'Uploaded';

  @override
  String get sessionSavedSyncingBody => 'Loading your summary…';

  @override
  String get sessionSavedWaitingBody =>
      'You can leave this screen. Orion keeps trying while it\'s open, and when you next open it.';

  @override
  String get sessionSavedViewSummary => 'View summary';

  @override
  String get trackLockedFailure =>
      'Sessions have been recorded on this layout, so it can\'t be changed. Copy it and edit the copy instead.';

  @override
  String wizardStepOf(int step, int count) {
    return '$step of $count';
  }

  @override
  String get wizardBack => 'Back';

  @override
  String get wizardNext => 'Next';

  @override
  String get wizardBasicsTitle => 'New track';

  @override
  String get wizardBasicsSubtitle => 'Name it and tell us what runs there.';

  @override
  String get wizardLayoutBasicsTitle => 'New layout';

  @override
  String get wizardLayoutBasicsSubtitle => 'Name it and say how a lap runs.';

  @override
  String get wizardTrackName => 'Track name';

  @override
  String get wizardLayoutName => 'Layout name';

  @override
  String get wizardLayoutNameHint => 'Main';

  @override
  String get wizardShape => 'Shape';

  @override
  String get wizardShapeCircuit => 'Circuit';

  @override
  String get wizardShapeCircuitDetail => 'Start and finish at the same line';

  @override
  String get wizardShapeRoad => 'Point to point';

  @override
  String get wizardShapeRoadDetail => 'Hill climbs and sprints';

  @override
  String get wizardOutlineTitle => 'Trace the outline';

  @override
  String get wizardOutlineSubtitle =>
      'This is the shape every lap is timed against.';

  @override
  String get wizardDriveOption => 'Drive a lap';

  @override
  String get wizardDriveBadge => 'Most accurate';

  @override
  String get wizardDriveOptionBody =>
      'Do one steady lap at the track. Your phone traces the outline as you go.';

  @override
  String get wizardDrawOption => 'Draw on the map';

  @override
  String get wizardDrawOptionBody =>
      'Tap along the circuit to trace it. Good for planning before you get there.';

  @override
  String get wizardDriveTitle => 'Drive a lap';

  @override
  String get wizardDriveSubtitle =>
      'Keep a steady pace and stay on your usual line.';

  @override
  String get wizardDriveTracing => 'Tracing…';

  @override
  String get wizardDriveWaiting => 'Waiting for GPS…';

  @override
  String get wizardDriveHint =>
      'It finishes on its own when you get back to where you started.';

  @override
  String get wizardDriveHintRoad =>
      'Drive from the start to the finish, then stop.';

  @override
  String get wizardDriveStop => 'Stop and use this';

  @override
  String get wizardDrawTitle => 'Draw on the map';

  @override
  String get wizardDrawSubtitle => 'Pinch to zoom in on the circuit first.';

  @override
  String get wizardDrawUndo => 'Undo';

  @override
  String get wizardDrawClose => 'Close the loop';

  @override
  String get wizardDrawHint =>
      'Tap along the middle of the track. The line smooths itself between points.';

  @override
  String get wizardStartTitle => 'Start/finish line';

  @override
  String get wizardStartTitleRoad => 'Start and finish';

  @override
  String get wizardStartSubtitle =>
      'Tap the outline where the line is. It snaps across the track for you.';

  @override
  String get wizardPlaceStart => 'Start';

  @override
  String get wizardPlaceFinish => 'Finish';

  @override
  String get wizardDirection => 'Direction';

  @override
  String get wizardReverse => 'Reverse';

  @override
  String get wizardClockwise => 'CW';

  @override
  String get wizardAnticlockwise => 'CCW';

  @override
  String get wizardSectorsTitle => 'Sectors';

  @override
  String get wizardSectorsSubtitle =>
      'Splits divide the lap so you can see where time is won and lost.';

  @override
  String wizardSectorLabel(int number) {
    return 'S$number';
  }

  @override
  String get wizardSectorsClear => 'Clear';

  @override
  String get wizardSectorsHint =>
      'Tap the outline to add a split. Tap a split to remove it. Optional. Skip it and Orion uses equal thirds.';

  @override
  String get wizardReviewTitle => 'Check it over';

  @override
  String get wizardReviewSubtitle =>
      'You can change any of this until you record a session here.';

  @override
  String get wizardReviewLength => 'Length';

  @override
  String get wizardReviewSectors => 'Sectors';

  @override
  String get wizardReviewDirection => 'Direction';

  @override
  String wizardReviewCircuit(String layout) {
    return '$layout · circuit';
  }

  @override
  String wizardReviewRoad(String layout) {
    return '$layout · point to point';
  }

  @override
  String get wizardSaveTrack => 'Save track';

  @override
  String get wizardSaveLayout => 'Save layout';

  @override
  String get wizardTapHere => 'Tap the map to place the line';

  @override
  String get layoutEditTitle => 'Edit layout';

  @override
  String get layoutCopyTitle => 'Copy layout';

  @override
  String get layoutEditName => 'Name';

  @override
  String get layoutEditOutline => 'Outline';

  @override
  String layoutOutlineDriven(String length) {
    return 'Driven · $length';
  }

  @override
  String layoutOutlineDrawn(String length) {
    return 'Drawn · $length';
  }

  @override
  String get layoutOutlineNone => 'Not traced';

  @override
  String get layoutEditStart => 'Start/finish';

  @override
  String get layoutEditSectors => 'Sectors';

  @override
  String get layoutEditNeedsOutline => 'Trace the outline first';

  @override
  String get layoutDelete => 'Delete layout';

  @override
  String get layoutDeleteTitle => 'Delete this layout?';

  @override
  String layoutDeleteBody(String layout, String track) {
    return '$layout will be removed from $track.';
  }

  @override
  String get trackCreatedByYou => 'Created by you';

  @override
  String get trackLayoutLabel => 'Layout';

  @override
  String get trackLayoutEdit => 'Edit';

  @override
  String get trackLayoutLocked => 'Locked';

  @override
  String trackLayoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count layouts',
      one: '1 layout',
    );
    return '$_temp0';
  }

  @override
  String get trackStatLength => 'Length';

  @override
  String get trackStatSectors => 'Sectors';

  @override
  String get trackStatCorners => 'Corners';

  @override
  String get trackStatDirection => 'Direction';

  @override
  String get trackLockedTitle => 'This layout is locked';

  @override
  String trackLockedBody(String layout) {
    return 'You have sessions on $layout, and their lap times were measured against this outline. To change it, make a copy and edit that instead.';
  }

  @override
  String get trackLockedCopy => 'Copy as a new layout';

  @override
  String get trackLockedNotNow => 'Not now';

  @override
  String get trackMenuSemantics => 'More';

  @override
  String get trackMenuEditLayout => 'Edit layout';

  @override
  String get trackMenuAddLayout => 'Add a layout';

  @override
  String get trackMenuEditTrack => 'Track name';

  @override
  String get trackMenuDeleteTrack => 'Delete track';

  @override
  String get trackLayoutPickerTitle => 'Layouts';

  @override
  String get timerLayoutPickerTitle => 'Which layout are you driving?';

  @override
  String get trackEditTrackSubtitle =>
      'Rename it, or change the vehicles it is for.';

  @override
  String explainOpen(String title) {
    return 'About $title';
  }

  @override
  String get explainMeasuresHeading => 'What it measures';

  @override
  String get explainMeasuredHeading => 'How it’s measured';

  @override
  String get explainMeansHeading => 'What it means';

  @override
  String get explainOverallLine => 'How well you drove this session.';

  @override
  String get explainOverallMeasures =>
      'Your driving across the whole session, out of 100. You’re only ever scored against yourself, never against other drivers.';

  @override
  String get explainOverallMeans =>
      'Higher is better. Your lowest score below is the best place to start next time.';

  @override
  String get explainPaceLine =>
      'Your best lap against your best here before this session.';

  @override
  String get explainPaceMeasures =>
      'How quick you were at this layout, compared with yourself.';

  @override
  String get explainPaceMeans =>
      'A high score means you’re finding new speed here. A lower one means you were off your best, which can also be down to traffic, weather or tires.';

  @override
  String get explainConsistencyLine =>
      'How close your laps were to each other.';

  @override
  String get explainConsistencyMeasures =>
      'How well you can repeat the same lap.';

  @override
  String get explainConsistencyMeans =>
      'The closer your laps, the higher the score. The shaded band shows where most of them landed.\n\nThe sectors and turns with the most variation are the ones to practice.';

  @override
  String get explainControlLine =>
      'How much of the car’s grip you used, and how smoothly.';

  @override
  String get explainControlMeasures =>
      'How hard you leaned on the tires in every direction, and how gently you got there.';

  @override
  String get explainControlMeans =>
      'Long petals all the way round mean you use the grip everywhere. Short ones between Brake and the sides mean you rarely brake and turn together. A short Accelerate petal is usually the engine’s limit, not yours.';

  @override
  String get explainControlPeak => 'Typical peak';

  @override
  String get explainControlPeakMeans =>
      'is the hardest you push regularly, in g. At 1 g, you’re pushed as hard as your own weight. Max G is your single hardest moment, so it won’t match.';

  @override
  String get explainExecutionLine =>
      'How close your best lap came to your best sectors put together.';

  @override
  String get explainExecutionMeasures =>
      'How much of your best driving made it into one lap.';

  @override
  String get explainExecutionMeans =>
      'A high score means your best lap was close to your best everywhere. A low one means the speed is there, but spread over different laps.';

  @override
  String get explainImprovementLine =>
      'Whether you got quicker as the session went on.';

  @override
  String get explainImprovementMeasures =>
      'The trend in your lap times over the session.';

  @override
  String get explainImprovementMeans =>
      'A high score means you kept finding time. A low one means your laps got slower, often from worn tires or a tired driver.';

  @override
  String get explainTimeLostLine =>
      'How far each lap was off your best sectors put together.';

  @override
  String get explainTimeLostMeasures =>
      'The time you left on the track on each lap.';

  @override
  String get explainTimeLostMeasured =>
      'Your best time in each sector is added up to make the optimal lap. Time lost is the difference between your lap and that.\n\nThe graph adds it up from the start line to the finish.';

  @override
  String get explainTimeLostMeans =>
      'This is time you’ve already shown you can find. Where the line drops, you were losing time. Where it’s flat, you were matching your best.';

  @override
  String get explainTurnsLine => 'What each turn usually costs you.';

  @override
  String get explainTurnsMeasures =>
      'The gap between your usual time through a turn and your quickest.';

  @override
  String get explainTurnsMeasured =>
      'Each turn is timed on every clean lap, including the run in and the run out.';

  @override
  String get explainTurnsMeans =>
      'The tallest bar is where you have the most to gain. The graph shows whether you lose it going in, in the middle, or coming out.';

  @override
  String get menuShared => 'Shared with you';

  @override
  String menuRequestsSemantic(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count follow requests waiting',
      one: '1 follow request waiting',
    );
    return '$_temp0';
  }

  @override
  String get driversFindTitle => 'Find drivers';

  @override
  String get driversSearchHint => 'Username';

  @override
  String get driversSearchClear => 'Clear the username';

  @override
  String get driversSearchIntroTitle => 'Look up a driver';

  @override
  String get driversSearchIntroBody =>
      'Type a username. A private profile only shows up when you type all of it.';

  @override
  String get driversSearchNoneTitle => 'No driver found';

  @override
  String get driversSearchNoneBody =>
      'Check the spelling. A private profile only shows up when you type the whole username.';

  @override
  String driverUsername(String username) {
    return '@$username';
  }

  @override
  String get driverFollow => 'Follow';

  @override
  String get driverFollowBack => 'Follow back';

  @override
  String get driverRequested => 'Requested';

  @override
  String get driverFollowing => 'Following';

  @override
  String get driverAccept => 'Accept';

  @override
  String get driverDecline => 'Decline';

  @override
  String get driverRemove => 'Remove';

  @override
  String get driverUnblock => 'Unblock';

  @override
  String driverUnfollowTitle(String name) {
    return 'Unfollow $name?';
  }

  @override
  String get driverUnfollowBody =>
      'Their profile is private, so you\'ll have to ask to follow them again.';

  @override
  String get driverUnfollow => 'Unfollow';

  @override
  String get driverRemoveFollower => 'Remove from followers';

  @override
  String driverRemoveFollowerTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get driverRemoveFollowerBody =>
      'They won\'t be told. If your profile is private, they\'ll stop seeing your sessions.';

  @override
  String get driverBlock => 'Block';

  @override
  String driverBlockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get driverBlockBody =>
      'You won\'t see each other\'s profiles or sessions. They won\'t be told.';

  @override
  String get driverReport => 'Report';

  @override
  String driverReportNote(String username) {
    return 'About @$username: ';
  }

  @override
  String get driverMenu => 'More options';

  @override
  String driverAskedToFollow(String name) {
    return '$name asked to follow you';
  }

  @override
  String get driverLockedTitle => 'This profile is private';

  @override
  String driverLockedBody(String name) {
    return 'Follow $name to see their sessions. They have to accept first.';
  }

  @override
  String driverLockedRequestedBody(String name) {
    return 'Waiting for $name to accept your request.';
  }

  @override
  String get driverGoneTitle => 'This driver isn\'t available';

  @override
  String get driverGoneBody => 'They may have deleted their account.';

  @override
  String get driverNoSessionsTitle => 'No sessions to see';

  @override
  String driverNoSessionsBody(String name) {
    return 'Sessions $name shares show up here.';
  }

  @override
  String get driverSessionsSection => 'Sessions';

  @override
  String profileFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'followers',
      one: 'follower',
    );
    return '$_temp0';
  }

  @override
  String get profileFollowing => 'following';

  @override
  String profileRequests(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count follow requests',
      one: '1 follow request',
    );
    return '$_temp0';
  }

  @override
  String get profileRequestsBody => 'Accept or decline';

  @override
  String get profileIsPrivate => 'Private profile';

  @override
  String get profileIsPublic => 'Public profile';

  @override
  String get followersTitle => 'Followers';

  @override
  String get followersEmptyTitle => 'No followers yet';

  @override
  String get followersEmptyBody =>
      'Followers see your profile, and every session you haven\'t made private.';

  @override
  String get followingTitle => 'Following';

  @override
  String get followingEmptyTitle => 'Not following anyone yet';

  @override
  String get followingEmptyBody => 'Follow a driver to see their sessions.';

  @override
  String get requestsTitle => 'Follow requests';

  @override
  String get requestsIntro =>
      'Drivers you accept see your profile, and every session you haven\'t made private.';

  @override
  String get requestsEmptyTitle => 'No requests waiting';

  @override
  String get requestsEmptyBody => 'Drivers who ask to follow you show up here.';

  @override
  String get blockedTitle => 'Blocked drivers';

  @override
  String get blockedEmptyTitle => 'No one is blocked';

  @override
  String get blockedEmptyBody =>
      'A driver you block can\'t find you, follow you or open your sessions.';

  @override
  String get sharingNeedsProfileTitle => 'Set up your profile first';

  @override
  String get sharingNeedsProfileBody =>
      'Drivers find each other by username, so you need one too.';

  @override
  String get sharedEmptyTitle => 'Nothing shared yet';

  @override
  String get sharedEmptyBody =>
      'Sessions from drivers you follow show up here, and so does any session shared with you.';

  @override
  String get sharedSessionGoneTitle => 'This session isn\'t available';

  @override
  String get sharedSessionGoneBody =>
      'Its driver may have deleted it, or changed who can see it.';

  @override
  String get sharedSessionRemove => 'Remove from my list';

  @override
  String sharedSessionSeeProfile(String name) {
    return 'See $name\'s profile';
  }

  @override
  String get sharedDriveHiddenEnds =>
      'The roads around the start and end aren\'t shown.';

  @override
  String get accessTitle => 'Who can see this';

  @override
  String get accessFollowers => 'Your followers';

  @override
  String get accessFollowersDetail => 'Drivers you\'ve accepted';

  @override
  String get accessEveryone => 'Anyone on Orion';

  @override
  String get accessEveryoneDetail => 'Your profile is public';

  @override
  String get accessPrivate => 'Only you';

  @override
  String get accessPrivateDetail => 'And drivers you share it with below';

  @override
  String get accessSharedSection => 'Shared with';

  @override
  String get accessAddDriver => 'Share with a driver';

  @override
  String get accessAddDriverTitle => 'Share with';

  @override
  String get accessShare => 'Share';

  @override
  String get accessShared => 'Shared';

  @override
  String get accessDriveNote =>
      'The roads around the start and end are hidden from everyone else.';

  @override
  String get accessReadOnlyNote =>
      'Other drivers can look at a session. They can\'t change it, export it or see your car.';

  @override
  String get settingsProfileVisibility => 'Who can see your profile';

  @override
  String get settingsProfilePrivate => 'Only followers you accept';

  @override
  String get settingsProfilePrivateDetail =>
      'Others see your username, first name and last initial';

  @override
  String get settingsProfilePublic => 'Anyone on Orion';

  @override
  String get settingsProfilePublicDetail =>
      'Anyone can follow you and see your sessions';

  @override
  String get settingsProfileVisibilityNote =>
      'Private sessions stay private either way. Free drives start out private.';

  @override
  String get settingsMakePublicTitle => 'Make your profile public?';

  @override
  String get settingsMakePublicBody =>
      'Anyone on Orion will see your name, your photo and every session you haven\'t made private. Drivers waiting to follow you are accepted.';

  @override
  String get settingsMakePublicConfirm => 'Make it public';

  @override
  String get settingsUsageSection => 'App reports';
}
