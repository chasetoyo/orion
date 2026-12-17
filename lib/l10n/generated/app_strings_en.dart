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
  String get appTagline => 'A pocket race engineer';

  @override
  String get splashStarting => 'Starting up…';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionDone => 'Done';

  @override
  String get actionSave => 'Save';

  @override
  String get actionClose => 'Close';

  @override
  String get actionBack => 'Back';

  @override
  String get authSignInTitle => 'Welcome back';

  @override
  String get authSignInSubtitle => 'Sign in to pick up where you left off.';

  @override
  String get authSignUpTitle => 'Create your account';

  @override
  String get authSignUpSubtitle =>
      'Track days, laps and telemetry. All in one place.';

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
    return 'If an account exists for $email, a reset link is on its way.';
  }

  @override
  String get authSignOutSheetTitle => 'Sign out?';

  @override
  String get authSignOutSheetBody =>
      'Your recorded sessions stay on this device. You\'ll need to sign in again to sync them.';

  @override
  String get authVerifyTitle => 'Confirm your email';

  @override
  String authVerifySubtitle(String email) {
    return 'We sent a link to $email. Open it and you\'ll come straight back here.';
  }

  @override
  String get authVerifyWaiting => 'Waiting for confirmation…';

  @override
  String get authVerifyHint =>
      'Nothing in your inbox? Check spam, or send it again.';

  @override
  String get authVerifyResendAction => 'Send it again';

  @override
  String authVerifyResendCooldown(int seconds) {
    return 'Send it again in ${seconds}s';
  }

  @override
  String get authVerifyResentNotice => 'Sent. It can take a minute to arrive.';

  @override
  String get authVerifyCheckAction => 'I\'ve confirmed it';

  @override
  String get authVerifyNotConfirmedYet =>
      'Not confirmed yet. Open the link, then try again.';

  @override
  String get authVerifyUseAnotherAccount => 'Use a different account';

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
  String get errorTimeout => 'The request took too long. Try again.';

  @override
  String get errorServer => 'The server had a problem. Try again shortly.';

  @override
  String get errorUnauthorized => 'Your session expired. Sign in again.';

  @override
  String get errorNotFound => 'We couldn\'t find what you were looking for.';

  @override
  String get errorUnknown => 'An unexpected error occurred.';

  @override
  String get errorLocationPermission =>
      'Orion needs location access to time your laps.';

  @override
  String get errorStorage =>
      'Couldn\'t save to this device. Free up some space — your session is still being recorded.';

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
  String get menuSettings => 'Settings';

  @override
  String get menuLeaderboard => 'Leaderboard';

  @override
  String get menuAbout => 'About';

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
  String tracksFilterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filters',
      one: '1 filter',
    );
    return '$_temp0';
  }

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
  String get trackConfigsSection => 'Layouts';

  @override
  String get trackConfigDefault => 'Default';

  @override
  String get trackConfigsEmptyTitle => 'No layouts';

  @override
  String get trackConfigsEmptyBody => 'This track has no configurations yet.';

  @override
  String get trackEditorAction => 'Draw a track';

  @override
  String get trackEditorNameLabel => 'Track name';

  @override
  String get trackEditorNameHint => 'Summit Point';

  @override
  String get trackEditorLayoutLabel => 'Layout name';

  @override
  String get trackEditorLayoutHint => 'Main';

  @override
  String get trackEditorToolStart => 'Start line';

  @override
  String get trackEditorToolSectors => 'Sectors';

  @override
  String get trackEditorHintStartFirst => 'Tap one edge of the start line.';

  @override
  String get trackEditorHintStartSecond => 'Now tap the other edge.';

  @override
  String get trackEditorHintSectorFirst => 'Tap one edge of a sector split.';

  @override
  String get trackEditorHintSectorSecond => 'Now tap the other edge.';

  @override
  String get trackEditorNoLocationTitle => 'Where are you?';

  @override
  String get trackEditorNoLocationBody =>
      'Drawing a track needs a map of where you are, so Orion needs location access.';

  @override
  String get trackEditorToolFinish => 'Finish line';

  @override
  String get trackEditorHintFinishFirst => 'Tap one edge of the finish line.';

  @override
  String get trackEditorHintFinishSecond => 'Now tap the other edge.';

  @override
  String get trackEditorSelectHint =>
      'Tap a mark to select it, then drag to move it.';

  @override
  String get trackEditorDeleteMark => 'Delete mark';

  @override
  String get trackEditorNext => 'Next';

  @override
  String get trackEditorSave => 'Save';

  @override
  String get trackEditorUndo => 'Undo the last change';

  @override
  String get trackEditorZoomIn => 'Zoom in';

  @override
  String get trackEditorZoomOut => 'Zoom out';

  @override
  String get trackEditorHintStartPlaced => 'Drag either post to adjust.';

  @override
  String get trackEditorHintFinishPlaced => 'Drag either post to adjust.';

  @override
  String get trackEditorDeleteMarkShort => 'Delete';

  @override
  String get trackEditorMarkStart => 'Start line';

  @override
  String get trackEditorMarkFinish => 'Finish line';

  @override
  String trackEditorMarkSplit(int number) {
    return 'Split $number';
  }

  @override
  String trackEditorStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get trackEditorStepDetails => 'Name your track';

  @override
  String get trackEditorStepLayoutDetails => 'Name this layout';

  @override
  String trackEditorStepsProgress(int current, int total) {
    return 'Step $current of $total of drawing this track';
  }

  @override
  String get trackEditorRestart => 'Start this step again';

  @override
  String get trackEditorHintFinishChoice =>
      'Most circuits finish where they start.';

  @override
  String trackEditorHintSectorsPlaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count splits placed.',
      one: 'One split placed.',
    );
    return '$_temp0';
  }

  @override
  String get trackEditorSameAsStart => 'Same as start';

  @override
  String get trackEditorPlaceFinish => 'Place a line';

  @override
  String get trackEditorSaveTrack => 'Save track';

  @override
  String get trackEditorSaveLayout => 'Save layout';

  @override
  String get trackEditorVehicleLabel => 'Vehicle type';

  @override
  String get trackEditorOutlineNote =>
      'The track outline is drawn from your first lap here. Until then the map shows your lines.';

  @override
  String trackEditorSplitBadge(int number) {
    return 'S$number';
  }

  @override
  String get trackMapNotDriven => 'Not driven';

  @override
  String get trackMapLegendStart => 'Start — solid line';

  @override
  String get trackMapLegendFinish => 'Finish — chequered band';

  @override
  String get trackMapLegendSector => 'Sector — dashed, numbered';

  @override
  String get trackMapOutlinePending =>
      'The outline appears after your first lap here.';

  @override
  String get trackEditorTypesLabel => 'Used for';

  @override
  String get trackEditorDetailsTitle => 'Track details';

  @override
  String get trackEditorLayoutDetailsTitle => 'Layout details';

  @override
  String get trackEditorSaveFailed => 'Couldn\'t save that.';

  @override
  String get trackEditorTrackSavedNoLayout =>
      'The track was created, but its layout wasn\'t saved. Try again to add it.';

  @override
  String get trackEditTrackTitle => 'Edit track';

  @override
  String get trackAddLayoutTitle => 'Add layout';

  @override
  String get trackAddLayoutAction => 'Add layout';

  @override
  String get trackDeleteTrackAction => 'Delete track';

  @override
  String get trackDeleteTrackTitle => 'Delete this track?';

  @override
  String get trackDeleteTrackBody =>
      'The track and all of its layouts will be deleted.';

  @override
  String get trackDeleteTrackConfirm => 'Delete';

  @override
  String get trackDeleteTrackFailed => 'Couldn\'t delete that track.';

  @override
  String get trackDeleteLayoutTitle => 'Delete this layout?';

  @override
  String get trackDeleteLayoutBody => 'Sessions you recorded on it are kept.';

  @override
  String get trackDeleteLayoutFailed => 'Couldn\'t delete that layout.';

  @override
  String get trackEditTrackAction => 'Edit track';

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
  String trackSessionsShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get trackSessionsShowLatest => 'Show only the latest';

  @override
  String get trackMapSelect => 'Use this layout';

  @override
  String trackMapOpenSemantics(String name) {
    return 'Preview $name on the map';
  }

  @override
  String get trackMapEmptyTitle => 'Nothing to map';

  @override
  String get trackMapEmptyBody =>
      'This layout has no recorded geometry, so there\'s no outline to place on the map. You can still use it.';

  @override
  String get mapAttribution => '© OpenStreetMap contributors';

  @override
  String get mapAttributionSemantics => 'Open the OpenStreetMap copyright page';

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
    return 'This can\'t be undone.';
  }

  @override
  String get sessionsRemoveConfirm => 'Delete';

  @override
  String get sessionsRemoveFailed =>
      'Couldn\'t delete that session. It\'s still there.';

  @override
  String get sessionsSwipeHint => 'Swipe a session to delete it';

  @override
  String get sessionsSortFilterAction => 'Filter';

  @override
  String get sessionsSortFilterTitle => 'Filter';

  @override
  String sessionsFilterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filters',
      one: '1 filter',
    );
    return '$_temp0';
  }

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
  String get sessionsDateRangeSection => 'Date';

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
  String get sessionsScoringStalled => 'Not scored';

  @override
  String get sessionsGroupPending => 'Not uploaded yet';

  @override
  String get sessionsGroupUndated => 'No date';

  @override
  String get sessionsPendingWaiting => 'Waiting';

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
      'This session is saved on your phone. It\'ll upload on its own once you\'re back online.';

  @override
  String get sessionsPendingSheetFailedBody =>
      'Something about this recording the server wouldn\'t accept. Retrying may not help, but the session is still safely on your phone.';

  @override
  String get sessionsPendingSheetProcessingBody =>
      'Uploaded. It\'ll appear with your lap times once scoring finishes.';

  @override
  String sessionsPendingRecorded(String date) {
    return 'Recorded $date';
  }

  @override
  String sessionsPendingPoints(int count) {
    return '$count data points';
  }

  @override
  String get sessionSummaryRatingSection => 'Rating';

  @override
  String get sessionSummaryScoreOverall => 'Overall';

  @override
  String get sessionSummaryScorePerformance => 'Performance';

  @override
  String get sessionSummaryScoreConsistency => 'Consistency';

  @override
  String get sessionSummaryScoreHandling => 'Handling';

  @override
  String get sessionSummaryBestLap => 'Best lap';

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
  String get sessionSummaryLapsSection => 'Laps';

  @override
  String get sessionSummaryOptimalLap => 'Optimal lap';

  @override
  String get sessionSummaryOutLap => 'Out lap';

  @override
  String get sessionSummaryScoringTitle => 'Scoring in progress';

  @override
  String get sessionSummaryScoringBody =>
      'Check back shortly — this can take a minute right after a session closes.';

  @override
  String get sessionSummaryScoringStalledTitle => 'Scoring didn\'t finish';

  @override
  String get sessionSummaryScoringStalledBody =>
      'Your laps and telemetry are safe. Scoring stopped after several failed attempts.';

  @override
  String get sessionSummaryUnscoredTitle => 'No lap scoring';

  @override
  String sessionSummaryUnscoredBody(String discipline) {
    return 'A $discipline isn\'t timed against a start line, so there are no laps to score. The whole drive is below.';
  }

  @override
  String sessionSummaryLapNumber(int number) {
    return 'Lap $number';
  }

  @override
  String get analysisTitle => 'Coaching';

  @override
  String get analysisAction => 'Coaching';

  @override
  String get analysisRunTitle => 'Analyse this session';

  @override
  String get analysisRunBody =>
      'Orion compares every sector of your quickest lap against your best, and names the one thing worth changing in each.';

  @override
  String get analysisRun => 'Analyse';

  @override
  String analysisLoading(int count) {
    return 'Reading $count points…';
  }

  @override
  String get analysisEmptyTitle => 'Nothing to analyse yet';

  @override
  String get analysisEmptyBody =>
      'This session has no completed racing laps with telemetry, so there\'s nothing to compare.';

  @override
  String analysisSubjectLap(int number) {
    return 'Lap $number, your quickest';
  }

  @override
  String get analysisReferenceBest => 'vs your best through each sector';

  @override
  String analysisReferenceLap(int number) {
    return 'vs lap $number';
  }

  @override
  String get analysisDerivedSectors =>
      'This layout has no recorded split lines, so sectors are equal thirds of the lap rather than timing sectors.';

  @override
  String get analysisTotalOnPace => 'On your best pace everywhere';

  @override
  String analysisTotalBehind(String delta) {
    return '$delta to find across the lap';
  }

  @override
  String analysisSector(int number) {
    return 'Sector $number';
  }

  @override
  String get analysisChangeReference => 'Compare against';

  @override
  String get analysisReferenceSheetTitle => 'Compare against';

  @override
  String get analysisReferenceNone => 'Your best through each sector';

  @override
  String get analysisReferenceNoneDetail =>
      'The theoretical lap — every sector\'s quickest, whichever lap drove it';

  @override
  String get analysisFactorBraking => 'Braking';

  @override
  String get analysisFactorCornering => 'Cornering';

  @override
  String get analysisFactorExit => 'Exit';

  @override
  String get analysisFactorConsistency => 'Consistency';

  @override
  String get analysisFactorLine => 'Line';

  @override
  String analysisBrakingBehind(String yours, String reference) {
    return 'You\'re carrying less brake into this one — ${yours}G against ${reference}G. Brake later and harder, then release earlier.';
  }

  @override
  String analysisBrakingAhead(String yours) {
    return 'Braking is doing its job here, at ${yours}G.';
  }

  @override
  String analysisCorneringBehind(String yours, String reference) {
    return 'You slowed to $yours where your best held $reference. Carry more speed through the middle.';
  }

  @override
  String analysisCorneringAhead(String yours) {
    return 'Mid-corner speed is holding up at $yours.';
  }

  @override
  String analysisExitBehind(String yours, String reference) {
    return 'You left this one at $yours against $reference. Get back to power sooner.';
  }

  @override
  String analysisExitAhead(String yours) {
    return 'Exit speed is strong at $yours.';
  }

  @override
  String analysisConsistencyBehind(String yours) {
    return 'Your times through here vary by $yours. Repeat the same lap before chasing a faster one.';
  }

  @override
  String analysisConsistencyAhead(String yours) {
    return 'You repeat this one well — $yours spread.';
  }

  @override
  String analysisLineBehind(String yours) {
    return 'Your line runs $yours off the reference through here.';
  }

  @override
  String analysisLineAhead(String yours) {
    return 'The line matches the reference within $yours.';
  }

  @override
  String get analysisNoDelta => 'no time attributed';

  @override
  String get analysisInferredBraking =>
      'Braking is inferred from deceleration, not read from the pedal. Steering, brake pressure and gear need a CAN bus, so nothing here reports them.';

  @override
  String get lapPlaybackPlay => 'Play';

  @override
  String get lapPlaybackPause => 'Pause';

  @override
  String get lapPlaybackSpeed => 'Speed';

  @override
  String get lapPlaybackGap => 'Gap';

  @override
  String get lapPlaybackTimelineLabel => 'Lap timeline';

  @override
  String get lapPlaybackEmptyTitle => 'No telemetry for this lap';

  @override
  String get lapPlaybackEmptyBody =>
      'This lap doesn\'t have recorded position data to play back.';

  @override
  String get lapPlaybackShowMap => 'Show the map';

  @override
  String get lapPlaybackShowGraph => 'Show the graph';

  @override
  String get lapPlaybackChannels => 'Channels';

  @override
  String get lapPlaybackChannelsTitle => 'Channels';

  @override
  String get lapPlaybackChannelsMap => 'Paint the map line';

  @override
  String get lapPlaybackPresets => 'Presets';

  @override
  String get lapPlaybackPresetHandling => 'Handling';

  @override
  String get lapPlaybackPresetPower => 'Power';

  @override
  String get lapPlaybackPresetEffort => 'Engine effort';

  @override
  String get lapPlaybackPresetTemperatures => 'Temperatures';

  @override
  String get lapPlaybackPresetUnavailable => 'Not recorded';

  @override
  String get lapPlaybackChannelsCustom => 'Custom';

  @override
  String get lapPlaybackChannelsCap =>
      'Up to three at a time, so the traces stay readable.';

  @override
  String get lapPlaybackChannelsFull =>
      'That\'s three already. Turn one off to plot another.';

  @override
  String get lapPlaybackMapNone => 'Lap time';

  @override
  String get lapPlaybackNoEngine =>
      'This lap recorded no engine data. Pair an OBD-II adapter to log it.';

  @override
  String get lapPlaybackNoChannels => 'Pick a channel to plot it here.';

  @override
  String lapPlaybackChannelValue(String value, String unit) {
    return '$value$unit';
  }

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
  String get sessionTypeLowerCircuit => 'circuit session';

  @override
  String get sessionTypeLowerHillClimb => 'hill climb';

  @override
  String get sessionTypeLowerFreeDrive => 'free drive';

  @override
  String get sessionTypeLowerDrag => 'drag run';

  @override
  String get timerUntimedBody => 'No lap timing, basic data logging only.';

  @override
  String get lapTimerEmptyTitle => 'No track selected';

  @override
  String get lapTimerEmptyBody =>
      'Pick a track and layout from the Tracks tab to start timing laps.';

  @override
  String get lapTimerChangeTrack => 'Change track';

  @override
  String get lapTimerNoStartLine => 'no start line recorded';

  @override
  String get lapTimerNoStartLineTitle => 'This layout can\'t be timed';

  @override
  String get lapTimerNoStartLineBody =>
      'There\'s no recorded start/finish line for this layout, so the timer has nothing to trigger against.';

  @override
  String get lapTimerStart => 'Start session';

  @override
  String get lapTimerPendingSection => 'Not yet uploaded';

  @override
  String lapTimerPendingSubtitle(int count, int samples) {
    return '$count laps, $samples points';
  }

  @override
  String lapTimerPendingSubtitleUntimed(int samples) {
    return '$samples points';
  }

  @override
  String get lapTimerUploading => 'Uploading…';

  @override
  String lapTimerUploadFailed(String reason) {
    return 'Upload failed — $reason';
  }

  @override
  String get lapTimerRetry => 'Retry';

  @override
  String get lapTimerDiscardTitle => 'Discard this session?';

  @override
  String get lapTimerDiscardBody =>
      'This recording hasn\'t been uploaded. Discarding it can\'t be undone.';

  @override
  String get lapTimerDiscardConfirm => 'Discard';

  @override
  String get timerReadyGps => 'GPS';

  @override
  String get timerReadyVehicle => 'Vehicle';

  @override
  String get timerReadySection => 'Device status';

  @override
  String get timerReadyPhoneGps => 'Phone GPS';

  @override
  String get timerReadyNotPaired => 'Not paired';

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
  String timerReadyCharge(int percent) {
    return '$percent%';
  }

  @override
  String get timerTrackSection => 'Selected track';

  @override
  String get timerTrackPickAnother =>
      'To time laps somewhere else, pick a track from the Tracks tab.';

  @override
  String timerTrackNearbyTitle(String name) {
    return 'You\'re at $name';
  }

  @override
  String get timerTrackSwitch => 'Switch';

  @override
  String get timerTrackSuggested => 'Nearest track';

  @override
  String get timerTrackNotAtTrack => 'No nearby tracks found';

  @override
  String get timerTrackDraw => 'Create track?';

  @override
  String get timerTrackBestLap => 'Best lap';

  @override
  String get timerFarTitle => 'Location warning';

  @override
  String timerFarBody(String name, String distance) {
    return 'It looks like you\'re not at the circuit yet. Session data may be inaccurate.';
  }

  @override
  String get timerFarStart => 'Start anyway';

  @override
  String get timerStartWaitingFix => 'Waiting for a GPS fix…';

  @override
  String get timerPhoneGpsTitle => 'Use your phone\'s GPS?';

  @override
  String timerPhoneGpsBody(String device) {
    return 'Your $device isn\'t sending anything right now. Your phone can time the session instead — it samples slower and less precisely, but it records.';
  }

  @override
  String get timerPhoneGpsConfirm => 'Use phone GPS';

  @override
  String get timerPhoneGpsWaitingTitle => 'Finding you';

  @override
  String get timerPhoneGpsWaitingBody =>
      'Keep the phone where it can see the sky. The session starts as soon as there\'s a fix.';

  @override
  String get timerPhoneGpsBlockedTitle => 'Orion needs location';

  @override
  String get timerPhoneGpsNeedsPermission =>
      'Orion needs background location access to record with the phone — a session keeps running with the screen off.';

  @override
  String get timerPhoneGpsNeedsService =>
      'Location is switched off on this phone, so there\'s nothing to record from.';

  @override
  String get timerPhoneGpsAllow => 'Allow location';

  @override
  String get timerPhoneGpsSettings => 'Open settings';

  @override
  String get timerWarnTitle => 'Start without your adapter?';

  @override
  String get timerWarnPhoneGps =>
      'Your RaceBox isn\'t connected, so your phone\'s GPS will be used. It samples slower and less precisely.';

  @override
  String get timerWarnNoVehicle =>
      'Your vehicle adapter isn\'t connected, so engine channels won\'t be recorded. Lap times are unaffected.';

  @override
  String get timerWarnStartAnyway => 'Start anyway';

  @override
  String get timerWarnFix => 'Check the adapter';

  @override
  String get stopwatchGpsAcquiring => 'GPS…';

  @override
  String get stopwatchGpsLost => 'GPS lost';

  @override
  String get stopwatchOutLap => 'Out lap — cross the line to start timing';

  @override
  String get stopwatchLastLap => 'Last lap';

  @override
  String get stopwatchSessionBest => 'Session best';

  @override
  String get stopwatchPersonalBest => 'Personal best';

  @override
  String get stopwatchDelta => 'Delta';

  @override
  String get stopwatchCurrentLap => 'Current lap';

  @override
  String get stopwatchLap => 'Lap';

  @override
  String get stopwatchTotal => 'Total';

  @override
  String get stopwatchStop => 'Stop';

  @override
  String get stopwatchEndConfirmTitle => 'End this session?';

  @override
  String get stopwatchEndConfirmBody =>
      'Your laps so far will be saved and uploaded when you have a connection.';

  @override
  String get stopwatchEndConfirmAction => 'End session';

  @override
  String get stopwatchEndConfirmCancel => 'Keep driving';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileVehicleLabel => 'Vehicle';

  @override
  String get profileSessionHistory => 'Session history';

  @override
  String get profileEmptyTitle => 'Set up your profile';

  @override
  String get profileEmptyBody =>
      'Add your name and a few details so your lap times have someone attached to them.';

  @override
  String get profileEmptyAction => 'Create profile';

  @override
  String get profileCreateTitle => 'Create profile';

  @override
  String get profileEditTitle => 'Edit profile';

  @override
  String get profileDetailsSection => 'Details';

  @override
  String get profileMeasurementsSection => 'Demographics';

  @override
  String get profileDrivingSection => 'Driving';

  @override
  String get profileUsernameLabel => 'Username';

  @override
  String get profileUsernameHint => 'How other drivers see you';

  @override
  String get profileFirstNameLabel => 'First name';

  @override
  String get profileLastNameLabel => 'Last name';

  @override
  String get profileGenderLabel => 'Gender';

  @override
  String get profileHeightLabel => 'Height';

  @override
  String get profileWeightLabel => 'Weight';

  @override
  String get profileBirthdayLabel => 'Birthday';

  @override
  String get profileNotSetLabel => 'Not set';

  @override
  String get profilePhotoLabel => 'Photo';

  @override
  String get profilePhotoSheetTitle => 'Profile photo';

  @override
  String get profilePhotoTakePhoto => 'Take a photo';

  @override
  String get profilePhotoChooseFromLibrary => 'Choose from library';

  @override
  String get profilePhotoRemove => 'Remove photo';

  @override
  String get profilePhotoDeviceOnlyNotice =>
      'Saved on this device. It won\'t sync until photo hosting is set up.';

  @override
  String get profilePhotoFailed =>
      'That photo couldn\'t be used. Check the app\'s camera and photo permissions.';

  @override
  String get profileGenderMale => 'Male';

  @override
  String get profileGenderFemale => 'Female';

  @override
  String get profileGenderOther => 'Other';

  @override
  String get profileGenderUnspecified => 'Prefer not to say';

  @override
  String get profileHeightSheetTitle => 'Your height';

  @override
  String get profileWeightSheetTitle => 'Your weight';

  @override
  String get profileBirthdaySheetTitle => 'Your birthday';

  @override
  String get profileGenderSheetTitle => 'Gender';

  @override
  String get unitFeetShort => 'ft';

  @override
  String get unitInchesShort => 'in';

  @override
  String get unitCentimetresShort => 'cm';

  @override
  String get unitPoundsShort => 'lb';

  @override
  String get unitKilogramsShort => 'kg';

  @override
  String profileHeightImperial(int feet, int inches) {
    return '$feet′ $inches″';
  }

  @override
  String profileHeightMetric(int centimetres) {
    return '$centimetres cm';
  }

  @override
  String profileWeightImperial(int pounds) {
    return '$pounds lb';
  }

  @override
  String profileWeightMetric(int kilograms) {
    return '$kilograms kg';
  }

  @override
  String get validationUsernameRequired => 'Pick a username';

  @override
  String get validationUsernameTooShort => 'Use at least 3 characters';

  @override
  String get validationUsernameTooLong => 'Use 30 characters or fewer';

  @override
  String get validationFirstNameRequired => 'Enter your first name';

  @override
  String get validationLastNameRequired => 'Enter your last name';

  @override
  String get profileSavedNotice => 'Profile saved.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get gpsSourceTitle => 'GPS';

  @override
  String get gpsSourceIntro => 'Choose which receiver a session records from.';

  @override
  String get gpsSourceNoRaceBoxTitle => 'No RaceBox paired';

  @override
  String get gpsSourceNoRaceBoxBody => 'Pair one to improve GPS accuracy.';

  @override
  String get gpsSourcePhoneRate => '1 Hz';

  @override
  String get gpsSourceRaceBoxRate => '25 Hz';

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
      'This permanently removes your account.';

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
  String get settingsAboutLinkFailed => 'Couldn\'t open that link.';

  @override
  String settingsAboutVersionLabel(String version, String buildNumber) {
    return 'V$version-$buildNumber';
  }

  @override
  String get sessionExportAction => 'Export CSV';

  @override
  String get sessionExportPreparing => 'Preparing export…';

  @override
  String sessionExportProgress(int count) {
    return '$count samples';
  }

  @override
  String get sessionExportFailed => 'Couldn\'t export this session.';

  @override
  String get devicesTitle => 'Devices';

  @override
  String get devicesEmptyTitle => 'No devices paired';

  @override
  String get devicesEmptyBody =>
      'Pair a RaceBox or OBD-II adapter to log more than your phone can see on its own.';

  @override
  String get devicesAddAction => 'Add device';

  @override
  String get devicesStatusConnected => 'Connected';

  @override
  String get devicesStatusConnecting => 'Connecting';

  @override
  String get devicesStatusDisconnected => 'Not connected';

  @override
  String get devicesBatteryLabel => 'Battery';

  @override
  String devicesBatteryPercent(int percent) {
    return '$percent%';
  }

  @override
  String get devicesBatteryChargingDetail => 'Charging';

  @override
  String get devicesBatteryLowHint => 'Charge this before your next session.';

  @override
  String get devicesRemoveSheetTitle => 'Remove this device?';

  @override
  String devicesRemoveSheetBody(String name) {
    return '$name will be unpaired from your account. You can add it again at any time.';
  }

  @override
  String get devicesRemoveConfirm => 'Remove';

  @override
  String get devicesRemoveFailed => 'Couldn\'t remove that device.';

  @override
  String get devicesPendingSync => 'Waiting to sync';

  @override
  String devicesQueueRejected(String reason) {
    return 'A change you made offline was refused: $reason';
  }

  @override
  String get devicesTypeRaceBoxMini => 'RaceBox Mini';

  @override
  String get devicesTypeVeepeak => 'VEEPEAK';

  @override
  String get devicesTypeRaceBoxMicro => 'RaceBox Micro';

  @override
  String get devicesTypeUnknown => 'Unsupported device';

  @override
  String get devicesRoleRaceBoxMini => 'GPS lap timer';

  @override
  String get devicesRoleVeepeak => 'OBD-II adapter';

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
  String get devicesStatusLabel => 'Status';

  @override
  String get devicesGpsSignalLabel => 'GPS signal';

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
  String get devicesDeviceIdLabel => 'Device ID';

  @override
  String get devicesValuePlaceholder => '--';

  @override
  String get bluetoothOffSheetTitle => 'Bluetooth is off';

  @override
  String get bluetoothOffSheetBody =>
      'Orion needs Bluetooth to reach your timing hardware. Turn it on in Settings, then try again.';

  @override
  String get bluetoothAccessSheetTitle => 'Bluetooth access is off';

  @override
  String get bluetoothAccessSheetBody =>
      'Orion needs Bluetooth access to find your hardware. You can turn it back on in Settings.';

  @override
  String get bluetoothUnsupportedSheetTitle => 'No Bluetooth here';

  @override
  String get bluetoothSettingsAction => 'Open settings';

  @override
  String get pairingTitle => 'Add a device';

  @override
  String get pairingScanTitle => 'Pair device';

  @override
  String get pairingPickTypeTitle => 'What are you pairing?';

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
  String get pairingAlreadyPaired => 'That device is already paired.';

  @override
  String get pairingTypeAlreadyPaired =>
      'You already have one of these paired. Remove it first.';

  @override
  String get devicesAlreadyPaired => 'Already paired';

  @override
  String pairingSignalLabel(int rssi) {
    return '$rssi dBm';
  }

  @override
  String get pairingComingSoon => 'Support for this device is coming soon.';

  @override
  String get obdTitle => 'OBD-II';

  @override
  String get obdChannelsTitle => 'Engine channels';

  @override
  String get obdNoAdapterBody =>
      'Pair an OBD-II adapter to log engine data alongside your laps.';

  @override
  String get obdChannelsIntro =>
      'Channels are read one at a time over the adapter, so fewer of them means each is read more often.';

  @override
  String get obdAdapterNotPaired => 'No adapter paired';

  @override
  String get obdAdapterNotConnected => 'Not connected';

  @override
  String get obdChannelsOnLabel => 'Channels on';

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
  String get obdChannelsRetiredHint =>
      'Your car did not answer the channels marked \"No answer\". They will be empty in an export.';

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
  String get obdChannelFormulaHelp =>
      'Value = raw × scale + offset. A formula written (A×256+B)÷8 − 48 is 2 bytes, scale 0.125, offset −48.';

  @override
  String get obdChannelSave => 'Save channel';

  @override
  String get obdChannelTest => 'Test';

  @override
  String obdChannelTestReading(String value, String unit) {
    return 'Reading $value$unit';
  }

  @override
  String get obdChannelTestNoAnswer =>
      'No answer. Check the PID, and that the ignition is on.';

  @override
  String get obdChannelTestNoAdapter => 'Pair an OBD-II adapter first.';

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
  String get scoreImprovement => 'Improvement';

  @override
  String get scoreOverall => 'Overall';

  @override
  String get scoresSection => 'Scores';

  @override
  String get scoresBreakdownSection => 'Breakdown';

  @override
  String scoreValue(String score) {
    return '$score out of 10';
  }

  @override
  String get scoreUnavailable => 'Not scored';

  @override
  String get scoreVersionLegacy =>
      'Scored by an earlier version of Orion. The numbers are not comparable with newer sessions.';

  @override
  String get scoresInfoLabel => 'Score details';

  @override
  String get scoresInfoTitle => 'How scores are calculated';

  @override
  String get scoresInfoBody => 'What each score measures.';

  @override
  String get scoresInfoPaceBody =>
      'How fast you were, compared to your own best clean lap at this track. Matching it scores in the middle; beating it scores higher, falling short scores lower. Needs a reference lap at this track first.';

  @override
  String get scoresInfoConsistencyBody =>
      'How repeatable your lap times were across the session. Tight, similar laps score high; laps that vary a lot score lower. Needs a few clean laps first.';

  @override
  String get scoresInfoControlBody =>
      'How much of your car\'s grip you used, and how smoothly. Rewards clean, confident inputs over jerky or overly cautious ones. The only score a free drive can earn.';

  @override
  String get scoresInfoImprovementBody =>
      'Whether you got faster as the session went on. Just as achievable for a driver still learning a track as for a fast, consistent one.';

  @override
  String get scoreReasonNoLaps => 'Not applicable to a free drive';

  @override
  String scoreReasonInsufficientLaps(int count) {
    return 'Needs at least $count clean laps';
  }

  @override
  String get scoreReasonInsufficientLapsGeneric => 'Not enough clean laps';

  @override
  String get scoreReasonInsufficientSamples => 'Not enough telemetry';

  @override
  String get scoreReasonNoReference => 'No personal best here yet';

  @override
  String get scoreReasonNoGripEnvelope => 'Not enough cornering data';

  @override
  String get scoreReasonLowConfidence =>
      'Recording quality too low for an overall score';

  @override
  String get scoreReasonNoSubscores => 'Not enough data to score this session';

  @override
  String get scoreReasonUnknown => 'Not enough data for this one';

  @override
  String summaryTheoreticalTitle(String theoretical) {
    return 'You had a $theoretical in you';
  }

  @override
  String summaryTheoreticalBody(String actual, String gap) {
    return 'You drove $actual — ${gap}s away, spread across the lap.';
  }

  @override
  String get summaryTheoreticalLabel => 'Theoretical best';

  @override
  String get summaryActualLabel => 'Best lap';

  @override
  String summaryExecution(String percent) {
    return '$percent% executed';
  }

  @override
  String get freeDriveTitle => 'Free drive';

  @override
  String get freeDriveBody =>
      'No laps to time, so there is nothing to score against. Here is the drive.';

  @override
  String get freeDriveDistance => 'Distance';

  @override
  String get freeDriveDuration => 'Duration';

  @override
  String get freeDrivePeakG => 'Peak G';

  @override
  String get opportunitiesSection => 'Where the time is';

  @override
  String get opportunitiesEmptyTitle => 'Not available at this track';

  @override
  String get opportunitiesEmptyBody =>
      'This layout has no split lines or corners recorded, so there is nothing to divide the lap into yet.';

  @override
  String opportunitiesSegment(int number) {
    return 'Segment $number';
  }

  @override
  String opportunitiesAvailable(String seconds) {
    return '${seconds}s available';
  }

  @override
  String opportunitiesBacking(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clean laps',
      one: '1 clean lap',
    );
    return 'over $_temp0';
  }

  @override
  String opportunitiesBestOnLap(int number) {
    return 'best on lap $number';
  }

  @override
  String get opportunitiesSeeAll => 'All segments';

  @override
  String get opportunitiesSourceCorners =>
      'Segments are derived from this layout\'s corners — one corner each — rather than from authored split lines.';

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
  String get lapQualityCleanBody =>
      'A representative flying lap. Everything comparative is measured on these.';

  @override
  String get lapQualityOutBody => 'Lap 0, or a lap that started from rest.';

  @override
  String get lapQualityInBody =>
      'Never closed by a finish-line crossing — whatever happened between the last crossing and the timer stopping.';

  @override
  String get lapQualityTrafficBody =>
      'Slow in one or two segments and normal elsewhere: lost to something other than the driving.';

  @override
  String get lapQualityIncidentBody =>
      'A segment far slower than the rest, with a speed collapse inside it — a spin or an off.';

  @override
  String get lapQualityInvalidBody =>
      'The telemetry on this lap can\'t be trusted.';

  @override
  String get lapQualityUnclassifiedBody =>
      'This lap hasn\'t been judged. Older sessions were recorded before laps were classified, and an unjudged lap is not the same as a clean one.';

  @override
  String get deltaTitle => 'Lap comparison';

  @override
  String get deltaAction => 'Compare';

  @override
  String deltaLapLabel(int number) {
    return 'Lap $number';
  }

  @override
  String get deltaAgainstSessionBest => 'vs session best';

  @override
  String get deltaAgainstPersonalBest => 'vs your personal best';

  @override
  String deltaAgainstLap(int number) {
    return 'vs lap $number';
  }

  @override
  String get deltaReferenceSheetTitle => 'Compare against';

  @override
  String get deltaReferenceSessionBest => 'Session best';

  @override
  String get deltaReferenceSessionBestDetail =>
      'The quickest clean lap of this session';

  @override
  String get deltaReferencePersonalBest => 'Your personal best';

  @override
  String get deltaReferencePersonalBestDetail =>
      'Your record at this layout, whichever session set it';

  @override
  String get deltaReferenceNamedLap => 'Pick a lap';

  @override
  String get deltaReferenceNamedLapDetail =>
      'Any other clean lap in this session';

  @override
  String get deltaReferenceFromOtherSession =>
      'This reference comes from an earlier session.';

  @override
  String get deltaAxisDistance => 'Distance';

  @override
  String get deltaAxisDelta => 'Delta';

  @override
  String deltaAhead(String delta) {
    return '${delta}s ahead over the shared distance';
  }

  @override
  String deltaBehind(String delta) {
    return '${delta}s behind over the shared distance';
  }

  @override
  String get deltaLevel => 'Dead level over the shared distance';

  @override
  String get deltaSpeedSeries => 'Speed';

  @override
  String get deltaReferenceSpeedSeries => 'Reference';

  @override
  String get deltaMapLegendLap => 'This lap';

  @override
  String get deltaMapLegendReference => 'Reference';

  @override
  String deltaReadoutAt(String distance) {
    return 'at $distance';
  }

  @override
  String deltaDistanceMetres(String value) {
    return '$value m';
  }

  @override
  String deltaDistanceFeet(String value) {
    return '$value ft';
  }

  @override
  String get analysisNoRacingLine =>
      'Lap comparison isn\'t available at this track yet. This layout has no racing line, so two laps can\'t be lined up against each other.';

  @override
  String get analysisInvalidComparison =>
      'Those two laps can\'t be compared — they don\'t cover the same stretch of track.';

  @override
  String get analysisNoCleanLaps => 'Not enough clean laps to compare.';

  @override
  String get analysisNotAvailableHere =>
      'This analysis isn\'t available on the server yet.';

  @override
  String get analysisEmptyHere => 'Not available at this track';

  @override
  String get cornersTitle => 'Corners';

  @override
  String get cornersAction => 'Corners';

  @override
  String get cornersSection => 'Corners';

  @override
  String get cornersEmptyTitle => 'Not available at this track';

  @override
  String get cornersEmptyBody =>
      'This layout has no corners recorded, so there is nothing to measure a corner against.';

  @override
  String cornerLabel(int number) {
    return 'Corner $number';
  }

  @override
  String cornerDeficit(String speed) {
    return '$speed down';
  }

  @override
  String get cornerOnPace => 'At your best here';

  @override
  String get cornerApexBest => 'Best apex';

  @override
  String get cornerApexMedian => 'Typical apex';

  @override
  String get cornerBrakePoint => 'Brake point';

  @override
  String get cornerBrakePointBest => 'Best lap';

  @override
  String get cornerBrakePointMedian => 'Typical';

  @override
  String cornerBrakePointLater(String distance) {
    return '$distance later on your best lap';
  }

  @override
  String cornerBrakePointEarlier(String distance) {
    return '$distance earlier on your best lap';
  }

  @override
  String get cornerBrakePointSame => 'Same brake point on both';

  @override
  String get cornerBrakePointUnknown => 'No braking detected here';

  @override
  String cornerApexEarly(String distance) {
    return 'You reach minimum speed $distance before the apex — that\'s turning in early.';
  }

  @override
  String cornerApexLate(String distance) {
    return 'You reach minimum speed $distance past the apex.';
  }

  @override
  String get cornerApexOnPoint => 'You reach minimum speed right at the apex.';

  @override
  String get cornerApexYours => 'Your apex';

  @override
  String get cornerApexConfig => 'The layout\'s apex';

  @override
  String get cornerExitAccel => 'Time accelerating out';

  @override
  String get cornerExitAccelInferred =>
      'Inferred from acceleration, not read from the throttle. A real throttle trace needs an OBD adapter.';

  @override
  String get cornerEntrySpeed => 'Entry';

  @override
  String get cornerExitSpeed => 'Exit';

  @override
  String get cornerMinSpeed => 'Apex';

  @override
  String get cornerMaxLatG => 'Peak lateral';

  @override
  String get cornerMaxBrakeG => 'Peak braking';

  @override
  String cornerGForce(String value) {
    return '${value}G';
  }

  @override
  String cornerLapsMeasured(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clean laps',
      one: '1 clean lap',
    );
    return '$_temp0';
  }

  @override
  String get segmentsTitle => 'Segments';

  @override
  String get segmentsEmptyTitle => 'Not available at this track';

  @override
  String get segmentsEmptyBody =>
      'This layout has no split lines or corners recorded, so the lap can\'t be divided.';

  @override
  String get segmentsMatrixHint =>
      'Each bar is one lap, split by segment. Your quickest time in each is highlighted.';

  @override
  String get segmentsBestBadge => 'Best';

  @override
  String segmentsLapLabel(int number) {
    return 'Lap $number';
  }

  @override
  String get historyTitle => 'Your bests';

  @override
  String get historyAction => 'Your bests';

  @override
  String get menuHistory => 'Your bests';

  @override
  String get historyEmptyTitle => 'No personal bests yet';

  @override
  String get historyEmptyBody =>
      'A clean lap at any layout becomes your record there. Record a session and this fills in.';

  @override
  String get historyNoVehicle => 'No vehicle recorded';

  @override
  String get historyNoVehicleDetail =>
      'Laps recorded without a car are kept apart — a time in an unknown car isn\'t comparable to one in a known car.';

  @override
  String historyAchieved(String date) {
    return 'Set $date';
  }

  @override
  String historyLapNumber(int number) {
    return 'Lap $number';
  }

  @override
  String get progressTitle => 'Progress';

  @override
  String get progressEmptyTitle => 'Nothing to plot yet';

  @override
  String get progressEmptyBody =>
      'Only sessions with at least one clean lap appear here — a session spent in traffic isn\'t evidence about pace.';

  @override
  String get progressPersonalBest => 'Personal best';

  @override
  String progressImprovedBy(String delta) {
    return '${delta}s faster than your first session here';
  }

  @override
  String progressSlowerBy(String delta) {
    return '${delta}s off your first session here';
  }

  @override
  String get progressSingleSession =>
      'One session so far. A second one gives this a direction.';

  @override
  String progressSessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String get ggTitle => 'Grip';

  @override
  String get ggAction => 'Grip';

  @override
  String get ggEmptyTitle => 'No cornering data';

  @override
  String get ggEmptyBody =>
      'This session\'s accelerometer data doesn\'t describe a usable friction circle.';

  @override
  String get ggPeakG => 'Peak';

  @override
  String get ggRoundness => 'Roundness';

  @override
  String get ggRoundnessExplainer =>
      'How much of the friction circle the car used. This is the same figure the Control score reads — an X-shaped plot is the low score.';

  @override
  String get ggUnalignedTitle => 'Axes are the phone\'s, not the car\'s';

  @override
  String get ggUnalignedBody =>
      'The accelerometer frame couldn\'t be rotated into the car\'s, so this plot is turned by however the phone was mounted. Read the shape\'s size, not its angle.';

  @override
  String ggAlignedConfidence(String percent) {
    return 'Axes aligned to the car ($percent% fit).';
  }

  @override
  String get ggAxisBraking => 'Braking';

  @override
  String get ggAxisAccel => 'Power';

  @override
  String get ggAxisLeft => 'Left';

  @override
  String get ggAxisRight => 'Right';

  @override
  String get traceTitle => 'Track map';

  @override
  String get traceAction => 'Track map';

  @override
  String get traceChannelSpeed => 'Speed';

  @override
  String get traceChannelLatG => 'Lateral G';

  @override
  String get traceEmptyTitle => 'No trace to draw';

  @override
  String get traceEmptyBody =>
      'This session has no positioned samples for that channel.';

  @override
  String get traceLatGNeedsAlignment =>
      'Lateral G is measured in the phone\'s own axes on this session, so the colours are approximate.';

  @override
  String get traceWholeSession => 'Whole session';

  @override
  String traceScaleLow(String value) {
    return '$value low';
  }

  @override
  String traceScaleHigh(String value) {
    return '$value high';
  }

  @override
  String get analysisMenuTitle => 'Analysis';

  @override
  String get analysisMenuAction => 'Analysis';

  @override
  String get comingSoonLabel => 'Coming soon';

  @override
  String get sessionsEmptyAction => 'Start timing';

  @override
  String get sessionsErrorTitle => 'Couldn\'t load sessions';

  @override
  String get sessionsErrorBody =>
      'Check your connection and try again. Sessions recorded on this phone are still safe.';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get sessionsFilterSemantic => 'Filter sessions';

  @override
  String get summaryBestLapLabel => 'best lap';

  @override
  String get summaryAvgSpeed => 'Avg speed';

  @override
  String get summaryAvgLap => 'Avg lap';

  @override
  String get summaryMaxG => 'Max G';

  @override
  String summaryGForce(String g) {
    return '${g}g';
  }

  @override
  String get summaryDriverScore => 'Driver score';

  @override
  String get summaryLapTimes => 'Lap times';

  @override
  String get summaryCoaching => 'Coaching';

  @override
  String get summaryBestLapTitle => 'Best lap';

  @override
  String summaryBestLapOnLap(int number) {
    return 'Best lap · Lap $number';
  }

  @override
  String get summaryAllTimeBest => 'All-time best';

  @override
  String summaryLapTimesAll(int count) {
    return 'All $count laps';
  }

  @override
  String get summaryCoachingSeeAll => 'See all';

  @override
  String summaryCoachingHeadline(String seconds) {
    return '${seconds}s to find across the lap';
  }

  @override
  String get summaryCoachingBasis =>
      'Against your own best through each segment';

  @override
  String get summaryMoreOptions => 'More options';

  @override
  String get summaryExport => 'Export data';

  @override
  String get summaryDelete => 'Delete session';

  @override
  String get summaryDeleteFailed =>
      'Couldn\'t delete this session. It\'s still here.';

  @override
  String summaryContext(String date, String layout) {
    return '$date · $layout';
  }

  @override
  String get scoreOutOfTen => '/ 10';

  @override
  String scoreHeadline(String strong, String weak) {
    return '$strong, not $weak';
  }

  @override
  String get scoreHeadlineEven => 'Even across the board';

  @override
  String get scoreTraitPace => 'quick';

  @override
  String get scoreTraitConsistency => 'consistent';

  @override
  String get scoreTraitControl => 'smooth';

  @override
  String get scoreTraitImprovement => 'improving';

  @override
  String scoreSinceLastVisit(String delta) {
    return '$delta since your last visit';
  }

  @override
  String scoreNotePaceOff(String percent) {
    return 'Best lap is $percent off the track reference.';
  }

  @override
  String scoreNotePaceUnder(String percent) {
    return 'Best lap is $percent under the track reference.';
  }

  @override
  String scoreNoteConsistency(String spread, String mean) {
    return '±${spread}s around $mean';
  }

  @override
  String scoreNoteControl(String g) {
    return 'Peak ${g}g';
  }

  @override
  String scoreNoteImprovementSlower(String perLap, String percent) {
    return '${perLap}s slower each lap · $percent slower by the end';
  }

  @override
  String scoreNoteImprovementFaster(String perLap, String percent) {
    return '${perLap}s faster each lap · $percent faster by the end';
  }

  @override
  String scoreFocusPaceLine(String best, String percent) {
    return 'Best lap $best · $percent off the track reference';
  }

  @override
  String get scorePaceBestLaps => 'Best laps';

  @override
  String get scorePaceThisSession => 'This session';

  @override
  String get scorePaceTrackReference => 'Track reference';

  @override
  String get scoreChartLapTime => 'Lap time';

  @override
  String get scoreChartLap => 'LAP';

  @override
  String scoreChartLapNumber(int number) {
    return 'Lap $number';
  }

  @override
  String get scoreLegendInRange => 'In range';

  @override
  String get scoreLegendOutlier => 'Outlier';

  @override
  String get scoreLegendBest => 'Best';

  @override
  String get scoreLegendLap => 'Lap';

  @override
  String get scoreChartExcluded => 'Out lap and in lap are not included.';

  @override
  String get scoreConsistencyChart => 'Lap times';

  @override
  String get scoreImprovementChart => 'Lap trend';

  @override
  String get scoreControlChart => 'G-G diagram';

  @override
  String get scoreLegendSamples => 'Samples';

  @override
  String scoreLegendPeak(String g) {
    return 'Peak ${g}g';
  }

  @override
  String get scoreLeastConsistent => 'Least consistent';

  @override
  String get scoreNoLaps => 'Not enough clean laps to chart.';

  @override
  String get scorePaceChart => 'Best lap by session';

  @override
  String get scorePaceChartHeader => 'Best lap';

  @override
  String get scorePaceAllTimeBest => 'All-time best';

  @override
  String get scoreLegendSession => 'Session';

  @override
  String get scoreLegendAllTimeBest => 'All-time best';

  @override
  String get scorePaceChartFootnote =>
      'Fastest lap of each session. Out lap and in lap are not included.';

  @override
  String scorePaceReferenceLine(String time) {
    return 'Track reference $time';
  }

  @override
  String get scorePaceFirstVisit =>
      'Your first session at this layout. Come back for another and the trend starts here.';

  @override
  String scoreSignedSeconds(String delta) {
    return '${delta}s';
  }

  @override
  String scoreLeastConsistentRow(int number) {
    return 'Sector $number';
  }

  @override
  String scoreLeastConsistentSpread(String spread) {
    return '±${spread}s';
  }

  @override
  String scoreLeastConsistentRange(String best, String worst) {
    return '$best to $worst';
  }

  @override
  String get scoreLeastConsistentNoSplits =>
      'This layout has no split lines or corners recorded, so there is nothing to divide the lap into yet.';

  @override
  String get scoreLeastConsistentTooFew =>
      'Needs a few clean laps with sector times before any one sector stands out.';

  @override
  String get scoreControlBreakdown => 'Breakdown';

  @override
  String scoreNoteControlCircle(String g, String percent) {
    return 'Peak ${g}g · $percent% of the circle';
  }

  @override
  String scoreGgRing(String g) {
    return '${g}g';
  }

  @override
  String get scoreGgAccel => 'ACCEL';

  @override
  String get scoreGgBrake => 'BRAKE';

  @override
  String get scoreGgLeft => 'L';

  @override
  String get scoreGgRight => 'R';

  @override
  String scoreGgDiagramLabel(String g) {
    return 'Lateral against braking and acceleration, peak ${g}g';
  }

  @override
  String get scoreControlUsingCar => 'Using the car';

  @override
  String get scoreControlUsingCarNote =>
      'How much of the available grip you reached.';

  @override
  String get scoreControlSmoothness => 'Smoothness';

  @override
  String get scoreControlSmoothnessNote =>
      'How gently load goes on. Low values can contribute to increased tire wear.';

  @override
  String scoreDrilldownOpen(String score, String value) {
    return '$score, $value. Open details';
  }

  @override
  String get lapTimesTitle => 'Lap times';

  @override
  String get lapTimesLaps => 'Laps';

  @override
  String get lapTimesSectors => 'Sectors';

  @override
  String get lapTimesGapToBest => 'Gap to best';

  @override
  String lapTimesSelected(int number, String time) {
    return 'Lap $number · $time';
  }

  @override
  String get lapTimesLegendWithin => 'Within 0.5%';

  @override
  String get lapTimesLegendNear => '0.5–1.5% off';

  @override
  String get lapTimesLegendFar => '1.5%+ off';

  @override
  String get lapTimesColumnLap => 'Lap';

  @override
  String get lapTimesColumnTime => 'Time';

  @override
  String get lapTimesColumnDelta => 'Δ best';

  @override
  String get coachingTitle => 'Coaching';

  @override
  String coachingSubtitle(int number) {
    return 'Lap $number, your quickest';
  }

  @override
  String coachingToFind(String seconds) {
    return '${seconds}s to find across the lap';
  }

  @override
  String coachingSector(int number) {
    return 'Sector $number';
  }

  @override
  String coachingLoss(String seconds) {
    return '+${seconds}s';
  }

  @override
  String coachingBackingLine(int number, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clean laps',
      one: '1 clean lap',
    );
    return 'Your best here was on lap $number, over $_temp0.';
  }

  @override
  String get coachingNoLoss => 'no time attributed';

  @override
  String get coachingFootnote =>
      'Braking is inferred from deceleration, not read from the pedal.';

  @override
  String get coachingLoading => 'Reading your laps…';

  @override
  String get coachingEmptyTitle => 'Nothing to analyse yet';

  @override
  String get coachingEmptyBody =>
      'This session has no completed racing laps with telemetry, so there\'s nothing to compare.';

  @override
  String summaryLapCount(int count) {
    return '$count laps';
  }

  @override
  String get scoreDetailTitle => 'Driver score';

  @override
  String tracksConfigCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count configs',
      one: '1 config',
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
  String get lapTimesGapSaturation => '2.0s+';

  @override
  String get lapTimesLegendBest => 'Best';

  @override
  String get menuDevices => 'Devices';

  @override
  String get settingsAppearanceSubtitle => 'Theme and units';

  @override
  String get settingsAccountSubtitle => 'Email, password and sign-out';

  @override
  String get settingsAboutSubtitle => 'Version and legal';

  @override
  String get settingsRecording => 'Recording';

  @override
  String get settingsRecordingSubtitle => 'GPS and OBD-II';

  @override
  String get settingsUnitsImperialName => 'Imperial';

  @override
  String get settingsUnitsImperialDetail => 'mph, ft, lb';

  @override
  String get settingsUnitsMetricName => 'Metric';

  @override
  String get settingsUnitsMetricDetail => 'km/h, cm, kg';

  @override
  String get stopwatchGapToLast => 'Gap to last lap';

  @override
  String get stopwatchGapToBest => 'Gap to personal best';

  @override
  String get stopwatchBestLap => 'Best lap';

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
      'Tap the outline to add a split. Tap a split to remove it. Optional — skip it and Orion uses equal thirds.';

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
  String get trackYourTrack => 'Your track';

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
      other: '$count configurations',
      one: '1 configuration',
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
  String get trackNoSessionsTitle => 'No sessions yet';

  @override
  String get trackNoSessionsBody =>
      'Record one here and this layout locks, so your lap times always mean the same thing.';

  @override
  String get trackStartTiming => 'Start timing';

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
  String get trackEditTrackSubtitle =>
      'Rename it, or change the vehicles it is for.';
}
