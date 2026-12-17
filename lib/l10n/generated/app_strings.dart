import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_strings_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppStrings
/// returned by `AppStrings.of(context)`.
///
/// Applications need to include `AppStrings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_strings.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppStrings.localizationsDelegates,
///   supportedLocales: AppStrings.supportedLocales,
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
/// be consistent with the languages listed in the AppStrings.supportedLocales
/// property.
abstract class AppStrings {
  AppStrings(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings)!;
  }

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Orion'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'A pocket race engineer'**
  String get appTagline;

  /// No description provided for @splashStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting up…'**
  String get splashStarting;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @authSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get authSignInTitle;

  /// No description provided for @authSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to pick up where you left off.'**
  String get authSignInSubtitle;

  /// No description provided for @authSignUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track days, laps and telemetry. All in one place.'**
  String get authSignUpSubtitle;

  /// No description provided for @authResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get authResetTitle;

  /// No description provided for @authResetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email you a link to set a new password.'**
  String get authResetSubtitle;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmailLabel;

  /// No description provided for @authEmailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get authEmailHint;

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get authPasswordHint;

  /// No description provided for @authConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get authConfirmPasswordLabel;

  /// No description provided for @authSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authSignInAction;

  /// No description provided for @authSignUpAction.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authSignUpAction;

  /// No description provided for @authResetAction.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get authResetAction;

  /// No description provided for @authSignOutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get authSignOutAction;

  /// No description provided for @authForgotPasswordAction.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get authForgotPasswordAction;

  /// No description provided for @authBackToSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get authBackToSignInAction;

  /// No description provided for @authNoAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'No account yet?'**
  String get authNoAccountPrompt;

  /// No description provided for @authHasAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get authHasAccountPrompt;

  /// No description provided for @authResetSentTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your inbox'**
  String get authResetSentTitle;

  /// No description provided for @authResetSentBody.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for {email}, a reset link is on its way.'**
  String authResetSentBody(String email);

  /// No description provided for @authSignOutSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get authSignOutSheetTitle;

  /// No description provided for @authSignOutSheetBody.
  ///
  /// In en, this message translates to:
  /// **'Your recorded sessions stay on this device. You\'ll need to sign in again to sync them.'**
  String get authSignOutSheetBody;

  /// No description provided for @authVerifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email'**
  String get authVerifyTitle;

  /// No description provided for @authVerifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}. Open it and you\'ll come straight back here.'**
  String authVerifySubtitle(String email);

  /// No description provided for @authVerifyWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for confirmation…'**
  String get authVerifyWaiting;

  /// No description provided for @authVerifyHint.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your inbox? Check spam, or send it again.'**
  String get authVerifyHint;

  /// No description provided for @authVerifyResendAction.
  ///
  /// In en, this message translates to:
  /// **'Send it again'**
  String get authVerifyResendAction;

  /// No description provided for @authVerifyResendCooldown.
  ///
  /// In en, this message translates to:
  /// **'Send it again in {seconds}s'**
  String authVerifyResendCooldown(int seconds);

  /// No description provided for @authVerifyResentNotice.
  ///
  /// In en, this message translates to:
  /// **'Sent. It can take a minute to arrive.'**
  String get authVerifyResentNotice;

  /// No description provided for @authVerifyCheckAction.
  ///
  /// In en, this message translates to:
  /// **'I\'ve confirmed it'**
  String get authVerifyCheckAction;

  /// No description provided for @authVerifyNotConfirmedYet.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed yet. Open the link, then try again.'**
  String get authVerifyNotConfirmedYet;

  /// No description provided for @authVerifyUseAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Use a different account'**
  String get authVerifyUseAnotherAccount;

  /// No description provided for @validationEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address'**
  String get validationEmailRequired;

  /// No description provided for @validationEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'That doesn\'t look like an email address'**
  String get validationEmailInvalid;

  /// No description provided for @validationPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a password'**
  String get validationPasswordRequired;

  /// No description provided for @validationPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters'**
  String get validationPasswordTooShort;

  /// No description provided for @validationPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get validationPasswordMismatch;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your network and try again.'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The request took too long. Try again.'**
  String get errorTimeout;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'The server had a problem. Try again shortly.'**
  String get errorServer;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Sign in again.'**
  String get errorUnauthorized;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find what you were looking for.'**
  String get errorNotFound;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred.'**
  String get errorUnknown;

  /// No description provided for @errorLocationPermission.
  ///
  /// In en, this message translates to:
  /// **'Orion needs location access to time your laps.'**
  String get errorLocationPermission;

  /// No description provided for @errorStorage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save to this device. Free up some space — your session is still being recorded.'**
  String get errorStorage;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'That email and password don\'t match.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorEmailInUse.
  ///
  /// In en, this message translates to:
  /// **'An account already uses that email.'**
  String get errorEmailInUse;

  /// No description provided for @errorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Pick a stronger password.'**
  String get errorWeakPassword;

  /// No description provided for @errorUserDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get errorUserDisabled;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a moment and try again.'**
  String get errorTooManyRequests;

  /// No description provided for @errorRequiresRecentLogin.
  ///
  /// In en, this message translates to:
  /// **'For your security, sign out and back in, then try again.'**
  String get errorRequiresRecentLogin;

  /// No description provided for @errorAuthConfigMissing.
  ///
  /// In en, this message translates to:
  /// **'Auth isn\'t configured yet. Fill in the Firebase placeholders.'**
  String get errorAuthConfigMissing;

  /// No description provided for @errorBluetoothPermission.
  ///
  /// In en, this message translates to:
  /// **'Orion needs Bluetooth access to find your device.'**
  String get errorBluetoothPermission;

  /// No description provided for @errorBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is switched off. Turn it on to continue.'**
  String get errorBluetoothOff;

  /// No description provided for @errorBluetoothUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This phone doesn\'t support Bluetooth Low Energy.'**
  String get errorBluetoothUnsupported;

  /// No description provided for @errorBluetoothConnect.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach that device. Move closer and try again.'**
  String get errorBluetoothConnect;

  /// No description provided for @errorBluetoothNotFound.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find that device nearby. Check it\'s powered on and in range.'**
  String get errorBluetoothNotFound;

  /// No description provided for @errorBluetoothWrongDevice.
  ///
  /// In en, this message translates to:
  /// **'That doesn\'t look like the device you picked.'**
  String get errorBluetoothWrongDevice;

  /// No description provided for @tabTracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get tabTracks;

  /// No description provided for @tabTimer.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get tabTimer;

  /// No description provided for @tabSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get tabSessions;

  /// No description provided for @menuTitle.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menuTitle;

  /// No description provided for @menuProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get menuProfile;

  /// No description provided for @menuSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get menuSettings;

  /// No description provided for @menuLeaderboard.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard'**
  String get menuLeaderboard;

  /// No description provided for @menuAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get menuAbout;

  /// No description provided for @menuSignedOutName.
  ///
  /// In en, this message translates to:
  /// **'Your profile'**
  String get menuSignedOutName;

  /// No description provided for @tracksTitle.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get tracksTitle;

  /// No description provided for @tracksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No tracks yet'**
  String get tracksEmptyTitle;

  /// No description provided for @tracksEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Browse the catalog or draw your own start/finish line to get going.'**
  String get tracksEmptyBody;

  /// No description provided for @tracksSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search circuits'**
  String get tracksSearchHint;

  /// No description provided for @tracksSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get tracksSearchClear;

  /// No description provided for @tracksLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Loading circuits'**
  String get tracksLoadingTitle;

  /// No description provided for @tracksLoadingBody.
  ///
  /// In en, this message translates to:
  /// **'Fetching the track catalog. This happens once.'**
  String get tracksLoadingBody;

  /// No description provided for @tracksNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'No circuits match'**
  String get tracksNoMatchTitle;

  /// No description provided for @tracksNoMatchBody.
  ///
  /// In en, this message translates to:
  /// **'Try a different search, or clear the filters you\'ve set.'**
  String get tracksNoMatchBody;

  /// No description provided for @tracksLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sorted A–Z. Allow location access to sort by distance.'**
  String get tracksLocationUnavailable;

  /// No description provided for @tracksLocationDeniedForever.
  ///
  /// In en, this message translates to:
  /// **'Sorted A–Z. Location is turned off for Orion, so nearest-first isn\'t available.'**
  String get tracksLocationDeniedForever;

  /// No description provided for @tracksLocationAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow location'**
  String get tracksLocationAllow;

  /// No description provided for @tracksLocationSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get tracksLocationSettings;

  /// No description provided for @tracksSortFilterAction.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get tracksSortFilterAction;

  /// No description provided for @tracksSortFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get tracksSortFilterTitle;

  /// No description provided for @tracksFilterActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 filter} other{{count} filters}}'**
  String tracksFilterActiveCount(int count);

  /// No description provided for @tracksSortSection.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get tracksSortSection;

  /// No description provided for @tracksSortDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get tracksSortDistance;

  /// No description provided for @tracksSortAlphabetical.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get tracksSortAlphabetical;

  /// No description provided for @tracksSortAlphabeticalDescending.
  ///
  /// In en, this message translates to:
  /// **'Name (Z–A)'**
  String get tracksSortAlphabeticalDescending;

  /// No description provided for @tracksFilterCreatorSection.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get tracksFilterCreatorSection;

  /// No description provided for @tracksCreatorAll.
  ///
  /// In en, this message translates to:
  /// **'All tracks'**
  String get tracksCreatorAll;

  /// No description provided for @tracksCreatorMine.
  ///
  /// In en, this message translates to:
  /// **'My tracks'**
  String get tracksCreatorMine;

  /// No description provided for @tracksFilterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get tracksFilterClear;

  /// No description provided for @tracksFilterApply.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get tracksFilterApply;

  /// No description provided for @trackTypeCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get trackTypeCar;

  /// No description provided for @trackTypeKart.
  ///
  /// In en, this message translates to:
  /// **'Kart'**
  String get trackTypeKart;

  /// No description provided for @trackTypeRc.
  ///
  /// In en, this message translates to:
  /// **'RC'**
  String get trackTypeRc;

  /// No description provided for @trackConfigsSection.
  ///
  /// In en, this message translates to:
  /// **'Layouts'**
  String get trackConfigsSection;

  /// No description provided for @trackConfigDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get trackConfigDefault;

  /// No description provided for @trackConfigsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No layouts'**
  String get trackConfigsEmptyTitle;

  /// No description provided for @trackConfigsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This track has no configurations yet.'**
  String get trackConfigsEmptyBody;

  /// No description provided for @trackEditorAction.
  ///
  /// In en, this message translates to:
  /// **'Draw a track'**
  String get trackEditorAction;

  /// No description provided for @trackEditorNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Track name'**
  String get trackEditorNameLabel;

  /// No description provided for @trackEditorNameHint.
  ///
  /// In en, this message translates to:
  /// **'Summit Point'**
  String get trackEditorNameHint;

  /// No description provided for @trackEditorLayoutLabel.
  ///
  /// In en, this message translates to:
  /// **'Layout name'**
  String get trackEditorLayoutLabel;

  /// No description provided for @trackEditorLayoutHint.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get trackEditorLayoutHint;

  /// No description provided for @trackEditorToolStart.
  ///
  /// In en, this message translates to:
  /// **'Start line'**
  String get trackEditorToolStart;

  /// No description provided for @trackEditorToolSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get trackEditorToolSectors;

  /// No description provided for @trackEditorHintStartFirst.
  ///
  /// In en, this message translates to:
  /// **'Tap one edge of the start line.'**
  String get trackEditorHintStartFirst;

  /// No description provided for @trackEditorHintStartSecond.
  ///
  /// In en, this message translates to:
  /// **'Now tap the other edge.'**
  String get trackEditorHintStartSecond;

  /// No description provided for @trackEditorHintSectorFirst.
  ///
  /// In en, this message translates to:
  /// **'Tap one edge of a sector split.'**
  String get trackEditorHintSectorFirst;

  /// No description provided for @trackEditorHintSectorSecond.
  ///
  /// In en, this message translates to:
  /// **'Now tap the other edge.'**
  String get trackEditorHintSectorSecond;

  /// No description provided for @trackEditorNoLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Where are you?'**
  String get trackEditorNoLocationTitle;

  /// No description provided for @trackEditorNoLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Drawing a track needs a map of where you are, so Orion needs location access.'**
  String get trackEditorNoLocationBody;

  /// No description provided for @trackEditorToolFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish line'**
  String get trackEditorToolFinish;

  /// No description provided for @trackEditorHintFinishFirst.
  ///
  /// In en, this message translates to:
  /// **'Tap one edge of the finish line.'**
  String get trackEditorHintFinishFirst;

  /// No description provided for @trackEditorHintFinishSecond.
  ///
  /// In en, this message translates to:
  /// **'Now tap the other edge.'**
  String get trackEditorHintFinishSecond;

  /// No description provided for @trackEditorSelectHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a mark to select it, then drag to move it.'**
  String get trackEditorSelectHint;

  /// No description provided for @trackEditorDeleteMark.
  ///
  /// In en, this message translates to:
  /// **'Delete mark'**
  String get trackEditorDeleteMark;

  /// No description provided for @trackEditorNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get trackEditorNext;

  /// No description provided for @trackEditorSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get trackEditorSave;

  /// No description provided for @trackEditorUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo the last change'**
  String get trackEditorUndo;

  /// No description provided for @trackEditorZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get trackEditorZoomIn;

  /// No description provided for @trackEditorZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get trackEditorZoomOut;

  /// No description provided for @trackEditorHintStartPlaced.
  ///
  /// In en, this message translates to:
  /// **'Drag either post to adjust.'**
  String get trackEditorHintStartPlaced;

  /// No description provided for @trackEditorHintFinishPlaced.
  ///
  /// In en, this message translates to:
  /// **'Drag either post to adjust.'**
  String get trackEditorHintFinishPlaced;

  /// No description provided for @trackEditorDeleteMarkShort.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get trackEditorDeleteMarkShort;

  /// No description provided for @trackEditorMarkStart.
  ///
  /// In en, this message translates to:
  /// **'Start line'**
  String get trackEditorMarkStart;

  /// No description provided for @trackEditorMarkFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish line'**
  String get trackEditorMarkFinish;

  /// No description provided for @trackEditorMarkSplit.
  ///
  /// In en, this message translates to:
  /// **'Split {number}'**
  String trackEditorMarkSplit(int number);

  /// No description provided for @trackEditorStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String trackEditorStepOf(int current, int total);

  /// No description provided for @trackEditorStepDetails.
  ///
  /// In en, this message translates to:
  /// **'Name your track'**
  String get trackEditorStepDetails;

  /// No description provided for @trackEditorStepLayoutDetails.
  ///
  /// In en, this message translates to:
  /// **'Name this layout'**
  String get trackEditorStepLayoutDetails;

  /// No description provided for @trackEditorStepsProgress.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total} of drawing this track'**
  String trackEditorStepsProgress(int current, int total);

  /// No description provided for @trackEditorRestart.
  ///
  /// In en, this message translates to:
  /// **'Start this step again'**
  String get trackEditorRestart;

  /// No description provided for @trackEditorHintFinishChoice.
  ///
  /// In en, this message translates to:
  /// **'Most circuits finish where they start.'**
  String get trackEditorHintFinishChoice;

  /// No description provided for @trackEditorHintSectorsPlaced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One split placed.} other{{count} splits placed.}}'**
  String trackEditorHintSectorsPlaced(int count);

  /// No description provided for @trackEditorSameAsStart.
  ///
  /// In en, this message translates to:
  /// **'Same as start'**
  String get trackEditorSameAsStart;

  /// No description provided for @trackEditorPlaceFinish.
  ///
  /// In en, this message translates to:
  /// **'Place a line'**
  String get trackEditorPlaceFinish;

  /// No description provided for @trackEditorSaveTrack.
  ///
  /// In en, this message translates to:
  /// **'Save track'**
  String get trackEditorSaveTrack;

  /// No description provided for @trackEditorSaveLayout.
  ///
  /// In en, this message translates to:
  /// **'Save layout'**
  String get trackEditorSaveLayout;

  /// No description provided for @trackEditorVehicleLabel.
  ///
  /// In en, this message translates to:
  /// **'Vehicle type'**
  String get trackEditorVehicleLabel;

  /// No description provided for @trackEditorOutlineNote.
  ///
  /// In en, this message translates to:
  /// **'The track outline is drawn from your first lap here. Until then the map shows your lines.'**
  String get trackEditorOutlineNote;

  /// No description provided for @trackEditorSplitBadge.
  ///
  /// In en, this message translates to:
  /// **'S{number}'**
  String trackEditorSplitBadge(int number);

  /// No description provided for @trackMapNotDriven.
  ///
  /// In en, this message translates to:
  /// **'Not driven'**
  String get trackMapNotDriven;

  /// No description provided for @trackMapLegendStart.
  ///
  /// In en, this message translates to:
  /// **'Start — solid line'**
  String get trackMapLegendStart;

  /// No description provided for @trackMapLegendFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish — chequered band'**
  String get trackMapLegendFinish;

  /// No description provided for @trackMapLegendSector.
  ///
  /// In en, this message translates to:
  /// **'Sector — dashed, numbered'**
  String get trackMapLegendSector;

  /// No description provided for @trackMapOutlinePending.
  ///
  /// In en, this message translates to:
  /// **'The outline appears after your first lap here.'**
  String get trackMapOutlinePending;

  /// No description provided for @trackEditorTypesLabel.
  ///
  /// In en, this message translates to:
  /// **'Used for'**
  String get trackEditorTypesLabel;

  /// No description provided for @trackEditorDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Track details'**
  String get trackEditorDetailsTitle;

  /// No description provided for @trackEditorLayoutDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Layout details'**
  String get trackEditorLayoutDetailsTitle;

  /// No description provided for @trackEditorSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save that.'**
  String get trackEditorSaveFailed;

  /// No description provided for @trackEditorTrackSavedNoLayout.
  ///
  /// In en, this message translates to:
  /// **'The track was created, but its layout wasn\'t saved. Try again to add it.'**
  String get trackEditorTrackSavedNoLayout;

  /// No description provided for @trackEditTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit track'**
  String get trackEditTrackTitle;

  /// No description provided for @trackAddLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Add layout'**
  String get trackAddLayoutTitle;

  /// No description provided for @trackAddLayoutAction.
  ///
  /// In en, this message translates to:
  /// **'Add layout'**
  String get trackAddLayoutAction;

  /// No description provided for @trackDeleteTrackAction.
  ///
  /// In en, this message translates to:
  /// **'Delete track'**
  String get trackDeleteTrackAction;

  /// No description provided for @trackDeleteTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this track?'**
  String get trackDeleteTrackTitle;

  /// No description provided for @trackDeleteTrackBody.
  ///
  /// In en, this message translates to:
  /// **'The track and all of its layouts will be deleted.'**
  String get trackDeleteTrackBody;

  /// No description provided for @trackDeleteTrackConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get trackDeleteTrackConfirm;

  /// No description provided for @trackDeleteTrackFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete that track.'**
  String get trackDeleteTrackFailed;

  /// No description provided for @trackDeleteLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this layout?'**
  String get trackDeleteLayoutTitle;

  /// No description provided for @trackDeleteLayoutBody.
  ///
  /// In en, this message translates to:
  /// **'Sessions you recorded on it are kept.'**
  String get trackDeleteLayoutBody;

  /// No description provided for @trackDeleteLayoutFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete that layout.'**
  String get trackDeleteLayoutFailed;

  /// No description provided for @trackEditTrackAction.
  ///
  /// In en, this message translates to:
  /// **'Edit track'**
  String get trackEditTrackAction;

  /// No description provided for @trackEditorDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this track?'**
  String get trackEditorDiscardTitle;

  /// No description provided for @trackEditorDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing you\'ve drawn will be kept.'**
  String get trackEditorDiscardBody;

  /// No description provided for @trackEditorDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get trackEditorDiscardConfirm;

  /// No description provided for @trackSessionsSection.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get trackSessionsSection;

  /// No description provided for @trackSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions recorded on this track yet.'**
  String get trackSessionsEmpty;

  /// No description provided for @trackSessionsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String trackSessionsShowAll(int count);

  /// No description provided for @trackSessionsShowLatest.
  ///
  /// In en, this message translates to:
  /// **'Show only the latest'**
  String get trackSessionsShowLatest;

  /// No description provided for @trackMapSelect.
  ///
  /// In en, this message translates to:
  /// **'Use this layout'**
  String get trackMapSelect;

  /// No description provided for @trackMapOpenSemantics.
  ///
  /// In en, this message translates to:
  /// **'Preview {name} on the map'**
  String trackMapOpenSemantics(String name);

  /// No description provided for @trackMapEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to map'**
  String get trackMapEmptyTitle;

  /// No description provided for @trackMapEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This layout has no recorded geometry, so there\'s no outline to place on the map. You can still use it.'**
  String get trackMapEmptyBody;

  /// No description provided for @mapAttribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get mapAttribution;

  /// No description provided for @mapAttributionSemantics.
  ///
  /// In en, this message translates to:
  /// **'Open the OpenStreetMap copyright page'**
  String get mapAttributionSemantics;

  /// No description provided for @mapRecentre.
  ///
  /// In en, this message translates to:
  /// **'Frame the layout again'**
  String get mapRecentre;

  /// No description provided for @trackDistanceMiles.
  ///
  /// In en, this message translates to:
  /// **'{miles} mi'**
  String trackDistanceMiles(String miles);

  /// No description provided for @trackDistanceKilometres.
  ///
  /// In en, this message translates to:
  /// **'{kilometres} km'**
  String trackDistanceKilometres(String kilometres);

  /// No description provided for @trackLengthMiles.
  ///
  /// In en, this message translates to:
  /// **'{miles} mi'**
  String trackLengthMiles(String miles);

  /// No description provided for @trackLengthKilometres.
  ///
  /// In en, this message translates to:
  /// **'{kilometres} km'**
  String trackLengthKilometres(String kilometres);

  /// No description provided for @trackLengthFeet.
  ///
  /// In en, this message translates to:
  /// **'{feet} ft'**
  String trackLengthFeet(String feet);

  /// No description provided for @trackLengthMetres.
  ///
  /// In en, this message translates to:
  /// **'{metres} m'**
  String trackLengthMetres(String metres);

  /// No description provided for @sessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessionsTitle;

  /// No description provided for @sessionsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No sessions recorded'**
  String get sessionsEmptyTitle;

  /// No description provided for @sessionsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a track, connect your adapter and your first session will show up here.'**
  String get sessionsEmptyBody;

  /// No description provided for @sessionsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search track or layout'**
  String get sessionsSearchHint;

  /// No description provided for @sessionsSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get sessionsSearchClear;

  /// No description provided for @sessionsLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Loading sessions'**
  String get sessionsLoadingTitle;

  /// No description provided for @sessionsLoadingBody.
  ///
  /// In en, this message translates to:
  /// **'Fetching your session history. This happens once.'**
  String get sessionsLoadingBody;

  /// No description provided for @sessionsNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'No sessions match'**
  String get sessionsNoMatchTitle;

  /// No description provided for @sessionsNoMatchBody.
  ///
  /// In en, this message translates to:
  /// **'Try a different search, or clear the filters you\'ve set.'**
  String get sessionsNoMatchBody;

  /// No description provided for @sessionsRemoveSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this session?'**
  String get sessionsRemoveSheetTitle;

  /// No description provided for @sessionsRemoveSheetBody.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone.'**
  String sessionsRemoveSheetBody(String name);

  /// No description provided for @sessionsRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get sessionsRemoveConfirm;

  /// No description provided for @sessionsRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete that session. It\'s still there.'**
  String get sessionsRemoveFailed;

  /// No description provided for @sessionsSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a session to delete it'**
  String get sessionsSwipeHint;

  /// No description provided for @sessionsSortFilterAction.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get sessionsSortFilterAction;

  /// No description provided for @sessionsSortFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get sessionsSortFilterTitle;

  /// No description provided for @sessionsFilterActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 filter} other{{count} filters}}'**
  String sessionsFilterActiveCount(int count);

  /// No description provided for @sessionsSortSection.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sessionsSortSection;

  /// No description provided for @sessionsSortDate.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sessionsSortDate;

  /// No description provided for @sessionsSortDateAscending.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sessionsSortDateAscending;

  /// No description provided for @sessionsSortTrackName.
  ///
  /// In en, this message translates to:
  /// **'Track name (A–Z)'**
  String get sessionsSortTrackName;

  /// No description provided for @sessionsSortTrackNameDescending.
  ///
  /// In en, this message translates to:
  /// **'Track name (Z–A)'**
  String get sessionsSortTrackNameDescending;

  /// No description provided for @sessionsDateRangeSection.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get sessionsDateRangeSection;

  /// No description provided for @sessionsDateRangeAny.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get sessionsDateRangeAny;

  /// No description provided for @sessionsDateRangeLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get sessionsDateRangeLast7Days;

  /// No description provided for @sessionsDateRangeLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get sessionsDateRangeLast30Days;

  /// No description provided for @sessionsDateRangeThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get sessionsDateRangeThisYear;

  /// No description provided for @sessionsDateRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom range'**
  String get sessionsDateRangeCustom;

  /// No description provided for @sessionsDateRangeFromSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get sessionsDateRangeFromSheetTitle;

  /// No description provided for @sessionsDateRangeToSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get sessionsDateRangeToSheetTitle;

  /// No description provided for @sessionsFilterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get sessionsFilterClear;

  /// No description provided for @sessionsFilterApply.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get sessionsFilterApply;

  /// No description provided for @sessionsUnknownTrack.
  ///
  /// In en, this message translates to:
  /// **'Unknown track'**
  String get sessionsUnknownTrack;

  /// No description provided for @sessionsScoring.
  ///
  /// In en, this message translates to:
  /// **'Scoring…'**
  String get sessionsScoring;

  /// The sessions list's stand-in for a score when the server has given up scoring that session. The summary screen carries the explanation.
  ///
  /// In en, this message translates to:
  /// **'Not scored'**
  String get sessionsScoringStalled;

  /// No description provided for @sessionsGroupPending.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded yet'**
  String get sessionsGroupPending;

  /// No description provided for @sessionsGroupUndated.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get sessionsGroupUndated;

  /// No description provided for @sessionsPendingWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get sessionsPendingWaiting;

  /// No description provided for @sessionsPendingUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get sessionsPendingUploading;

  /// No description provided for @sessionsPendingProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get sessionsPendingProcessing;

  /// No description provided for @sessionsLapCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 lap} other{{count} laps}}'**
  String sessionsLapCount(int count);

  /// No description provided for @sessionsPendingSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded yet'**
  String get sessionsPendingSheetTitle;

  /// No description provided for @sessionsPendingSheetBody.
  ///
  /// In en, this message translates to:
  /// **'This session is saved on your phone. It\'ll upload on its own once you\'re back online.'**
  String get sessionsPendingSheetBody;

  /// No description provided for @sessionsPendingSheetFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Something about this recording the server wouldn\'t accept. Retrying may not help, but the session is still safely on your phone.'**
  String get sessionsPendingSheetFailedBody;

  /// No description provided for @sessionsPendingSheetProcessingBody.
  ///
  /// In en, this message translates to:
  /// **'Uploaded. It\'ll appear with your lap times once scoring finishes.'**
  String get sessionsPendingSheetProcessingBody;

  /// No description provided for @sessionsPendingRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded {date}'**
  String sessionsPendingRecorded(String date);

  /// No description provided for @sessionsPendingPoints.
  ///
  /// In en, this message translates to:
  /// **'{count} data points'**
  String sessionsPendingPoints(int count);

  /// No description provided for @sessionSummaryRatingSection.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get sessionSummaryRatingSection;

  /// No description provided for @sessionSummaryScoreOverall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get sessionSummaryScoreOverall;

  /// No description provided for @sessionSummaryScorePerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get sessionSummaryScorePerformance;

  /// No description provided for @sessionSummaryScoreConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get sessionSummaryScoreConsistency;

  /// No description provided for @sessionSummaryScoreHandling.
  ///
  /// In en, this message translates to:
  /// **'Handling'**
  String get sessionSummaryScoreHandling;

  /// No description provided for @sessionSummaryBestLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get sessionSummaryBestLap;

  /// No description provided for @sessionSummaryLapCount.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get sessionSummaryLapCount;

  /// No description provided for @sessionSummaryTotalTime.
  ///
  /// In en, this message translates to:
  /// **'Total time'**
  String get sessionSummaryTotalTime;

  /// No description provided for @sessionSummaryTopSpeed.
  ///
  /// In en, this message translates to:
  /// **'Top speed'**
  String get sessionSummaryTopSpeed;

  /// No description provided for @sessionSummaryTopSpeedMph.
  ///
  /// In en, this message translates to:
  /// **'{speed} mph'**
  String sessionSummaryTopSpeedMph(String speed);

  /// No description provided for @sessionSummaryTopSpeedKph.
  ///
  /// In en, this message translates to:
  /// **'{speed} km/h'**
  String sessionSummaryTopSpeedKph(String speed);

  /// No description provided for @sessionSummaryLapsSection.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get sessionSummaryLapsSection;

  /// No description provided for @sessionSummaryOptimalLap.
  ///
  /// In en, this message translates to:
  /// **'Optimal lap'**
  String get sessionSummaryOptimalLap;

  /// No description provided for @sessionSummaryOutLap.
  ///
  /// In en, this message translates to:
  /// **'Out lap'**
  String get sessionSummaryOutLap;

  /// No description provided for @sessionSummaryScoringTitle.
  ///
  /// In en, this message translates to:
  /// **'Scoring in progress'**
  String get sessionSummaryScoringTitle;

  /// No description provided for @sessionSummaryScoringBody.
  ///
  /// In en, this message translates to:
  /// **'Check back shortly — this can take a minute right after a session closes.'**
  String get sessionSummaryScoringBody;

  /// No description provided for @sessionSummaryScoringStalledTitle.
  ///
  /// In en, this message translates to:
  /// **'Scoring didn\'t finish'**
  String get sessionSummaryScoringStalledTitle;

  /// Shown instead of the scoring-in-progress state once the server has exhausted its retry attempts. There is no client-side retry, so this states the position rather than offering an action.
  ///
  /// In en, this message translates to:
  /// **'Your laps and telemetry are safe. Scoring stopped after several failed attempts.'**
  String get sessionSummaryScoringStalledBody;

  /// No description provided for @sessionSummaryUnscoredTitle.
  ///
  /// In en, this message translates to:
  /// **'No lap scoring'**
  String get sessionSummaryUnscoredTitle;

  /// Shown instead of the scoring-in-progress state on a session that will never be scored. The placeholder is a lowercase discipline name from sessionTypeLower*.
  ///
  /// In en, this message translates to:
  /// **'A {discipline} isn\'t timed against a start line, so there are no laps to score. The whole drive is below.'**
  String sessionSummaryUnscoredBody(String discipline);

  /// No description provided for @sessionSummaryLapNumber.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String sessionSummaryLapNumber(int number);

  /// No description provided for @analysisTitle.
  ///
  /// In en, this message translates to:
  /// **'Coaching'**
  String get analysisTitle;

  /// No description provided for @analysisAction.
  ///
  /// In en, this message translates to:
  /// **'Coaching'**
  String get analysisAction;

  /// No description provided for @analysisRunTitle.
  ///
  /// In en, this message translates to:
  /// **'Analyse this session'**
  String get analysisRunTitle;

  /// No description provided for @analysisRunBody.
  ///
  /// In en, this message translates to:
  /// **'Orion compares every sector of your quickest lap against your best, and names the one thing worth changing in each.'**
  String get analysisRunBody;

  /// No description provided for @analysisRun.
  ///
  /// In en, this message translates to:
  /// **'Analyse'**
  String get analysisRun;

  /// No description provided for @analysisLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading {count} points…'**
  String analysisLoading(int count);

  /// No description provided for @analysisEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to analyse yet'**
  String get analysisEmptyTitle;

  /// No description provided for @analysisEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This session has no completed racing laps with telemetry, so there\'s nothing to compare.'**
  String get analysisEmptyBody;

  /// No description provided for @analysisSubjectLap.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}, your quickest'**
  String analysisSubjectLap(int number);

  /// No description provided for @analysisReferenceBest.
  ///
  /// In en, this message translates to:
  /// **'vs your best through each sector'**
  String get analysisReferenceBest;

  /// No description provided for @analysisReferenceLap.
  ///
  /// In en, this message translates to:
  /// **'vs lap {number}'**
  String analysisReferenceLap(int number);

  /// No description provided for @analysisDerivedSectors.
  ///
  /// In en, this message translates to:
  /// **'This layout has no recorded split lines, so sectors are equal thirds of the lap rather than timing sectors.'**
  String get analysisDerivedSectors;

  /// No description provided for @analysisTotalOnPace.
  ///
  /// In en, this message translates to:
  /// **'On your best pace everywhere'**
  String get analysisTotalOnPace;

  /// No description provided for @analysisTotalBehind.
  ///
  /// In en, this message translates to:
  /// **'{delta} to find across the lap'**
  String analysisTotalBehind(String delta);

  /// No description provided for @analysisSector.
  ///
  /// In en, this message translates to:
  /// **'Sector {number}'**
  String analysisSector(int number);

  /// No description provided for @analysisChangeReference.
  ///
  /// In en, this message translates to:
  /// **'Compare against'**
  String get analysisChangeReference;

  /// No description provided for @analysisReferenceSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Compare against'**
  String get analysisReferenceSheetTitle;

  /// No description provided for @analysisReferenceNone.
  ///
  /// In en, this message translates to:
  /// **'Your best through each sector'**
  String get analysisReferenceNone;

  /// No description provided for @analysisReferenceNoneDetail.
  ///
  /// In en, this message translates to:
  /// **'The theoretical lap — every sector\'s quickest, whichever lap drove it'**
  String get analysisReferenceNoneDetail;

  /// No description provided for @analysisFactorBraking.
  ///
  /// In en, this message translates to:
  /// **'Braking'**
  String get analysisFactorBraking;

  /// No description provided for @analysisFactorCornering.
  ///
  /// In en, this message translates to:
  /// **'Cornering'**
  String get analysisFactorCornering;

  /// No description provided for @analysisFactorExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get analysisFactorExit;

  /// No description provided for @analysisFactorConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get analysisFactorConsistency;

  /// No description provided for @analysisFactorLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get analysisFactorLine;

  /// No description provided for @analysisBrakingBehind.
  ///
  /// In en, this message translates to:
  /// **'You\'re carrying less brake into this one — {yours}G against {reference}G. Brake later and harder, then release earlier.'**
  String analysisBrakingBehind(String yours, String reference);

  /// No description provided for @analysisBrakingAhead.
  ///
  /// In en, this message translates to:
  /// **'Braking is doing its job here, at {yours}G.'**
  String analysisBrakingAhead(String yours);

  /// No description provided for @analysisCorneringBehind.
  ///
  /// In en, this message translates to:
  /// **'You slowed to {yours} where your best held {reference}. Carry more speed through the middle.'**
  String analysisCorneringBehind(String yours, String reference);

  /// No description provided for @analysisCorneringAhead.
  ///
  /// In en, this message translates to:
  /// **'Mid-corner speed is holding up at {yours}.'**
  String analysisCorneringAhead(String yours);

  /// No description provided for @analysisExitBehind.
  ///
  /// In en, this message translates to:
  /// **'You left this one at {yours} against {reference}. Get back to power sooner.'**
  String analysisExitBehind(String yours, String reference);

  /// No description provided for @analysisExitAhead.
  ///
  /// In en, this message translates to:
  /// **'Exit speed is strong at {yours}.'**
  String analysisExitAhead(String yours);

  /// No description provided for @analysisConsistencyBehind.
  ///
  /// In en, this message translates to:
  /// **'Your times through here vary by {yours}. Repeat the same lap before chasing a faster one.'**
  String analysisConsistencyBehind(String yours);

  /// No description provided for @analysisConsistencyAhead.
  ///
  /// In en, this message translates to:
  /// **'You repeat this one well — {yours} spread.'**
  String analysisConsistencyAhead(String yours);

  /// No description provided for @analysisLineBehind.
  ///
  /// In en, this message translates to:
  /// **'Your line runs {yours} off the reference through here.'**
  String analysisLineBehind(String yours);

  /// No description provided for @analysisLineAhead.
  ///
  /// In en, this message translates to:
  /// **'The line matches the reference within {yours}.'**
  String analysisLineAhead(String yours);

  /// No description provided for @analysisNoDelta.
  ///
  /// In en, this message translates to:
  /// **'no time attributed'**
  String get analysisNoDelta;

  /// No description provided for @analysisInferredBraking.
  ///
  /// In en, this message translates to:
  /// **'Braking is inferred from deceleration, not read from the pedal. Steering, brake pressure and gear need a CAN bus, so nothing here reports them.'**
  String get analysisInferredBraking;

  /// No description provided for @lapPlaybackPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get lapPlaybackPlay;

  /// No description provided for @lapPlaybackPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get lapPlaybackPause;

  /// No description provided for @lapPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get lapPlaybackSpeed;

  /// No description provided for @lapPlaybackGap.
  ///
  /// In en, this message translates to:
  /// **'Gap'**
  String get lapPlaybackGap;

  /// No description provided for @lapPlaybackTimelineLabel.
  ///
  /// In en, this message translates to:
  /// **'Lap timeline'**
  String get lapPlaybackTimelineLabel;

  /// No description provided for @lapPlaybackEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No telemetry for this lap'**
  String get lapPlaybackEmptyTitle;

  /// No description provided for @lapPlaybackEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This lap doesn\'t have recorded position data to play back.'**
  String get lapPlaybackEmptyBody;

  /// No description provided for @lapPlaybackShowMap.
  ///
  /// In en, this message translates to:
  /// **'Show the map'**
  String get lapPlaybackShowMap;

  /// No description provided for @lapPlaybackShowGraph.
  ///
  /// In en, this message translates to:
  /// **'Show the graph'**
  String get lapPlaybackShowGraph;

  /// No description provided for @lapPlaybackChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get lapPlaybackChannels;

  /// No description provided for @lapPlaybackChannelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get lapPlaybackChannelsTitle;

  /// No description provided for @lapPlaybackChannelsMap.
  ///
  /// In en, this message translates to:
  /// **'Paint the map line'**
  String get lapPlaybackChannelsMap;

  /// No description provided for @lapPlaybackPresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get lapPlaybackPresets;

  /// No description provided for @lapPlaybackPresetHandling.
  ///
  /// In en, this message translates to:
  /// **'Handling'**
  String get lapPlaybackPresetHandling;

  /// No description provided for @lapPlaybackPresetPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get lapPlaybackPresetPower;

  /// No description provided for @lapPlaybackPresetEffort.
  ///
  /// In en, this message translates to:
  /// **'Engine effort'**
  String get lapPlaybackPresetEffort;

  /// No description provided for @lapPlaybackPresetTemperatures.
  ///
  /// In en, this message translates to:
  /// **'Temperatures'**
  String get lapPlaybackPresetTemperatures;

  /// No description provided for @lapPlaybackPresetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get lapPlaybackPresetUnavailable;

  /// No description provided for @lapPlaybackChannelsCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get lapPlaybackChannelsCustom;

  /// No description provided for @lapPlaybackChannelsCap.
  ///
  /// In en, this message translates to:
  /// **'Up to three at a time, so the traces stay readable.'**
  String get lapPlaybackChannelsCap;

  /// No description provided for @lapPlaybackChannelsFull.
  ///
  /// In en, this message translates to:
  /// **'That\'s three already. Turn one off to plot another.'**
  String get lapPlaybackChannelsFull;

  /// No description provided for @lapPlaybackMapNone.
  ///
  /// In en, this message translates to:
  /// **'Lap time'**
  String get lapPlaybackMapNone;

  /// No description provided for @lapPlaybackNoEngine.
  ///
  /// In en, this message translates to:
  /// **'This lap recorded no engine data. Pair an OBD-II adapter to log it.'**
  String get lapPlaybackNoEngine;

  /// No description provided for @lapPlaybackNoChannels.
  ///
  /// In en, this message translates to:
  /// **'Pick a channel to plot it here.'**
  String get lapPlaybackNoChannels;

  /// No description provided for @lapPlaybackChannelValue.
  ///
  /// In en, this message translates to:
  /// **'{value}{unit}'**
  String lapPlaybackChannelValue(String value, String unit);

  /// No description provided for @sessionTypeSection.
  ///
  /// In en, this message translates to:
  /// **'Discipline'**
  String get sessionTypeSection;

  /// No description provided for @sessionTypeCircuit.
  ///
  /// In en, this message translates to:
  /// **'Circuit'**
  String get sessionTypeCircuit;

  /// No description provided for @sessionTypeHillClimb.
  ///
  /// In en, this message translates to:
  /// **'Hill climb'**
  String get sessionTypeHillClimb;

  /// No description provided for @sessionTypeFreeDrive.
  ///
  /// In en, this message translates to:
  /// **'Free drive'**
  String get sessionTypeFreeDrive;

  /// No description provided for @sessionTypeDrag.
  ///
  /// In en, this message translates to:
  /// **'Drag'**
  String get sessionTypeDrag;

  /// No description provided for @sessionTypeLowerCircuit.
  ///
  /// In en, this message translates to:
  /// **'circuit session'**
  String get sessionTypeLowerCircuit;

  /// No description provided for @sessionTypeLowerHillClimb.
  ///
  /// In en, this message translates to:
  /// **'hill climb'**
  String get sessionTypeLowerHillClimb;

  /// No description provided for @sessionTypeLowerFreeDrive.
  ///
  /// In en, this message translates to:
  /// **'free drive'**
  String get sessionTypeLowerFreeDrive;

  /// No description provided for @sessionTypeLowerDrag.
  ///
  /// In en, this message translates to:
  /// **'drag run'**
  String get sessionTypeLowerDrag;

  /// No description provided for @timerUntimedBody.
  ///
  /// In en, this message translates to:
  /// **'No lap timing, basic data logging only.'**
  String get timerUntimedBody;

  /// No description provided for @lapTimerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No track selected'**
  String get lapTimerEmptyTitle;

  /// No description provided for @lapTimerEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a track and layout from the Tracks tab to start timing laps.'**
  String get lapTimerEmptyBody;

  /// No description provided for @lapTimerChangeTrack.
  ///
  /// In en, this message translates to:
  /// **'Change track'**
  String get lapTimerChangeTrack;

  /// No description provided for @lapTimerNoStartLine.
  ///
  /// In en, this message translates to:
  /// **'no start line recorded'**
  String get lapTimerNoStartLine;

  /// No description provided for @lapTimerNoStartLineTitle.
  ///
  /// In en, this message translates to:
  /// **'This layout can\'t be timed'**
  String get lapTimerNoStartLineTitle;

  /// No description provided for @lapTimerNoStartLineBody.
  ///
  /// In en, this message translates to:
  /// **'There\'s no recorded start/finish line for this layout, so the timer has nothing to trigger against.'**
  String get lapTimerNoStartLineBody;

  /// No description provided for @lapTimerStart.
  ///
  /// In en, this message translates to:
  /// **'Start session'**
  String get lapTimerStart;

  /// No description provided for @lapTimerPendingSection.
  ///
  /// In en, this message translates to:
  /// **'Not yet uploaded'**
  String get lapTimerPendingSection;

  /// No description provided for @lapTimerPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} laps, {samples} points'**
  String lapTimerPendingSubtitle(int count, int samples);

  /// The pending-upload line for a session with no lap timing, where the lap count would always read zero.
  ///
  /// In en, this message translates to:
  /// **'{samples} points'**
  String lapTimerPendingSubtitleUntimed(int samples);

  /// No description provided for @lapTimerUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get lapTimerUploading;

  /// No description provided for @lapTimerUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed — {reason}'**
  String lapTimerUploadFailed(String reason);

  /// No description provided for @lapTimerRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get lapTimerRetry;

  /// No description provided for @lapTimerDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this session?'**
  String get lapTimerDiscardTitle;

  /// No description provided for @lapTimerDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'This recording hasn\'t been uploaded. Discarding it can\'t be undone.'**
  String get lapTimerDiscardBody;

  /// No description provided for @lapTimerDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get lapTimerDiscardConfirm;

  /// No description provided for @timerReadyGps.
  ///
  /// In en, this message translates to:
  /// **'GPS'**
  String get timerReadyGps;

  /// No description provided for @timerReadyVehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get timerReadyVehicle;

  /// No description provided for @timerReadySection.
  ///
  /// In en, this message translates to:
  /// **'Device status'**
  String get timerReadySection;

  /// No description provided for @timerReadyPhoneGps.
  ///
  /// In en, this message translates to:
  /// **'Phone GPS'**
  String get timerReadyPhoneGps;

  /// No description provided for @timerReadyNotPaired.
  ///
  /// In en, this message translates to:
  /// **'Not paired'**
  String get timerReadyNotPaired;

  /// No description provided for @timerReadyAccuracyMetres.
  ///
  /// In en, this message translates to:
  /// **'±{metres} m'**
  String timerReadyAccuracyMetres(int metres);

  /// No description provided for @timerReadyAccuracyFeet.
  ///
  /// In en, this message translates to:
  /// **'±{feet} ft'**
  String timerReadyAccuracyFeet(int feet);

  /// No description provided for @timerReadySatellites.
  ///
  /// In en, this message translates to:
  /// **'{count} sats'**
  String timerReadySatellites(int count);

  /// No description provided for @timerReadyCharge.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String timerReadyCharge(int percent);

  /// No description provided for @timerTrackSection.
  ///
  /// In en, this message translates to:
  /// **'Selected track'**
  String get timerTrackSection;

  /// No description provided for @timerTrackPickAnother.
  ///
  /// In en, this message translates to:
  /// **'To time laps somewhere else, pick a track from the Tracks tab.'**
  String get timerTrackPickAnother;

  /// No description provided for @timerTrackNearbyTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re at {name}'**
  String timerTrackNearbyTitle(String name);

  /// No description provided for @timerTrackSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get timerTrackSwitch;

  /// No description provided for @timerTrackSuggested.
  ///
  /// In en, this message translates to:
  /// **'Nearest track'**
  String get timerTrackSuggested;

  /// No description provided for @timerTrackNotAtTrack.
  ///
  /// In en, this message translates to:
  /// **'No nearby tracks found'**
  String get timerTrackNotAtTrack;

  /// No description provided for @timerTrackDraw.
  ///
  /// In en, this message translates to:
  /// **'Create track?'**
  String get timerTrackDraw;

  /// No description provided for @timerTrackBestLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get timerTrackBestLap;

  /// No description provided for @timerFarTitle.
  ///
  /// In en, this message translates to:
  /// **'Location warning'**
  String get timerFarTitle;

  /// No description provided for @timerFarBody.
  ///
  /// In en, this message translates to:
  /// **'It looks like you\'re not at the circuit yet. Session data may be inaccurate.'**
  String timerFarBody(String name, String distance);

  /// No description provided for @timerFarStart.
  ///
  /// In en, this message translates to:
  /// **'Start anyway'**
  String get timerFarStart;

  /// No description provided for @timerStartWaitingFix.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a GPS fix…'**
  String get timerStartWaitingFix;

  /// No description provided for @timerPhoneGpsTitle.
  ///
  /// In en, this message translates to:
  /// **'Use your phone\'s GPS?'**
  String get timerPhoneGpsTitle;

  /// No description provided for @timerPhoneGpsBody.
  ///
  /// In en, this message translates to:
  /// **'Your {device} isn\'t sending anything right now. Your phone can time the session instead — it samples slower and less precisely, but it records.'**
  String timerPhoneGpsBody(String device);

  /// No description provided for @timerPhoneGpsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Use phone GPS'**
  String get timerPhoneGpsConfirm;

  /// No description provided for @timerPhoneGpsWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Finding you'**
  String get timerPhoneGpsWaitingTitle;

  /// No description provided for @timerPhoneGpsWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'Keep the phone where it can see the sky. The session starts as soon as there\'s a fix.'**
  String get timerPhoneGpsWaitingBody;

  /// No description provided for @timerPhoneGpsBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Orion needs location'**
  String get timerPhoneGpsBlockedTitle;

  /// No description provided for @timerPhoneGpsNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Orion needs background location access to record with the phone — a session keeps running with the screen off.'**
  String get timerPhoneGpsNeedsPermission;

  /// No description provided for @timerPhoneGpsNeedsService.
  ///
  /// In en, this message translates to:
  /// **'Location is switched off on this phone, so there\'s nothing to record from.'**
  String get timerPhoneGpsNeedsService;

  /// No description provided for @timerPhoneGpsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow location'**
  String get timerPhoneGpsAllow;

  /// No description provided for @timerPhoneGpsSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get timerPhoneGpsSettings;

  /// No description provided for @timerWarnTitle.
  ///
  /// In en, this message translates to:
  /// **'Start without your adapter?'**
  String get timerWarnTitle;

  /// No description provided for @timerWarnPhoneGps.
  ///
  /// In en, this message translates to:
  /// **'Your RaceBox isn\'t connected, so your phone\'s GPS will be used. It samples slower and less precisely.'**
  String get timerWarnPhoneGps;

  /// No description provided for @timerWarnNoVehicle.
  ///
  /// In en, this message translates to:
  /// **'Your vehicle adapter isn\'t connected, so engine channels won\'t be recorded. Lap times are unaffected.'**
  String get timerWarnNoVehicle;

  /// No description provided for @timerWarnStartAnyway.
  ///
  /// In en, this message translates to:
  /// **'Start anyway'**
  String get timerWarnStartAnyway;

  /// No description provided for @timerWarnFix.
  ///
  /// In en, this message translates to:
  /// **'Check the adapter'**
  String get timerWarnFix;

  /// No description provided for @stopwatchGpsAcquiring.
  ///
  /// In en, this message translates to:
  /// **'GPS…'**
  String get stopwatchGpsAcquiring;

  /// No description provided for @stopwatchGpsLost.
  ///
  /// In en, this message translates to:
  /// **'GPS lost'**
  String get stopwatchGpsLost;

  /// No description provided for @stopwatchOutLap.
  ///
  /// In en, this message translates to:
  /// **'Out lap — cross the line to start timing'**
  String get stopwatchOutLap;

  /// No description provided for @stopwatchLastLap.
  ///
  /// In en, this message translates to:
  /// **'Last lap'**
  String get stopwatchLastLap;

  /// No description provided for @stopwatchSessionBest.
  ///
  /// In en, this message translates to:
  /// **'Session best'**
  String get stopwatchSessionBest;

  /// No description provided for @stopwatchPersonalBest.
  ///
  /// In en, this message translates to:
  /// **'Personal best'**
  String get stopwatchPersonalBest;

  /// No description provided for @stopwatchDelta.
  ///
  /// In en, this message translates to:
  /// **'Delta'**
  String get stopwatchDelta;

  /// No description provided for @stopwatchCurrentLap.
  ///
  /// In en, this message translates to:
  /// **'Current lap'**
  String get stopwatchCurrentLap;

  /// No description provided for @stopwatchLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get stopwatchLap;

  /// No description provided for @stopwatchTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get stopwatchTotal;

  /// No description provided for @stopwatchStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopwatchStop;

  /// No description provided for @stopwatchEndConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'End this session?'**
  String get stopwatchEndConfirmTitle;

  /// No description provided for @stopwatchEndConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your laps so far will be saved and uploaded when you have a connection.'**
  String get stopwatchEndConfirmBody;

  /// No description provided for @stopwatchEndConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get stopwatchEndConfirmAction;

  /// No description provided for @stopwatchEndConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Keep driving'**
  String get stopwatchEndConfirmCancel;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileVehicleLabel.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get profileVehicleLabel;

  /// No description provided for @profileSessionHistory.
  ///
  /// In en, this message translates to:
  /// **'Session history'**
  String get profileSessionHistory;

  /// No description provided for @profileEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your profile'**
  String get profileEmptyTitle;

  /// No description provided for @profileEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add your name and a few details so your lap times have someone attached to them.'**
  String get profileEmptyBody;

  /// No description provided for @profileEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Create profile'**
  String get profileEmptyAction;

  /// No description provided for @profileCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create profile'**
  String get profileCreateTitle;

  /// No description provided for @profileEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditTitle;

  /// No description provided for @profileDetailsSection.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get profileDetailsSection;

  /// No description provided for @profileMeasurementsSection.
  ///
  /// In en, this message translates to:
  /// **'Demographics'**
  String get profileMeasurementsSection;

  /// No description provided for @profileDrivingSection.
  ///
  /// In en, this message translates to:
  /// **'Driving'**
  String get profileDrivingSection;

  /// No description provided for @profileUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get profileUsernameLabel;

  /// No description provided for @profileUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'How other drivers see you'**
  String get profileUsernameHint;

  /// No description provided for @profileFirstNameLabel.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get profileFirstNameLabel;

  /// No description provided for @profileLastNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get profileLastNameLabel;

  /// No description provided for @profileGenderLabel.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get profileGenderLabel;

  /// No description provided for @profileHeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get profileHeightLabel;

  /// No description provided for @profileWeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get profileWeightLabel;

  /// No description provided for @profileBirthdayLabel.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get profileBirthdayLabel;

  /// No description provided for @profileNotSetLabel.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get profileNotSetLabel;

  /// No description provided for @profilePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get profilePhotoLabel;

  /// No description provided for @profilePhotoSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile photo'**
  String get profilePhotoSheetTitle;

  /// No description provided for @profilePhotoTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get profilePhotoTakePhoto;

  /// No description provided for @profilePhotoChooseFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get profilePhotoChooseFromLibrary;

  /// No description provided for @profilePhotoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get profilePhotoRemove;

  /// No description provided for @profilePhotoDeviceOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device. It won\'t sync until photo hosting is set up.'**
  String get profilePhotoDeviceOnlyNotice;

  /// No description provided for @profilePhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'That photo couldn\'t be used. Check the app\'s camera and photo permissions.'**
  String get profilePhotoFailed;

  /// No description provided for @profileGenderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get profileGenderMale;

  /// No description provided for @profileGenderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get profileGenderFemale;

  /// No description provided for @profileGenderOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get profileGenderOther;

  /// No description provided for @profileGenderUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get profileGenderUnspecified;

  /// No description provided for @profileHeightSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Your height'**
  String get profileHeightSheetTitle;

  /// No description provided for @profileWeightSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Your weight'**
  String get profileWeightSheetTitle;

  /// No description provided for @profileBirthdaySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Your birthday'**
  String get profileBirthdaySheetTitle;

  /// No description provided for @profileGenderSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get profileGenderSheetTitle;

  /// No description provided for @unitFeetShort.
  ///
  /// In en, this message translates to:
  /// **'ft'**
  String get unitFeetShort;

  /// No description provided for @unitInchesShort.
  ///
  /// In en, this message translates to:
  /// **'in'**
  String get unitInchesShort;

  /// No description provided for @unitCentimetresShort.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get unitCentimetresShort;

  /// No description provided for @unitPoundsShort.
  ///
  /// In en, this message translates to:
  /// **'lb'**
  String get unitPoundsShort;

  /// No description provided for @unitKilogramsShort.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitKilogramsShort;

  /// No description provided for @profileHeightImperial.
  ///
  /// In en, this message translates to:
  /// **'{feet}′ {inches}″'**
  String profileHeightImperial(int feet, int inches);

  /// No description provided for @profileHeightMetric.
  ///
  /// In en, this message translates to:
  /// **'{centimetres} cm'**
  String profileHeightMetric(int centimetres);

  /// No description provided for @profileWeightImperial.
  ///
  /// In en, this message translates to:
  /// **'{pounds} lb'**
  String profileWeightImperial(int pounds);

  /// No description provided for @profileWeightMetric.
  ///
  /// In en, this message translates to:
  /// **'{kilograms} kg'**
  String profileWeightMetric(int kilograms);

  /// No description provided for @validationUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Pick a username'**
  String get validationUsernameRequired;

  /// No description provided for @validationUsernameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 3 characters'**
  String get validationUsernameTooShort;

  /// No description provided for @validationUsernameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Use 30 characters or fewer'**
  String get validationUsernameTooLong;

  /// No description provided for @validationFirstNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your first name'**
  String get validationFirstNameRequired;

  /// No description provided for @validationLastNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your last name'**
  String get validationLastNameRequired;

  /// No description provided for @profileSavedNotice.
  ///
  /// In en, this message translates to:
  /// **'Profile saved.'**
  String get profileSavedNotice;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @gpsSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'GPS'**
  String get gpsSourceTitle;

  /// No description provided for @gpsSourceIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose which receiver a session records from.'**
  String get gpsSourceIntro;

  /// No description provided for @gpsSourceNoRaceBoxTitle.
  ///
  /// In en, this message translates to:
  /// **'No RaceBox paired'**
  String get gpsSourceNoRaceBoxTitle;

  /// No description provided for @gpsSourceNoRaceBoxBody.
  ///
  /// In en, this message translates to:
  /// **'Pair one to improve GPS accuracy.'**
  String get gpsSourceNoRaceBoxBody;

  /// No description provided for @gpsSourcePhoneRate.
  ///
  /// In en, this message translates to:
  /// **'1 Hz'**
  String get gpsSourcePhoneRate;

  /// No description provided for @gpsSourceRaceBoxRate.
  ///
  /// In en, this message translates to:
  /// **'25 Hz'**
  String get gpsSourceRaceBoxRate;

  /// No description provided for @gpsStatusAcquiring.
  ///
  /// In en, this message translates to:
  /// **'Acquiring'**
  String get gpsStatusAcquiring;

  /// No description provided for @gpsStatusWeakFix.
  ///
  /// In en, this message translates to:
  /// **'Weak fix'**
  String get gpsStatusWeakFix;

  /// No description provided for @gpsStatusNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get gpsStatusNotConnected;

  /// No description provided for @gpsAccuracyLabel.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get gpsAccuracyLabel;

  /// No description provided for @gpsSatellitesLabel.
  ///
  /// In en, this message translates to:
  /// **'Satellites'**
  String get gpsSatellitesLabel;

  /// No description provided for @gpsFixLabel.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get gpsFixLabel;

  /// No description provided for @gpsFixThreeD.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get gpsFixThreeD;

  /// No description provided for @gpsFixTwoD.
  ///
  /// In en, this message translates to:
  /// **'2D'**
  String get gpsFixTwoD;

  /// No description provided for @gpsValueUnknown.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get gpsValueUnknown;

  /// No description provided for @gpsSignalSemantics.
  ///
  /// In en, this message translates to:
  /// **'Signal {lit} of {total}'**
  String gpsSignalSemantics(int lit, int total);

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'Match system'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsUnits.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get settingsUnits;

  /// No description provided for @settingsUnitsImperial.
  ///
  /// In en, this message translates to:
  /// **'Imperial · mph, ft, lb'**
  String get settingsUnitsImperial;

  /// No description provided for @settingsUnitsMetric.
  ///
  /// In en, this message translates to:
  /// **'Metric · km/h, cm, kg'**
  String get settingsUnitsMetric;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAccountEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsAccountEmailLabel;

  /// No description provided for @settingsChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// No description provided for @settingsChangePasswordSentTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your inbox'**
  String get settingsChangePasswordSentTitle;

  /// No description provided for @settingsChangePasswordSentBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email} to set a new password.'**
  String settingsChangePasswordSentBody(String email);

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsDeleteAccountSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get settingsDeleteAccountSheetTitle;

  /// No description provided for @settingsDeleteAccountSheetBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes your account.'**
  String get settingsDeleteAccountSheetBody;

  /// No description provided for @settingsDeleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDeleteAccountConfirm;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAboutLegalNotice.
  ///
  /// In en, this message translates to:
  /// **'Legal Notice'**
  String get settingsAboutLegalNotice;

  /// No description provided for @settingsAboutTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get settingsAboutTermsOfService;

  /// No description provided for @settingsAboutPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingsAboutPrivacyPolicy;

  /// No description provided for @settingsAboutCaliforniaPrivacyNotice.
  ///
  /// In en, this message translates to:
  /// **'California Privacy Notice'**
  String get settingsAboutCaliforniaPrivacyNotice;

  /// No description provided for @settingsAboutLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open that link.'**
  String get settingsAboutLinkFailed;

  /// No description provided for @settingsAboutVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'V{version}-{buildNumber}'**
  String settingsAboutVersionLabel(String version, String buildNumber);

  /// No description provided for @sessionExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get sessionExportAction;

  /// No description provided for @sessionExportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing export…'**
  String get sessionExportPreparing;

  /// No description provided for @sessionExportProgress.
  ///
  /// In en, this message translates to:
  /// **'{count} samples'**
  String sessionExportProgress(int count);

  /// No description provided for @sessionExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export this session.'**
  String get sessionExportFailed;

  /// No description provided for @devicesTitle.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get devicesTitle;

  /// No description provided for @devicesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No devices paired'**
  String get devicesEmptyTitle;

  /// No description provided for @devicesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pair a RaceBox or OBD-II adapter to log more than your phone can see on its own.'**
  String get devicesEmptyBody;

  /// No description provided for @devicesAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add device'**
  String get devicesAddAction;

  /// No description provided for @devicesStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get devicesStatusConnected;

  /// No description provided for @devicesStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get devicesStatusConnecting;

  /// No description provided for @devicesStatusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get devicesStatusDisconnected;

  /// No description provided for @devicesBatteryLabel.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get devicesBatteryLabel;

  /// No description provided for @devicesBatteryPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String devicesBatteryPercent(int percent);

  /// No description provided for @devicesBatteryChargingDetail.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get devicesBatteryChargingDetail;

  /// No description provided for @devicesBatteryLowHint.
  ///
  /// In en, this message translates to:
  /// **'Charge this before your next session.'**
  String get devicesBatteryLowHint;

  /// No description provided for @devicesRemoveSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this device?'**
  String get devicesRemoveSheetTitle;

  /// No description provided for @devicesRemoveSheetBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be unpaired from your account. You can add it again at any time.'**
  String devicesRemoveSheetBody(String name);

  /// No description provided for @devicesRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get devicesRemoveConfirm;

  /// No description provided for @devicesRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove that device.'**
  String get devicesRemoveFailed;

  /// No description provided for @devicesPendingSync.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get devicesPendingSync;

  /// No description provided for @devicesQueueRejected.
  ///
  /// In en, this message translates to:
  /// **'A change you made offline was refused: {reason}'**
  String devicesQueueRejected(String reason);

  /// No description provided for @devicesTypeRaceBoxMini.
  ///
  /// In en, this message translates to:
  /// **'RaceBox Mini'**
  String get devicesTypeRaceBoxMini;

  /// No description provided for @devicesTypeVeepeak.
  ///
  /// In en, this message translates to:
  /// **'VEEPEAK'**
  String get devicesTypeVeepeak;

  /// No description provided for @devicesTypeRaceBoxMicro.
  ///
  /// In en, this message translates to:
  /// **'RaceBox Micro'**
  String get devicesTypeRaceBoxMicro;

  /// No description provided for @devicesTypeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unsupported device'**
  String get devicesTypeUnknown;

  /// No description provided for @devicesRoleRaceBoxMini.
  ///
  /// In en, this message translates to:
  /// **'GPS lap timer'**
  String get devicesRoleRaceBoxMini;

  /// No description provided for @devicesRoleVeepeak.
  ///
  /// In en, this message translates to:
  /// **'OBD-II adapter'**
  String get devicesRoleVeepeak;

  /// No description provided for @devicesConnectAction.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get devicesConnectAction;

  /// No description provided for @devicesDisconnectAction.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get devicesDisconnectAction;

  /// Row that starts the pairing flow for a kind of hardware nothing is paired for yet.
  ///
  /// In en, this message translates to:
  /// **'Pair {name}'**
  String devicesPairAction(String name);

  /// No description provided for @devicesInfoAction.
  ///
  /// In en, this message translates to:
  /// **'Device info'**
  String get devicesInfoAction;

  /// No description provided for @devicesRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove device'**
  String get devicesRemoveAction;

  /// No description provided for @devicesInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Device Info'**
  String get devicesInfoTitle;

  /// No description provided for @devicesNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get devicesNameLabel;

  /// No description provided for @devicesStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get devicesStatusLabel;

  /// No description provided for @devicesGpsSignalLabel.
  ///
  /// In en, this message translates to:
  /// **'GPS signal'**
  String get devicesGpsSignalLabel;

  /// No description provided for @devicesSerialNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Serial number'**
  String get devicesSerialNumberLabel;

  /// No description provided for @devicesModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get devicesModelLabel;

  /// No description provided for @devicesFirmwareLabel.
  ///
  /// In en, this message translates to:
  /// **'Firmware revision'**
  String get devicesFirmwareLabel;

  /// No description provided for @devicesHardwareLabel.
  ///
  /// In en, this message translates to:
  /// **'Hardware revision'**
  String get devicesHardwareLabel;

  /// No description provided for @devicesManufacturerLabel.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get devicesManufacturerLabel;

  /// No description provided for @devicesDeviceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get devicesDeviceIdLabel;

  /// No description provided for @devicesValuePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'--'**
  String get devicesValuePlaceholder;

  /// No description provided for @bluetoothOffSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off'**
  String get bluetoothOffSheetTitle;

  /// No description provided for @bluetoothOffSheetBody.
  ///
  /// In en, this message translates to:
  /// **'Orion needs Bluetooth to reach your timing hardware. Turn it on in Settings, then try again.'**
  String get bluetoothOffSheetBody;

  /// No description provided for @bluetoothAccessSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth access is off'**
  String get bluetoothAccessSheetTitle;

  /// No description provided for @bluetoothAccessSheetBody.
  ///
  /// In en, this message translates to:
  /// **'Orion needs Bluetooth access to find your hardware. You can turn it back on in Settings.'**
  String get bluetoothAccessSheetBody;

  /// No description provided for @bluetoothUnsupportedSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'No Bluetooth here'**
  String get bluetoothUnsupportedSheetTitle;

  /// No description provided for @bluetoothSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get bluetoothSettingsAction;

  /// No description provided for @pairingTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a device'**
  String get pairingTitle;

  /// No description provided for @pairingScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair device'**
  String get pairingScanTitle;

  /// No description provided for @pairingPickTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'What are you pairing?'**
  String get pairingPickTypeTitle;

  /// No description provided for @pairingScanningLabel.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get pairingScanningLabel;

  /// No description provided for @pairingScanDoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Scan finished'**
  String get pairingScanDoneLabel;

  /// No description provided for @pairingRescanAction.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get pairingRescanAction;

  /// No description provided for @pairingSearchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Looking for devices'**
  String get pairingSearchingTitle;

  /// No description provided for @pairingSearchingBody.
  ///
  /// In en, this message translates to:
  /// **'Keep the device powered on and within a few meters.'**
  String get pairingSearchingBody;

  /// No description provided for @pairingNoDevicesTitle.
  ///
  /// In en, this message translates to:
  /// **'No devices found'**
  String get pairingNoDevicesTitle;

  /// No description provided for @pairingNoDevicesBody.
  ///
  /// In en, this message translates to:
  /// **'Check if the device is powered on and nearby, then scan again.'**
  String get pairingNoDevicesBody;

  /// No description provided for @pairingConnectingLabel.
  ///
  /// In en, this message translates to:
  /// **'Connecting to {name}…'**
  String pairingConnectingLabel(String name);

  /// No description provided for @pairingAlreadyPaired.
  ///
  /// In en, this message translates to:
  /// **'That device is already paired.'**
  String get pairingAlreadyPaired;

  /// No description provided for @pairingTypeAlreadyPaired.
  ///
  /// In en, this message translates to:
  /// **'You already have one of these paired. Remove it first.'**
  String get pairingTypeAlreadyPaired;

  /// No description provided for @devicesAlreadyPaired.
  ///
  /// In en, this message translates to:
  /// **'Already paired'**
  String get devicesAlreadyPaired;

  /// No description provided for @pairingSignalLabel.
  ///
  /// In en, this message translates to:
  /// **'{rssi} dBm'**
  String pairingSignalLabel(int rssi);

  /// No description provided for @pairingComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Support for this device is coming soon.'**
  String get pairingComingSoon;

  /// No description provided for @obdTitle.
  ///
  /// In en, this message translates to:
  /// **'OBD-II'**
  String get obdTitle;

  /// No description provided for @obdChannelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Engine channels'**
  String get obdChannelsTitle;

  /// No description provided for @obdNoAdapterBody.
  ///
  /// In en, this message translates to:
  /// **'Pair an OBD-II adapter to log engine data alongside your laps.'**
  String get obdNoAdapterBody;

  /// No description provided for @obdChannelsIntro.
  ///
  /// In en, this message translates to:
  /// **'Channels are read one at a time over the adapter, so fewer of them means each is read more often.'**
  String get obdChannelsIntro;

  /// No description provided for @obdAdapterNotPaired.
  ///
  /// In en, this message translates to:
  /// **'No adapter paired'**
  String get obdAdapterNotPaired;

  /// No description provided for @obdAdapterNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get obdAdapterNotConnected;

  /// No description provided for @obdChannelsOnLabel.
  ///
  /// In en, this message translates to:
  /// **'Channels on'**
  String get obdChannelsOnLabel;

  /// No description provided for @obdChannelsOnValue.
  ///
  /// In en, this message translates to:
  /// **'{on}/{total}'**
  String obdChannelsOnValue(int on, int total);

  /// No description provided for @obdChannelReading.
  ///
  /// In en, this message translates to:
  /// **'{value} {unit}'**
  String obdChannelReading(String value, String unit);

  /// No description provided for @obdChannelEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit {channel}'**
  String obdChannelEdit(String channel);

  /// No description provided for @obdChannelsStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get obdChannelsStandard;

  /// No description provided for @obdChannelsCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get obdChannelsCustom;

  /// No description provided for @obdChannelsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a channel'**
  String get obdChannelsAdd;

  /// No description provided for @obdChannelsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one channel and your next session will log it alongside your laps.'**
  String get obdChannelsEmptyBody;

  /// No description provided for @obdChannelsRetired.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get obdChannelsRetired;

  /// No description provided for @obdChannelsRetiredHint.
  ///
  /// In en, this message translates to:
  /// **'Your car did not answer the channels marked \"No answer\". They will be empty in an export.'**
  String get obdChannelsRetiredHint;

  /// No description provided for @obdChannelDetail.
  ///
  /// In en, this message translates to:
  /// **'{request} · {unit}'**
  String obdChannelDetail(String request, String unit);

  /// No description provided for @obdChannelName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get obdChannelName;

  /// No description provided for @obdChannelNameHint.
  ///
  /// In en, this message translates to:
  /// **'Boost (psi)'**
  String get obdChannelNameHint;

  /// No description provided for @obdChannelNameHelp.
  ///
  /// In en, this message translates to:
  /// **'This becomes the column heading in an exported file.'**
  String get obdChannelNameHelp;

  /// No description provided for @obdChannelUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get obdChannelUnit;

  /// No description provided for @obdChannelMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get obdChannelMode;

  /// No description provided for @obdChannelPid.
  ///
  /// In en, this message translates to:
  /// **'PID'**
  String get obdChannelPid;

  /// No description provided for @obdChannelPidHint.
  ///
  /// In en, this message translates to:
  /// **'1E1C'**
  String get obdChannelPidHint;

  /// No description provided for @obdChannelBytes.
  ///
  /// In en, this message translates to:
  /// **'Bytes'**
  String get obdChannelBytes;

  /// No description provided for @obdChannelSigned.
  ///
  /// In en, this message translates to:
  /// **'Signed'**
  String get obdChannelSigned;

  /// No description provided for @obdChannelScale.
  ///
  /// In en, this message translates to:
  /// **'Scale'**
  String get obdChannelScale;

  /// No description provided for @obdChannelOffset.
  ///
  /// In en, this message translates to:
  /// **'Offset'**
  String get obdChannelOffset;

  /// No description provided for @obdChannelHeader.
  ///
  /// In en, this message translates to:
  /// **'ECU header'**
  String get obdChannelHeader;

  /// No description provided for @obdChannelHeaderHint.
  ///
  /// In en, this message translates to:
  /// **'7E0, optional'**
  String get obdChannelHeaderHint;

  /// No description provided for @obdChannelFormulaHelp.
  ///
  /// In en, this message translates to:
  /// **'Value = raw × scale + offset. A formula written (A×256+B)÷8 − 48 is 2 bytes, scale 0.125, offset −48.'**
  String get obdChannelFormulaHelp;

  /// No description provided for @obdChannelSave.
  ///
  /// In en, this message translates to:
  /// **'Save channel'**
  String get obdChannelSave;

  /// No description provided for @obdChannelTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get obdChannelTest;

  /// No description provided for @obdChannelTestReading.
  ///
  /// In en, this message translates to:
  /// **'Reading {value}{unit}'**
  String obdChannelTestReading(String value, String unit);

  /// No description provided for @obdChannelTestNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer. Check the PID, and that the ignition is on.'**
  String get obdChannelTestNoAnswer;

  /// No description provided for @obdChannelTestNoAdapter.
  ///
  /// In en, this message translates to:
  /// **'Pair an OBD-II adapter first.'**
  String get obdChannelTestNoAdapter;

  /// No description provided for @obdChannelInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Give the channel a name.'**
  String get obdChannelInvalidName;

  /// No description provided for @obdChannelInvalidPid.
  ///
  /// In en, this message translates to:
  /// **'A PID is whole bytes of hex, like 0C or 1E1C.'**
  String get obdChannelInvalidPid;

  /// No description provided for @obdChannelInvalidNumber.
  ///
  /// In en, this message translates to:
  /// **'That is not a number.'**
  String get obdChannelInvalidNumber;

  /// No description provided for @obdChannelDuplicateName.
  ///
  /// In en, this message translates to:
  /// **'A channel already uses that name.'**
  String get obdChannelDuplicateName;

  /// Crossing-detector scaffolding on the running timer. Debug builds only — not shipped copy, and not worth translating.
  ///
  /// In en, this message translates to:
  /// **'{metres} m to line'**
  String stopwatchDebugDistance(String metres);

  /// Debug scaffolding. See stopwatchDebugDistance.
  ///
  /// In en, this message translates to:
  /// **'{crossings} crossings · lap {lap}'**
  String stopwatchDebugCounts(int crossings, int lap);

  /// Debug scaffolding. See stopwatchDebugDistance.
  ///
  /// In en, this message translates to:
  /// **'{speed} mph · ±{accuracy} m'**
  String stopwatchDebugFix(String speed, String accuracy);

  /// Debug scaffolding. See stopwatchDebugDistance.
  ///
  /// In en, this message translates to:
  /// **'last crossing {time}'**
  String stopwatchDebugLastCrossing(String time);

  /// Debug scaffolding. See stopwatchDebugDistance.
  ///
  /// In en, this message translates to:
  /// **'{metres} m every {seconds} s'**
  String stopwatchDebugStride(String metres, String seconds);

  /// Debug scaffolding. See stopwatchDebugDistance.
  ///
  /// In en, this message translates to:
  /// **'at {latitude}, {longitude}'**
  String stopwatchDebugCrossedAt(String latitude, String longitude);

  /// No description provided for @stopwatchDebugAwaitingFix.
  ///
  /// In en, this message translates to:
  /// **'waiting for the first fix'**
  String get stopwatchDebugAwaitingFix;

  /// No description provided for @stopwatchDebugCrossed.
  ///
  /// In en, this message translates to:
  /// **'CROSSED'**
  String get stopwatchDebugCrossed;

  /// No description provided for @stopwatchDebugFirstFix.
  ///
  /// In en, this message translates to:
  /// **'first fix — no segment yet'**
  String get stopwatchDebugFirstFix;

  /// No description provided for @stopwatchDebugOutOfOrder.
  ///
  /// In en, this message translates to:
  /// **'fix out of order'**
  String get stopwatchDebugOutOfOrder;

  /// No description provided for @stopwatchDebugInaccurate.
  ///
  /// In en, this message translates to:
  /// **'fix too inaccurate to judge'**
  String get stopwatchDebugInaccurate;

  /// No description provided for @stopwatchDebugTooSlow.
  ///
  /// In en, this message translates to:
  /// **'below the minimum speed'**
  String get stopwatchDebugTooSlow;

  /// No description provided for @stopwatchDebugNoIntersection.
  ///
  /// In en, this message translates to:
  /// **'not across the line'**
  String get stopwatchDebugNoIntersection;

  /// No description provided for @stopwatchDebugTooSoon.
  ///
  /// In en, this message translates to:
  /// **'too soon after the last crossing'**
  String get stopwatchDebugTooSoon;

  /// No description provided for @stopwatchDebugWrongWay.
  ///
  /// In en, this message translates to:
  /// **'crossed the wrong way'**
  String get stopwatchDebugWrongWay;

  /// No description provided for @scorePace.
  ///
  /// In en, this message translates to:
  /// **'Pace'**
  String get scorePace;

  /// No description provided for @scoreConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get scoreConsistency;

  /// No description provided for @scoreControl.
  ///
  /// In en, this message translates to:
  /// **'Control'**
  String get scoreControl;

  /// No description provided for @scoreImprovement.
  ///
  /// In en, this message translates to:
  /// **'Improvement'**
  String get scoreImprovement;

  /// No description provided for @scoreOverall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get scoreOverall;

  /// No description provided for @scoresSection.
  ///
  /// In en, this message translates to:
  /// **'Scores'**
  String get scoresSection;

  /// No description provided for @scoresBreakdownSection.
  ///
  /// In en, this message translates to:
  /// **'Breakdown'**
  String get scoresBreakdownSection;

  /// Screen-reader label for one score bar.
  ///
  /// In en, this message translates to:
  /// **'{score} out of 10'**
  String scoreValue(String score);

  /// No description provided for @scoreUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not scored'**
  String get scoreUnavailable;

  /// No description provided for @scoreVersionLegacy.
  ///
  /// In en, this message translates to:
  /// **'Scored by an earlier version of Orion. The numbers are not comparable with newer sessions.'**
  String get scoreVersionLegacy;

  /// No description provided for @scoresInfoLabel.
  ///
  /// In en, this message translates to:
  /// **'Score details'**
  String get scoresInfoLabel;

  /// No description provided for @scoresInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'How scores are calculated'**
  String get scoresInfoTitle;

  /// No description provided for @scoresInfoBody.
  ///
  /// In en, this message translates to:
  /// **'What each score measures.'**
  String get scoresInfoBody;

  /// No description provided for @scoresInfoPaceBody.
  ///
  /// In en, this message translates to:
  /// **'How fast you were, compared to your own best clean lap at this track. Matching it scores in the middle; beating it scores higher, falling short scores lower. Needs a reference lap at this track first.'**
  String get scoresInfoPaceBody;

  /// No description provided for @scoresInfoConsistencyBody.
  ///
  /// In en, this message translates to:
  /// **'How repeatable your lap times were across the session. Tight, similar laps score high; laps that vary a lot score lower. Needs a few clean laps first.'**
  String get scoresInfoConsistencyBody;

  /// No description provided for @scoresInfoControlBody.
  ///
  /// In en, this message translates to:
  /// **'How much of your car\'s grip you used, and how smoothly. Rewards clean, confident inputs over jerky or overly cautious ones. The only score a free drive can earn.'**
  String get scoresInfoControlBody;

  /// No description provided for @scoresInfoImprovementBody.
  ///
  /// In en, this message translates to:
  /// **'Whether you got faster as the session went on. Just as achievable for a driver still learning a track as for a fast, consistent one.'**
  String get scoresInfoImprovementBody;

  /// No description provided for @scoreReasonNoLaps.
  ///
  /// In en, this message translates to:
  /// **'Not applicable to a free drive'**
  String get scoreReasonNoLaps;

  /// Consistency needs 3, Improvement 4.
  ///
  /// In en, this message translates to:
  /// **'Needs at least {count} clean laps'**
  String scoreReasonInsufficientLaps(int count);

  /// No description provided for @scoreReasonInsufficientLapsGeneric.
  ///
  /// In en, this message translates to:
  /// **'Not enough clean laps'**
  String get scoreReasonInsufficientLapsGeneric;

  /// No description provided for @scoreReasonInsufficientSamples.
  ///
  /// In en, this message translates to:
  /// **'Not enough telemetry'**
  String get scoreReasonInsufficientSamples;

  /// No description provided for @scoreReasonNoReference.
  ///
  /// In en, this message translates to:
  /// **'No personal best here yet'**
  String get scoreReasonNoReference;

  /// No description provided for @scoreReasonNoGripEnvelope.
  ///
  /// In en, this message translates to:
  /// **'Not enough cornering data'**
  String get scoreReasonNoGripEnvelope;

  /// No description provided for @scoreReasonLowConfidence.
  ///
  /// In en, this message translates to:
  /// **'Recording quality too low for an overall score'**
  String get scoreReasonLowConfidence;

  /// No description provided for @scoreReasonNoSubscores.
  ///
  /// In en, this message translates to:
  /// **'Not enough data to score this session'**
  String get scoreReasonNoSubscores;

  /// No description provided for @scoreReasonUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not enough data for this one'**
  String get scoreReasonUnknown;

  /// The headline pairing: the lap the segments say was available.
  ///
  /// In en, this message translates to:
  /// **'You had a {theoretical} in you'**
  String summaryTheoreticalTitle(String theoretical);

  /// No description provided for @summaryTheoreticalBody.
  ///
  /// In en, this message translates to:
  /// **'You drove {actual} — {gap}s away, spread across the lap.'**
  String summaryTheoreticalBody(String actual, String gap);

  /// No description provided for @summaryTheoreticalLabel.
  ///
  /// In en, this message translates to:
  /// **'Theoretical best'**
  String get summaryTheoreticalLabel;

  /// No description provided for @summaryActualLabel.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get summaryActualLabel;

  /// theoretical_best / best_lap: can the driver string it together.
  ///
  /// In en, this message translates to:
  /// **'{percent}% executed'**
  String summaryExecution(String percent);

  /// No description provided for @freeDriveTitle.
  ///
  /// In en, this message translates to:
  /// **'Free drive'**
  String get freeDriveTitle;

  /// No description provided for @freeDriveBody.
  ///
  /// In en, this message translates to:
  /// **'No laps to time, so there is nothing to score against. Here is the drive.'**
  String get freeDriveBody;

  /// No description provided for @freeDriveDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get freeDriveDistance;

  /// No description provided for @freeDriveDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get freeDriveDuration;

  /// No description provided for @freeDrivePeakG.
  ///
  /// In en, this message translates to:
  /// **'Peak G'**
  String get freeDrivePeakG;

  /// No description provided for @opportunitiesSection.
  ///
  /// In en, this message translates to:
  /// **'Where the time is'**
  String get opportunitiesSection;

  /// No description provided for @opportunitiesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Not available at this track'**
  String get opportunitiesEmptyTitle;

  /// No description provided for @opportunitiesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This layout has no split lines or corners recorded, so there is nothing to divide the lap into yet.'**
  String get opportunitiesEmptyBody;

  /// No description provided for @opportunitiesSegment.
  ///
  /// In en, this message translates to:
  /// **'Segment {number}'**
  String opportunitiesSegment(int number);

  /// Median minus best through this segment: time the driver has already proved they can find.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s available'**
  String opportunitiesAvailable(String seconds);

  /// A ranking built on two laps deserves visibly less trust than one built on twelve.
  ///
  /// In en, this message translates to:
  /// **'over {count, plural, =1{1 clean lap} other{{count} clean laps}}'**
  String opportunitiesBacking(int count);

  /// No description provided for @opportunitiesBestOnLap.
  ///
  /// In en, this message translates to:
  /// **'best on lap {number}'**
  String opportunitiesBestOnLap(int number);

  /// No description provided for @opportunitiesSeeAll.
  ///
  /// In en, this message translates to:
  /// **'All segments'**
  String get opportunitiesSeeAll;

  /// No description provided for @opportunitiesSourceCorners.
  ///
  /// In en, this message translates to:
  /// **'Segments are derived from this layout\'s corners — one corner each — rather than from authored split lines.'**
  String get opportunitiesSourceCorners;

  /// No description provided for @lapQualityClean.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get lapQualityClean;

  /// No description provided for @lapQualityOut.
  ///
  /// In en, this message translates to:
  /// **'Out lap'**
  String get lapQualityOut;

  /// No description provided for @lapQualityIn.
  ///
  /// In en, this message translates to:
  /// **'In lap'**
  String get lapQualityIn;

  /// No description provided for @lapQualityTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get lapQualityTraffic;

  /// No description provided for @lapQualityIncident.
  ///
  /// In en, this message translates to:
  /// **'Incident'**
  String get lapQualityIncident;

  /// No description provided for @lapQualityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get lapQualityInvalid;

  /// No description provided for @lapQualityUnclassified.
  ///
  /// In en, this message translates to:
  /// **'Unjudged'**
  String get lapQualityUnclassified;

  /// No description provided for @lapQualitySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String lapQualitySheetTitle(int number);

  /// No description provided for @lapQualityCleanBody.
  ///
  /// In en, this message translates to:
  /// **'A representative flying lap. Everything comparative is measured on these.'**
  String get lapQualityCleanBody;

  /// No description provided for @lapQualityOutBody.
  ///
  /// In en, this message translates to:
  /// **'Lap 0, or a lap that started from rest.'**
  String get lapQualityOutBody;

  /// No description provided for @lapQualityInBody.
  ///
  /// In en, this message translates to:
  /// **'Never closed by a finish-line crossing — whatever happened between the last crossing and the timer stopping.'**
  String get lapQualityInBody;

  /// No description provided for @lapQualityTrafficBody.
  ///
  /// In en, this message translates to:
  /// **'Slow in one or two segments and normal elsewhere: lost to something other than the driving.'**
  String get lapQualityTrafficBody;

  /// No description provided for @lapQualityIncidentBody.
  ///
  /// In en, this message translates to:
  /// **'A segment far slower than the rest, with a speed collapse inside it — a spin or an off.'**
  String get lapQualityIncidentBody;

  /// No description provided for @lapQualityInvalidBody.
  ///
  /// In en, this message translates to:
  /// **'The telemetry on this lap can\'t be trusted.'**
  String get lapQualityInvalidBody;

  /// No description provided for @lapQualityUnclassifiedBody.
  ///
  /// In en, this message translates to:
  /// **'This lap hasn\'t been judged. Older sessions were recorded before laps were classified, and an unjudged lap is not the same as a clean one.'**
  String get lapQualityUnclassifiedBody;

  /// No description provided for @deltaTitle.
  ///
  /// In en, this message translates to:
  /// **'Lap comparison'**
  String get deltaTitle;

  /// No description provided for @deltaAction.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get deltaAction;

  /// No description provided for @deltaLapLabel.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String deltaLapLabel(int number);

  /// No description provided for @deltaAgainstSessionBest.
  ///
  /// In en, this message translates to:
  /// **'vs session best'**
  String get deltaAgainstSessionBest;

  /// No description provided for @deltaAgainstPersonalBest.
  ///
  /// In en, this message translates to:
  /// **'vs your personal best'**
  String get deltaAgainstPersonalBest;

  /// No description provided for @deltaAgainstLap.
  ///
  /// In en, this message translates to:
  /// **'vs lap {number}'**
  String deltaAgainstLap(int number);

  /// No description provided for @deltaReferenceSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Compare against'**
  String get deltaReferenceSheetTitle;

  /// No description provided for @deltaReferenceSessionBest.
  ///
  /// In en, this message translates to:
  /// **'Session best'**
  String get deltaReferenceSessionBest;

  /// No description provided for @deltaReferenceSessionBestDetail.
  ///
  /// In en, this message translates to:
  /// **'The quickest clean lap of this session'**
  String get deltaReferenceSessionBestDetail;

  /// No description provided for @deltaReferencePersonalBest.
  ///
  /// In en, this message translates to:
  /// **'Your personal best'**
  String get deltaReferencePersonalBest;

  /// No description provided for @deltaReferencePersonalBestDetail.
  ///
  /// In en, this message translates to:
  /// **'Your record at this layout, whichever session set it'**
  String get deltaReferencePersonalBestDetail;

  /// No description provided for @deltaReferenceNamedLap.
  ///
  /// In en, this message translates to:
  /// **'Pick a lap'**
  String get deltaReferenceNamedLap;

  /// No description provided for @deltaReferenceNamedLapDetail.
  ///
  /// In en, this message translates to:
  /// **'Any other clean lap in this session'**
  String get deltaReferenceNamedLapDetail;

  /// No description provided for @deltaReferenceFromOtherSession.
  ///
  /// In en, this message translates to:
  /// **'This reference comes from an earlier session.'**
  String get deltaReferenceFromOtherSession;

  /// No description provided for @deltaAxisDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get deltaAxisDistance;

  /// No description provided for @deltaAxisDelta.
  ///
  /// In en, this message translates to:
  /// **'Delta'**
  String get deltaAxisDelta;

  /// No description provided for @deltaAhead.
  ///
  /// In en, this message translates to:
  /// **'{delta}s ahead over the shared distance'**
  String deltaAhead(String delta);

  /// No description provided for @deltaBehind.
  ///
  /// In en, this message translates to:
  /// **'{delta}s behind over the shared distance'**
  String deltaBehind(String delta);

  /// No description provided for @deltaLevel.
  ///
  /// In en, this message translates to:
  /// **'Dead level over the shared distance'**
  String get deltaLevel;

  /// No description provided for @deltaSpeedSeries.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get deltaSpeedSeries;

  /// No description provided for @deltaReferenceSpeedSeries.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get deltaReferenceSpeedSeries;

  /// No description provided for @deltaMapLegendLap.
  ///
  /// In en, this message translates to:
  /// **'This lap'**
  String get deltaMapLegendLap;

  /// No description provided for @deltaMapLegendReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get deltaMapLegendReference;

  /// No description provided for @deltaReadoutAt.
  ///
  /// In en, this message translates to:
  /// **'at {distance}'**
  String deltaReadoutAt(String distance);

  /// No description provided for @deltaDistanceMetres.
  ///
  /// In en, this message translates to:
  /// **'{value} m'**
  String deltaDistanceMetres(String value);

  /// No description provided for @deltaDistanceFeet.
  ///
  /// In en, this message translates to:
  /// **'{value} ft'**
  String deltaDistanceFeet(String value);

  /// No description provided for @analysisNoRacingLine.
  ///
  /// In en, this message translates to:
  /// **'Lap comparison isn\'t available at this track yet. This layout has no racing line, so two laps can\'t be lined up against each other.'**
  String get analysisNoRacingLine;

  /// No description provided for @analysisInvalidComparison.
  ///
  /// In en, this message translates to:
  /// **'Those two laps can\'t be compared — they don\'t cover the same stretch of track.'**
  String get analysisInvalidComparison;

  /// No description provided for @analysisNoCleanLaps.
  ///
  /// In en, this message translates to:
  /// **'Not enough clean laps to compare.'**
  String get analysisNoCleanLaps;

  /// No description provided for @analysisNotAvailableHere.
  ///
  /// In en, this message translates to:
  /// **'This analysis isn\'t available on the server yet.'**
  String get analysisNotAvailableHere;

  /// No description provided for @analysisEmptyHere.
  ///
  /// In en, this message translates to:
  /// **'Not available at this track'**
  String get analysisEmptyHere;

  /// No description provided for @cornersTitle.
  ///
  /// In en, this message translates to:
  /// **'Corners'**
  String get cornersTitle;

  /// No description provided for @cornersAction.
  ///
  /// In en, this message translates to:
  /// **'Corners'**
  String get cornersAction;

  /// No description provided for @cornersSection.
  ///
  /// In en, this message translates to:
  /// **'Corners'**
  String get cornersSection;

  /// No description provided for @cornersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Not available at this track'**
  String get cornersEmptyTitle;

  /// No description provided for @cornersEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This layout has no corners recorded, so there is nothing to measure a corner against.'**
  String get cornersEmptyBody;

  /// No description provided for @cornerLabel.
  ///
  /// In en, this message translates to:
  /// **'Corner {number}'**
  String cornerLabel(int number);

  /// Corners are ranked in speed, not seconds: '4 mph down in T3' is an instruction, '0.2s down' is only a diagnosis. Never convert this to a time.
  ///
  /// In en, this message translates to:
  /// **'{speed} down'**
  String cornerDeficit(String speed);

  /// No description provided for @cornerOnPace.
  ///
  /// In en, this message translates to:
  /// **'At your best here'**
  String get cornerOnPace;

  /// No description provided for @cornerApexBest.
  ///
  /// In en, this message translates to:
  /// **'Best apex'**
  String get cornerApexBest;

  /// No description provided for @cornerApexMedian.
  ///
  /// In en, this message translates to:
  /// **'Typical apex'**
  String get cornerApexMedian;

  /// No description provided for @cornerBrakePoint.
  ///
  /// In en, this message translates to:
  /// **'Brake point'**
  String get cornerBrakePoint;

  /// No description provided for @cornerBrakePointBest.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get cornerBrakePointBest;

  /// No description provided for @cornerBrakePointMedian.
  ///
  /// In en, this message translates to:
  /// **'Typical'**
  String get cornerBrakePointMedian;

  /// brake_point_m counts metres BEFORE the apex, so fewer metres is a later brake point.
  ///
  /// In en, this message translates to:
  /// **'{distance} later on your best lap'**
  String cornerBrakePointLater(String distance);

  /// No description provided for @cornerBrakePointEarlier.
  ///
  /// In en, this message translates to:
  /// **'{distance} earlier on your best lap'**
  String cornerBrakePointEarlier(String distance);

  /// No description provided for @cornerBrakePointSame.
  ///
  /// In en, this message translates to:
  /// **'Same brake point on both'**
  String get cornerBrakePointSame;

  /// No description provided for @cornerBrakePointUnknown.
  ///
  /// In en, this message translates to:
  /// **'No braking detected here'**
  String get cornerBrakePointUnknown;

  /// No description provided for @cornerApexEarly.
  ///
  /// In en, this message translates to:
  /// **'You reach minimum speed {distance} before the apex — that\'s turning in early.'**
  String cornerApexEarly(String distance);

  /// No description provided for @cornerApexLate.
  ///
  /// In en, this message translates to:
  /// **'You reach minimum speed {distance} past the apex.'**
  String cornerApexLate(String distance);

  /// No description provided for @cornerApexOnPoint.
  ///
  /// In en, this message translates to:
  /// **'You reach minimum speed right at the apex.'**
  String get cornerApexOnPoint;

  /// No description provided for @cornerApexYours.
  ///
  /// In en, this message translates to:
  /// **'Your apex'**
  String get cornerApexYours;

  /// No description provided for @cornerApexConfig.
  ///
  /// In en, this message translates to:
  /// **'The layout\'s apex'**
  String get cornerApexConfig;

  /// No description provided for @cornerExitAccel.
  ///
  /// In en, this message translates to:
  /// **'Time accelerating out'**
  String get cornerExitAccel;

  /// No description provided for @cornerExitAccelInferred.
  ///
  /// In en, this message translates to:
  /// **'Inferred from acceleration, not read from the throttle. A real throttle trace needs an OBD adapter.'**
  String get cornerExitAccelInferred;

  /// No description provided for @cornerEntrySpeed.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get cornerEntrySpeed;

  /// No description provided for @cornerExitSpeed.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get cornerExitSpeed;

  /// No description provided for @cornerMinSpeed.
  ///
  /// In en, this message translates to:
  /// **'Apex'**
  String get cornerMinSpeed;

  /// No description provided for @cornerMaxLatG.
  ///
  /// In en, this message translates to:
  /// **'Peak lateral'**
  String get cornerMaxLatG;

  /// No description provided for @cornerMaxBrakeG.
  ///
  /// In en, this message translates to:
  /// **'Peak braking'**
  String get cornerMaxBrakeG;

  /// No description provided for @cornerGForce.
  ///
  /// In en, this message translates to:
  /// **'{value}G'**
  String cornerGForce(String value);

  /// No description provided for @cornerLapsMeasured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 clean lap} other{{count} clean laps}}'**
  String cornerLapsMeasured(int count);

  /// No description provided for @segmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Segments'**
  String get segmentsTitle;

  /// No description provided for @segmentsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Not available at this track'**
  String get segmentsEmptyTitle;

  /// No description provided for @segmentsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This layout has no split lines or corners recorded, so the lap can\'t be divided.'**
  String get segmentsEmptyBody;

  /// No description provided for @segmentsMatrixHint.
  ///
  /// In en, this message translates to:
  /// **'Each bar is one lap, split by segment. Your quickest time in each is highlighted.'**
  String get segmentsMatrixHint;

  /// No description provided for @segmentsBestBadge.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get segmentsBestBadge;

  /// No description provided for @segmentsLapLabel.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String segmentsLapLabel(int number);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your bests'**
  String get historyTitle;

  /// No description provided for @historyAction.
  ///
  /// In en, this message translates to:
  /// **'Your bests'**
  String get historyAction;

  /// No description provided for @menuHistory.
  ///
  /// In en, this message translates to:
  /// **'Your bests'**
  String get menuHistory;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No personal bests yet'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'A clean lap at any layout becomes your record there. Record a session and this fills in.'**
  String get historyEmptyBody;

  /// No description provided for @historyNoVehicle.
  ///
  /// In en, this message translates to:
  /// **'No vehicle recorded'**
  String get historyNoVehicle;

  /// No description provided for @historyNoVehicleDetail.
  ///
  /// In en, this message translates to:
  /// **'Laps recorded without a car are kept apart — a time in an unknown car isn\'t comparable to one in a known car.'**
  String get historyNoVehicleDetail;

  /// No description provided for @historyAchieved.
  ///
  /// In en, this message translates to:
  /// **'Set {date}'**
  String historyAchieved(String date);

  /// No description provided for @historyLapNumber.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String historyLapNumber(int number);

  /// No description provided for @progressTitle.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progressTitle;

  /// No description provided for @progressEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to plot yet'**
  String get progressEmptyTitle;

  /// No description provided for @progressEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Only sessions with at least one clean lap appear here — a session spent in traffic isn\'t evidence about pace.'**
  String get progressEmptyBody;

  /// No description provided for @progressPersonalBest.
  ///
  /// In en, this message translates to:
  /// **'Personal best'**
  String get progressPersonalBest;

  /// No description provided for @progressImprovedBy.
  ///
  /// In en, this message translates to:
  /// **'{delta}s faster than your first session here'**
  String progressImprovedBy(String delta);

  /// No description provided for @progressSlowerBy.
  ///
  /// In en, this message translates to:
  /// **'{delta}s off your first session here'**
  String progressSlowerBy(String delta);

  /// No description provided for @progressSingleSession.
  ///
  /// In en, this message translates to:
  /// **'One session so far. A second one gives this a direction.'**
  String get progressSingleSession;

  /// No description provided for @progressSessionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 session} other{{count} sessions}}'**
  String progressSessionCount(int count);

  /// No description provided for @ggTitle.
  ///
  /// In en, this message translates to:
  /// **'Grip'**
  String get ggTitle;

  /// No description provided for @ggAction.
  ///
  /// In en, this message translates to:
  /// **'Grip'**
  String get ggAction;

  /// No description provided for @ggEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No cornering data'**
  String get ggEmptyTitle;

  /// No description provided for @ggEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This session\'s accelerometer data doesn\'t describe a usable friction circle.'**
  String get ggEmptyBody;

  /// No description provided for @ggPeakG.
  ///
  /// In en, this message translates to:
  /// **'Peak'**
  String get ggPeakG;

  /// No description provided for @ggRoundness.
  ///
  /// In en, this message translates to:
  /// **'Roundness'**
  String get ggRoundness;

  /// No description provided for @ggRoundnessExplainer.
  ///
  /// In en, this message translates to:
  /// **'How much of the friction circle the car used. This is the same figure the Control score reads — an X-shaped plot is the low score.'**
  String get ggRoundnessExplainer;

  /// No description provided for @ggUnalignedTitle.
  ///
  /// In en, this message translates to:
  /// **'Axes are the phone\'s, not the car\'s'**
  String get ggUnalignedTitle;

  /// No description provided for @ggUnalignedBody.
  ///
  /// In en, this message translates to:
  /// **'The accelerometer frame couldn\'t be rotated into the car\'s, so this plot is turned by however the phone was mounted. Read the shape\'s size, not its angle.'**
  String get ggUnalignedBody;

  /// No description provided for @ggAlignedConfidence.
  ///
  /// In en, this message translates to:
  /// **'Axes aligned to the car ({percent}% fit).'**
  String ggAlignedConfidence(String percent);

  /// No description provided for @ggAxisBraking.
  ///
  /// In en, this message translates to:
  /// **'Braking'**
  String get ggAxisBraking;

  /// No description provided for @ggAxisAccel.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get ggAxisAccel;

  /// No description provided for @ggAxisLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get ggAxisLeft;

  /// No description provided for @ggAxisRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get ggAxisRight;

  /// No description provided for @traceTitle.
  ///
  /// In en, this message translates to:
  /// **'Track map'**
  String get traceTitle;

  /// No description provided for @traceAction.
  ///
  /// In en, this message translates to:
  /// **'Track map'**
  String get traceAction;

  /// No description provided for @traceChannelSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get traceChannelSpeed;

  /// No description provided for @traceChannelLatG.
  ///
  /// In en, this message translates to:
  /// **'Lateral G'**
  String get traceChannelLatG;

  /// No description provided for @traceEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No trace to draw'**
  String get traceEmptyTitle;

  /// No description provided for @traceEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This session has no positioned samples for that channel.'**
  String get traceEmptyBody;

  /// No description provided for @traceLatGNeedsAlignment.
  ///
  /// In en, this message translates to:
  /// **'Lateral G is measured in the phone\'s own axes on this session, so the colours are approximate.'**
  String get traceLatGNeedsAlignment;

  /// No description provided for @traceWholeSession.
  ///
  /// In en, this message translates to:
  /// **'Whole session'**
  String get traceWholeSession;

  /// No description provided for @traceScaleLow.
  ///
  /// In en, this message translates to:
  /// **'{value} low'**
  String traceScaleLow(String value);

  /// No description provided for @traceScaleHigh.
  ///
  /// In en, this message translates to:
  /// **'{value} high'**
  String traceScaleHigh(String value);

  /// No description provided for @analysisMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'Analysis'**
  String get analysisMenuTitle;

  /// No description provided for @analysisMenuAction.
  ///
  /// In en, this message translates to:
  /// **'Analysis'**
  String get analysisMenuAction;

  /// No description provided for @comingSoonLabel.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoonLabel;

  /// No description provided for @sessionsEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Start timing'**
  String get sessionsEmptyAction;

  /// No description provided for @sessionsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load sessions'**
  String get sessionsErrorTitle;

  /// No description provided for @sessionsErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again. Sessions recorded on this phone are still safe.'**
  String get sessionsErrorBody;

  /// No description provided for @actionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// No description provided for @sessionsFilterSemantic.
  ///
  /// In en, this message translates to:
  /// **'Filter sessions'**
  String get sessionsFilterSemantic;

  /// No description provided for @summaryBestLapLabel.
  ///
  /// In en, this message translates to:
  /// **'best lap'**
  String get summaryBestLapLabel;

  /// No description provided for @summaryAvgSpeed.
  ///
  /// In en, this message translates to:
  /// **'Avg speed'**
  String get summaryAvgSpeed;

  /// No description provided for @summaryAvgLap.
  ///
  /// In en, this message translates to:
  /// **'Avg lap'**
  String get summaryAvgLap;

  /// No description provided for @summaryMaxG.
  ///
  /// In en, this message translates to:
  /// **'Max G'**
  String get summaryMaxG;

  /// No description provided for @summaryGForce.
  ///
  /// In en, this message translates to:
  /// **'{g}g'**
  String summaryGForce(String g);

  /// No description provided for @summaryDriverScore.
  ///
  /// In en, this message translates to:
  /// **'Driver score'**
  String get summaryDriverScore;

  /// No description provided for @summaryLapTimes.
  ///
  /// In en, this message translates to:
  /// **'Lap times'**
  String get summaryLapTimes;

  /// No description provided for @summaryCoaching.
  ///
  /// In en, this message translates to:
  /// **'Coaching'**
  String get summaryCoaching;

  /// No description provided for @summaryBestLapTitle.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get summaryBestLapTitle;

  /// No description provided for @summaryBestLapOnLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap · Lap {number}'**
  String summaryBestLapOnLap(int number);

  /// No description provided for @summaryAllTimeBest.
  ///
  /// In en, this message translates to:
  /// **'All-time best'**
  String get summaryAllTimeBest;

  /// No description provided for @summaryLapTimesAll.
  ///
  /// In en, this message translates to:
  /// **'All {count} laps'**
  String summaryLapTimesAll(int count);

  /// No description provided for @summaryCoachingSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get summaryCoachingSeeAll;

  /// Sum of the time available in every ranked segment, in seconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s to find across the lap'**
  String summaryCoachingHeadline(String seconds);

  /// No description provided for @summaryCoachingBasis.
  ///
  /// In en, this message translates to:
  /// **'Against your own best through each segment'**
  String get summaryCoachingBasis;

  /// No description provided for @summaryMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get summaryMoreOptions;

  /// No description provided for @summaryExport.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get summaryExport;

  /// No description provided for @summaryDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete session'**
  String get summaryDelete;

  /// No description provided for @summaryDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this session. It\'s still here.'**
  String get summaryDeleteFailed;

  /// No description provided for @summaryContext.
  ///
  /// In en, this message translates to:
  /// **'{date} · {layout}'**
  String summaryContext(String date, String layout);

  /// No description provided for @scoreOutOfTen.
  ///
  /// In en, this message translates to:
  /// **'/ 10'**
  String get scoreOutOfTen;

  /// No description provided for @scoreHeadline.
  ///
  /// In en, this message translates to:
  /// **'{strong}, not {weak}'**
  String scoreHeadline(String strong, String weak);

  /// No description provided for @scoreHeadlineEven.
  ///
  /// In en, this message translates to:
  /// **'Even across the board'**
  String get scoreHeadlineEven;

  /// No description provided for @scoreTraitPace.
  ///
  /// In en, this message translates to:
  /// **'quick'**
  String get scoreTraitPace;

  /// No description provided for @scoreTraitConsistency.
  ///
  /// In en, this message translates to:
  /// **'consistent'**
  String get scoreTraitConsistency;

  /// No description provided for @scoreTraitControl.
  ///
  /// In en, this message translates to:
  /// **'smooth'**
  String get scoreTraitControl;

  /// No description provided for @scoreTraitImprovement.
  ///
  /// In en, this message translates to:
  /// **'improving'**
  String get scoreTraitImprovement;

  /// No description provided for @scoreSinceLastVisit.
  ///
  /// In en, this message translates to:
  /// **'{delta} since your last visit'**
  String scoreSinceLastVisit(String delta);

  /// No description provided for @scoreNotePaceOff.
  ///
  /// In en, this message translates to:
  /// **'Best lap is {percent} off the track reference.'**
  String scoreNotePaceOff(String percent);

  /// No description provided for @scoreNotePaceUnder.
  ///
  /// In en, this message translates to:
  /// **'Best lap is {percent} under the track reference.'**
  String scoreNotePaceUnder(String percent);

  /// No description provided for @scoreNoteConsistency.
  ///
  /// In en, this message translates to:
  /// **'±{spread}s around {mean}'**
  String scoreNoteConsistency(String spread, String mean);

  /// No description provided for @scoreNoteControl.
  ///
  /// In en, this message translates to:
  /// **'Peak {g}g'**
  String scoreNoteControl(String g);

  /// No description provided for @scoreNoteImprovementSlower.
  ///
  /// In en, this message translates to:
  /// **'{perLap}s slower each lap · {percent} slower by the end'**
  String scoreNoteImprovementSlower(String perLap, String percent);

  /// No description provided for @scoreNoteImprovementFaster.
  ///
  /// In en, this message translates to:
  /// **'{perLap}s faster each lap · {percent} faster by the end'**
  String scoreNoteImprovementFaster(String perLap, String percent);

  /// No description provided for @scoreFocusPaceLine.
  ///
  /// In en, this message translates to:
  /// **'Best lap {best} · {percent} off the track reference'**
  String scoreFocusPaceLine(String best, String percent);

  /// No description provided for @scorePaceBestLaps.
  ///
  /// In en, this message translates to:
  /// **'Best laps'**
  String get scorePaceBestLaps;

  /// No description provided for @scorePaceThisSession.
  ///
  /// In en, this message translates to:
  /// **'This session'**
  String get scorePaceThisSession;

  /// No description provided for @scorePaceTrackReference.
  ///
  /// In en, this message translates to:
  /// **'Track reference'**
  String get scorePaceTrackReference;

  /// No description provided for @scoreChartLapTime.
  ///
  /// In en, this message translates to:
  /// **'Lap time'**
  String get scoreChartLapTime;

  /// No description provided for @scoreChartLap.
  ///
  /// In en, this message translates to:
  /// **'LAP'**
  String get scoreChartLap;

  /// No description provided for @scoreChartLapNumber.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String scoreChartLapNumber(int number);

  /// No description provided for @scoreLegendInRange.
  ///
  /// In en, this message translates to:
  /// **'In range'**
  String get scoreLegendInRange;

  /// No description provided for @scoreLegendOutlier.
  ///
  /// In en, this message translates to:
  /// **'Outlier'**
  String get scoreLegendOutlier;

  /// No description provided for @scoreLegendBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get scoreLegendBest;

  /// No description provided for @scoreLegendLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get scoreLegendLap;

  /// No description provided for @scoreChartExcluded.
  ///
  /// In en, this message translates to:
  /// **'Out lap and in lap are not included.'**
  String get scoreChartExcluded;

  /// No description provided for @scoreConsistencyChart.
  ///
  /// In en, this message translates to:
  /// **'Lap times'**
  String get scoreConsistencyChart;

  /// No description provided for @scoreImprovementChart.
  ///
  /// In en, this message translates to:
  /// **'Lap trend'**
  String get scoreImprovementChart;

  /// No description provided for @scoreControlChart.
  ///
  /// In en, this message translates to:
  /// **'G-G diagram'**
  String get scoreControlChart;

  /// No description provided for @scoreLegendSamples.
  ///
  /// In en, this message translates to:
  /// **'Samples'**
  String get scoreLegendSamples;

  /// No description provided for @scoreLegendPeak.
  ///
  /// In en, this message translates to:
  /// **'Peak {g}g'**
  String scoreLegendPeak(String g);

  /// No description provided for @scoreLeastConsistent.
  ///
  /// In en, this message translates to:
  /// **'Least consistent'**
  String get scoreLeastConsistent;

  /// No description provided for @scoreNoLaps.
  ///
  /// In en, this message translates to:
  /// **'Not enough clean laps to chart.'**
  String get scoreNoLaps;

  /// No description provided for @scorePaceChart.
  ///
  /// In en, this message translates to:
  /// **'Best lap by session'**
  String get scorePaceChart;

  /// No description provided for @scorePaceChartHeader.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get scorePaceChartHeader;

  /// No description provided for @scorePaceAllTimeBest.
  ///
  /// In en, this message translates to:
  /// **'All-time best'**
  String get scorePaceAllTimeBest;

  /// No description provided for @scoreLegendSession.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get scoreLegendSession;

  /// No description provided for @scoreLegendAllTimeBest.
  ///
  /// In en, this message translates to:
  /// **'All-time best'**
  String get scoreLegendAllTimeBest;

  /// No description provided for @scorePaceChartFootnote.
  ///
  /// In en, this message translates to:
  /// **'Fastest lap of each session. Out lap and in lap are not included.'**
  String get scorePaceChartFootnote;

  /// No description provided for @scorePaceReferenceLine.
  ///
  /// In en, this message translates to:
  /// **'Track reference {time}'**
  String scorePaceReferenceLine(String time);

  /// No description provided for @scorePaceFirstVisit.
  ///
  /// In en, this message translates to:
  /// **'Your first session at this layout. Come back for another and the trend starts here.'**
  String get scorePaceFirstVisit;

  /// No description provided for @scoreSignedSeconds.
  ///
  /// In en, this message translates to:
  /// **'{delta}s'**
  String scoreSignedSeconds(String delta);

  /// No description provided for @scoreLeastConsistentRow.
  ///
  /// In en, this message translates to:
  /// **'Sector {number}'**
  String scoreLeastConsistentRow(int number);

  /// No description provided for @scoreLeastConsistentSpread.
  ///
  /// In en, this message translates to:
  /// **'±{spread}s'**
  String scoreLeastConsistentSpread(String spread);

  /// No description provided for @scoreLeastConsistentRange.
  ///
  /// In en, this message translates to:
  /// **'{best} to {worst}'**
  String scoreLeastConsistentRange(String best, String worst);

  /// No description provided for @scoreLeastConsistentNoSplits.
  ///
  /// In en, this message translates to:
  /// **'This layout has no split lines or corners recorded, so there is nothing to divide the lap into yet.'**
  String get scoreLeastConsistentNoSplits;

  /// No description provided for @scoreLeastConsistentTooFew.
  ///
  /// In en, this message translates to:
  /// **'Needs a few clean laps with sector times before any one sector stands out.'**
  String get scoreLeastConsistentTooFew;

  /// No description provided for @scoreControlBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Breakdown'**
  String get scoreControlBreakdown;

  /// No description provided for @scoreNoteControlCircle.
  ///
  /// In en, this message translates to:
  /// **'Peak {g}g · {percent}% of the circle'**
  String scoreNoteControlCircle(String g, String percent);

  /// No description provided for @scoreGgRing.
  ///
  /// In en, this message translates to:
  /// **'{g}g'**
  String scoreGgRing(String g);

  /// No description provided for @scoreGgAccel.
  ///
  /// In en, this message translates to:
  /// **'ACCEL'**
  String get scoreGgAccel;

  /// No description provided for @scoreGgBrake.
  ///
  /// In en, this message translates to:
  /// **'BRAKE'**
  String get scoreGgBrake;

  /// No description provided for @scoreGgLeft.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get scoreGgLeft;

  /// No description provided for @scoreGgRight.
  ///
  /// In en, this message translates to:
  /// **'R'**
  String get scoreGgRight;

  /// No description provided for @scoreGgDiagramLabel.
  ///
  /// In en, this message translates to:
  /// **'Lateral against braking and acceleration, peak {g}g'**
  String scoreGgDiagramLabel(String g);

  /// No description provided for @scoreControlUsingCar.
  ///
  /// In en, this message translates to:
  /// **'Using the car'**
  String get scoreControlUsingCar;

  /// No description provided for @scoreControlUsingCarNote.
  ///
  /// In en, this message translates to:
  /// **'How much of the available grip you reached.'**
  String get scoreControlUsingCarNote;

  /// No description provided for @scoreControlSmoothness.
  ///
  /// In en, this message translates to:
  /// **'Smoothness'**
  String get scoreControlSmoothness;

  /// No description provided for @scoreControlSmoothnessNote.
  ///
  /// In en, this message translates to:
  /// **'How gently load goes on. Low values can contribute to increased tire wear.'**
  String get scoreControlSmoothnessNote;

  /// No description provided for @scoreDrilldownOpen.
  ///
  /// In en, this message translates to:
  /// **'{score}, {value}. Open details'**
  String scoreDrilldownOpen(String score, String value);

  /// No description provided for @lapTimesTitle.
  ///
  /// In en, this message translates to:
  /// **'Lap times'**
  String get lapTimesTitle;

  /// No description provided for @lapTimesLaps.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get lapTimesLaps;

  /// No description provided for @lapTimesSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get lapTimesSectors;

  /// No description provided for @lapTimesGapToBest.
  ///
  /// In en, this message translates to:
  /// **'Gap to best'**
  String get lapTimesGapToBest;

  /// No description provided for @lapTimesSelected.
  ///
  /// In en, this message translates to:
  /// **'Lap {number} · {time}'**
  String lapTimesSelected(int number, String time);

  /// No description provided for @lapTimesLegendWithin.
  ///
  /// In en, this message translates to:
  /// **'Within 0.5%'**
  String get lapTimesLegendWithin;

  /// No description provided for @lapTimesLegendNear.
  ///
  /// In en, this message translates to:
  /// **'0.5–1.5% off'**
  String get lapTimesLegendNear;

  /// No description provided for @lapTimesLegendFar.
  ///
  /// In en, this message translates to:
  /// **'1.5%+ off'**
  String get lapTimesLegendFar;

  /// No description provided for @lapTimesColumnLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get lapTimesColumnLap;

  /// No description provided for @lapTimesColumnTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get lapTimesColumnTime;

  /// No description provided for @lapTimesColumnDelta.
  ///
  /// In en, this message translates to:
  /// **'Δ best'**
  String get lapTimesColumnDelta;

  /// No description provided for @coachingTitle.
  ///
  /// In en, this message translates to:
  /// **'Coaching'**
  String get coachingTitle;

  /// No description provided for @coachingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}, your quickest'**
  String coachingSubtitle(int number);

  /// No description provided for @coachingToFind.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s to find across the lap'**
  String coachingToFind(String seconds);

  /// No description provided for @coachingSector.
  ///
  /// In en, this message translates to:
  /// **'Sector {number}'**
  String coachingSector(int number);

  /// No description provided for @coachingLoss.
  ///
  /// In en, this message translates to:
  /// **'+{seconds}s'**
  String coachingLoss(String seconds);

  /// No description provided for @coachingBackingLine.
  ///
  /// In en, this message translates to:
  /// **'Your best here was on lap {number}, over {count, plural, =1{1 clean lap} other{{count} clean laps}}.'**
  String coachingBackingLine(int number, int count);

  /// No description provided for @coachingNoLoss.
  ///
  /// In en, this message translates to:
  /// **'no time attributed'**
  String get coachingNoLoss;

  /// No description provided for @coachingFootnote.
  ///
  /// In en, this message translates to:
  /// **'Braking is inferred from deceleration, not read from the pedal.'**
  String get coachingFootnote;

  /// No description provided for @coachingLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading your laps…'**
  String get coachingLoading;

  /// No description provided for @coachingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to analyse yet'**
  String get coachingEmptyTitle;

  /// No description provided for @coachingEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This session has no completed racing laps with telemetry, so there\'s nothing to compare.'**
  String get coachingEmptyBody;

  /// No description provided for @summaryLapCount.
  ///
  /// In en, this message translates to:
  /// **'{count} laps'**
  String summaryLapCount(int count);

  /// No description provided for @scoreDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Driver score'**
  String get scoreDetailTitle;

  /// No description provided for @tracksConfigCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 config} other{{count} configs}}'**
  String tracksConfigCount(int count);

  /// No description provided for @tracksDistanceAway.
  ///
  /// In en, this message translates to:
  /// **'{distance} away'**
  String tracksDistanceAway(String distance);

  /// No description provided for @timerTitle.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get timerTitle;

  /// No description provided for @lapTimesGapSaturation.
  ///
  /// In en, this message translates to:
  /// **'2.0s+'**
  String get lapTimesGapSaturation;

  /// No description provided for @lapTimesLegendBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get lapTimesLegendBest;

  /// No description provided for @menuDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get menuDevices;

  /// No description provided for @settingsAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Theme and units'**
  String get settingsAppearanceSubtitle;

  /// No description provided for @settingsAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Email, password and sign-out'**
  String get settingsAccountSubtitle;

  /// No description provided for @settingsAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version and legal'**
  String get settingsAboutSubtitle;

  /// No description provided for @settingsRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get settingsRecording;

  /// No description provided for @settingsRecordingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'GPS and OBD-II'**
  String get settingsRecordingSubtitle;

  /// No description provided for @settingsUnitsImperialName.
  ///
  /// In en, this message translates to:
  /// **'Imperial'**
  String get settingsUnitsImperialName;

  /// No description provided for @settingsUnitsImperialDetail.
  ///
  /// In en, this message translates to:
  /// **'mph, ft, lb'**
  String get settingsUnitsImperialDetail;

  /// No description provided for @settingsUnitsMetricName.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get settingsUnitsMetricName;

  /// No description provided for @settingsUnitsMetricDetail.
  ///
  /// In en, this message translates to:
  /// **'km/h, cm, kg'**
  String get settingsUnitsMetricDetail;

  /// No description provided for @stopwatchGapToLast.
  ///
  /// In en, this message translates to:
  /// **'Gap to last lap'**
  String get stopwatchGapToLast;

  /// No description provided for @stopwatchGapToBest.
  ///
  /// In en, this message translates to:
  /// **'Gap to personal best'**
  String get stopwatchGapToBest;

  /// No description provided for @stopwatchBestLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get stopwatchBestLap;

  /// No description provided for @stopwatchSessionClock.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get stopwatchSessionClock;

  /// No description provided for @stopwatchEndSession.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get stopwatchEndSession;

  /// No description provided for @stopwatchOutLapTitle.
  ///
  /// In en, this message translates to:
  /// **'Out lap'**
  String get stopwatchOutLapTitle;

  /// No description provided for @stopwatchOutLapHint.
  ///
  /// In en, this message translates to:
  /// **'Cross the line to start timing'**
  String get stopwatchOutLapHint;

  /// No description provided for @stopwatchWaitingForGps.
  ///
  /// In en, this message translates to:
  /// **'Waiting for GPS…'**
  String get stopwatchWaitingForGps;

  /// No description provided for @stopwatchGpsSignalLost.
  ///
  /// In en, this message translates to:
  /// **'GPS signal lost'**
  String get stopwatchGpsSignalLost;

  /// No description provided for @stopwatchGpsAcquiringLong.
  ///
  /// In en, this message translates to:
  /// **'Acquiring GPS…'**
  String get stopwatchGpsAcquiringLong;

  /// No description provided for @trackLockedFailure.
  ///
  /// In en, this message translates to:
  /// **'Sessions have been recorded on this layout, so it can\'t be changed. Copy it and edit the copy instead.'**
  String get trackLockedFailure;

  /// No description provided for @wizardStepOf.
  ///
  /// In en, this message translates to:
  /// **'{step} of {count}'**
  String wizardStepOf(int step, int count);

  /// No description provided for @wizardBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get wizardBack;

  /// No description provided for @wizardNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get wizardNext;

  /// No description provided for @wizardBasicsTitle.
  ///
  /// In en, this message translates to:
  /// **'New track'**
  String get wizardBasicsTitle;

  /// No description provided for @wizardBasicsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name it and tell us what runs there.'**
  String get wizardBasicsSubtitle;

  /// No description provided for @wizardLayoutBasicsTitle.
  ///
  /// In en, this message translates to:
  /// **'New layout'**
  String get wizardLayoutBasicsTitle;

  /// No description provided for @wizardLayoutBasicsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name it and say how a lap runs.'**
  String get wizardLayoutBasicsSubtitle;

  /// No description provided for @wizardTrackName.
  ///
  /// In en, this message translates to:
  /// **'Track name'**
  String get wizardTrackName;

  /// No description provided for @wizardLayoutName.
  ///
  /// In en, this message translates to:
  /// **'Layout name'**
  String get wizardLayoutName;

  /// No description provided for @wizardLayoutNameHint.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get wizardLayoutNameHint;

  /// No description provided for @wizardShape.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get wizardShape;

  /// No description provided for @wizardShapeCircuit.
  ///
  /// In en, this message translates to:
  /// **'Circuit'**
  String get wizardShapeCircuit;

  /// No description provided for @wizardShapeCircuitDetail.
  ///
  /// In en, this message translates to:
  /// **'Start and finish at the same line'**
  String get wizardShapeCircuitDetail;

  /// No description provided for @wizardShapeRoad.
  ///
  /// In en, this message translates to:
  /// **'Point to point'**
  String get wizardShapeRoad;

  /// No description provided for @wizardShapeRoadDetail.
  ///
  /// In en, this message translates to:
  /// **'Hill climbs and sprints'**
  String get wizardShapeRoadDetail;

  /// No description provided for @wizardOutlineTitle.
  ///
  /// In en, this message translates to:
  /// **'Trace the outline'**
  String get wizardOutlineTitle;

  /// No description provided for @wizardOutlineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This is the shape every lap is timed against.'**
  String get wizardOutlineSubtitle;

  /// No description provided for @wizardDriveOption.
  ///
  /// In en, this message translates to:
  /// **'Drive a lap'**
  String get wizardDriveOption;

  /// No description provided for @wizardDriveBadge.
  ///
  /// In en, this message translates to:
  /// **'Most accurate'**
  String get wizardDriveBadge;

  /// No description provided for @wizardDriveOptionBody.
  ///
  /// In en, this message translates to:
  /// **'Do one steady lap at the track. Your phone traces the outline as you go.'**
  String get wizardDriveOptionBody;

  /// No description provided for @wizardDrawOption.
  ///
  /// In en, this message translates to:
  /// **'Draw on the map'**
  String get wizardDrawOption;

  /// No description provided for @wizardDrawOptionBody.
  ///
  /// In en, this message translates to:
  /// **'Tap along the circuit to trace it. Good for planning before you get there.'**
  String get wizardDrawOptionBody;

  /// No description provided for @wizardDriveTitle.
  ///
  /// In en, this message translates to:
  /// **'Drive a lap'**
  String get wizardDriveTitle;

  /// No description provided for @wizardDriveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep a steady pace and stay on your usual line.'**
  String get wizardDriveSubtitle;

  /// No description provided for @wizardDriveTracing.
  ///
  /// In en, this message translates to:
  /// **'Tracing…'**
  String get wizardDriveTracing;

  /// No description provided for @wizardDriveWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for GPS…'**
  String get wizardDriveWaiting;

  /// No description provided for @wizardDriveHint.
  ///
  /// In en, this message translates to:
  /// **'It finishes on its own when you get back to where you started.'**
  String get wizardDriveHint;

  /// No description provided for @wizardDriveHintRoad.
  ///
  /// In en, this message translates to:
  /// **'Drive from the start to the finish, then stop.'**
  String get wizardDriveHintRoad;

  /// No description provided for @wizardDriveStop.
  ///
  /// In en, this message translates to:
  /// **'Stop and use this'**
  String get wizardDriveStop;

  /// No description provided for @wizardDrawTitle.
  ///
  /// In en, this message translates to:
  /// **'Draw on the map'**
  String get wizardDrawTitle;

  /// No description provided for @wizardDrawSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom in on the circuit first.'**
  String get wizardDrawSubtitle;

  /// No description provided for @wizardDrawUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get wizardDrawUndo;

  /// No description provided for @wizardDrawClose.
  ///
  /// In en, this message translates to:
  /// **'Close the loop'**
  String get wizardDrawClose;

  /// No description provided for @wizardDrawHint.
  ///
  /// In en, this message translates to:
  /// **'Tap along the middle of the track. The line smooths itself between points.'**
  String get wizardDrawHint;

  /// No description provided for @wizardStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Start/finish line'**
  String get wizardStartTitle;

  /// No description provided for @wizardStartTitleRoad.
  ///
  /// In en, this message translates to:
  /// **'Start and finish'**
  String get wizardStartTitleRoad;

  /// No description provided for @wizardStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap the outline where the line is. It snaps across the track for you.'**
  String get wizardStartSubtitle;

  /// No description provided for @wizardPlaceStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get wizardPlaceStart;

  /// No description provided for @wizardPlaceFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get wizardPlaceFinish;

  /// No description provided for @wizardDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get wizardDirection;

  /// No description provided for @wizardReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get wizardReverse;

  /// No description provided for @wizardClockwise.
  ///
  /// In en, this message translates to:
  /// **'CW'**
  String get wizardClockwise;

  /// No description provided for @wizardAnticlockwise.
  ///
  /// In en, this message translates to:
  /// **'CCW'**
  String get wizardAnticlockwise;

  /// No description provided for @wizardSectorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get wizardSectorsTitle;

  /// No description provided for @wizardSectorsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Splits divide the lap so you can see where time is won and lost.'**
  String get wizardSectorsSubtitle;

  /// No description provided for @wizardSectorLabel.
  ///
  /// In en, this message translates to:
  /// **'S{number}'**
  String wizardSectorLabel(int number);

  /// No description provided for @wizardSectorsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get wizardSectorsClear;

  /// No description provided for @wizardSectorsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the outline to add a split. Tap a split to remove it. Optional — skip it and Orion uses equal thirds.'**
  String get wizardSectorsHint;

  /// No description provided for @wizardReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Check it over'**
  String get wizardReviewTitle;

  /// No description provided for @wizardReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can change any of this until you record a session here.'**
  String get wizardReviewSubtitle;

  /// No description provided for @wizardReviewLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get wizardReviewLength;

  /// No description provided for @wizardReviewSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get wizardReviewSectors;

  /// No description provided for @wizardReviewDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get wizardReviewDirection;

  /// No description provided for @wizardReviewCircuit.
  ///
  /// In en, this message translates to:
  /// **'{layout} · circuit'**
  String wizardReviewCircuit(String layout);

  /// No description provided for @wizardReviewRoad.
  ///
  /// In en, this message translates to:
  /// **'{layout} · point to point'**
  String wizardReviewRoad(String layout);

  /// No description provided for @wizardSaveTrack.
  ///
  /// In en, this message translates to:
  /// **'Save track'**
  String get wizardSaveTrack;

  /// No description provided for @wizardSaveLayout.
  ///
  /// In en, this message translates to:
  /// **'Save layout'**
  String get wizardSaveLayout;

  /// No description provided for @wizardTapHere.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to place the line'**
  String get wizardTapHere;

  /// No description provided for @layoutEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit layout'**
  String get layoutEditTitle;

  /// No description provided for @layoutCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy layout'**
  String get layoutCopyTitle;

  /// No description provided for @layoutEditName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get layoutEditName;

  /// No description provided for @layoutEditOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get layoutEditOutline;

  /// No description provided for @layoutOutlineDriven.
  ///
  /// In en, this message translates to:
  /// **'Driven · {length}'**
  String layoutOutlineDriven(String length);

  /// No description provided for @layoutOutlineDrawn.
  ///
  /// In en, this message translates to:
  /// **'Drawn · {length}'**
  String layoutOutlineDrawn(String length);

  /// No description provided for @layoutOutlineNone.
  ///
  /// In en, this message translates to:
  /// **'Not traced'**
  String get layoutOutlineNone;

  /// No description provided for @layoutEditStart.
  ///
  /// In en, this message translates to:
  /// **'Start/finish'**
  String get layoutEditStart;

  /// No description provided for @layoutEditSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get layoutEditSectors;

  /// No description provided for @layoutEditNeedsOutline.
  ///
  /// In en, this message translates to:
  /// **'Trace the outline first'**
  String get layoutEditNeedsOutline;

  /// No description provided for @layoutDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete layout'**
  String get layoutDelete;

  /// No description provided for @layoutDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this layout?'**
  String get layoutDeleteTitle;

  /// No description provided for @layoutDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{layout} will be removed from {track}.'**
  String layoutDeleteBody(String layout, String track);

  /// No description provided for @trackYourTrack.
  ///
  /// In en, this message translates to:
  /// **'Your track'**
  String get trackYourTrack;

  /// No description provided for @trackCreatedByYou.
  ///
  /// In en, this message translates to:
  /// **'Created by you'**
  String get trackCreatedByYou;

  /// No description provided for @trackLayoutLabel.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get trackLayoutLabel;

  /// No description provided for @trackLayoutEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get trackLayoutEdit;

  /// No description provided for @trackLayoutLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get trackLayoutLocked;

  /// No description provided for @trackLayoutCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 configuration} other{{count} configurations}}'**
  String trackLayoutCount(int count);

  /// No description provided for @trackStatLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get trackStatLength;

  /// No description provided for @trackStatSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get trackStatSectors;

  /// No description provided for @trackStatCorners.
  ///
  /// In en, this message translates to:
  /// **'Corners'**
  String get trackStatCorners;

  /// No description provided for @trackStatDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get trackStatDirection;

  /// No description provided for @trackNoSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get trackNoSessionsTitle;

  /// No description provided for @trackNoSessionsBody.
  ///
  /// In en, this message translates to:
  /// **'Record one here and this layout locks, so your lap times always mean the same thing.'**
  String get trackNoSessionsBody;

  /// No description provided for @trackStartTiming.
  ///
  /// In en, this message translates to:
  /// **'Start timing'**
  String get trackStartTiming;

  /// No description provided for @trackLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'This layout is locked'**
  String get trackLockedTitle;

  /// No description provided for @trackLockedBody.
  ///
  /// In en, this message translates to:
  /// **'You have sessions on {layout}, and their lap times were measured against this outline. To change it, make a copy and edit that instead.'**
  String trackLockedBody(String layout);

  /// No description provided for @trackLockedCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy as a new layout'**
  String get trackLockedCopy;

  /// No description provided for @trackLockedNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get trackLockedNotNow;

  /// No description provided for @trackMenuSemantics.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get trackMenuSemantics;

  /// No description provided for @trackMenuEditLayout.
  ///
  /// In en, this message translates to:
  /// **'Edit layout'**
  String get trackMenuEditLayout;

  /// No description provided for @trackMenuAddLayout.
  ///
  /// In en, this message translates to:
  /// **'Add a layout'**
  String get trackMenuAddLayout;

  /// No description provided for @trackMenuEditTrack.
  ///
  /// In en, this message translates to:
  /// **'Track name'**
  String get trackMenuEditTrack;

  /// No description provided for @trackMenuDeleteTrack.
  ///
  /// In en, this message translates to:
  /// **'Delete track'**
  String get trackMenuDeleteTrack;

  /// No description provided for @trackLayoutPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Layouts'**
  String get trackLayoutPickerTitle;

  /// No description provided for @trackEditTrackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rename it, or change the vehicles it is for.'**
  String get trackEditTrackSubtitle;
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture<AppStrings>(lookupAppStrings(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

AppStrings lookupAppStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppStringsEn();
  }

  throw FlutterError(
    'AppStrings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
