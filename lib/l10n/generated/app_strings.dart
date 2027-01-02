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

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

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
  /// **'Welcome to Orion'**
  String get authSignInTitle;

  /// No description provided for @authSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lap timing and telemetry for track days.'**
  String get authSignInSubtitle;

  /// No description provided for @authSignUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track days, laps and telemetry.\nAll in one place.'**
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
  /// **'If {email} has an account, a reset link is on its way.'**
  String authResetSentBody(String email);

  /// No description provided for @authResetResendPrompt.
  ///
  /// In en, this message translates to:
  /// **'Nothing there?'**
  String get authResetResendPrompt;

  /// No description provided for @authResetResendAction.
  ///
  /// In en, this message translates to:
  /// **'Send it again'**
  String get authResetResendAction;

  /// No description provided for @authResetResendWait.
  ///
  /// In en, this message translates to:
  /// **'Sent. You can send it again in {seconds}s.'**
  String authResetResendWait(int seconds);

  /// No description provided for @authSignOutSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get authSignOutSheetTitle;

  /// No description provided for @authSignOutSheetBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 session hasn\'t uploaded yet. It stays on this phone.} other{{count} sessions haven\'t uploaded yet. They stay on this phone.}}'**
  String authSignOutSheetBody(int count);

  /// No description provided for @authVerifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get authVerifyTitle;

  /// No description provided for @authVerifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}.'**
  String authVerifySubtitle(String email);

  /// No description provided for @authVerifyWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification…'**
  String get authVerifyWaiting;

  /// No description provided for @authVerifyResendPrompt.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your inbox? Check spam, or'**
  String get authVerifyResendPrompt;

  /// No description provided for @authVerifyResendAction.
  ///
  /// In en, this message translates to:
  /// **'send it again.'**
  String get authVerifyResendAction;

  /// No description provided for @authVerifyResendWait.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your inbox? Check spam. You can send it again in {seconds}s.'**
  String authVerifyResendWait(int seconds);

  /// No description provided for @authVerifyCheckAction.
  ///
  /// In en, this message translates to:
  /// **'Verify email'**
  String get authVerifyCheckAction;

  /// No description provided for @authVerifyNotVerifiedYet.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet. Open the link, then try again.'**
  String get authVerifyNotVerifiedYet;

  /// No description provided for @authVerifyUseAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Use a different account'**
  String get authVerifyUseAnotherAccount;

  /// No description provided for @authVerifiedTitle.
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get authVerifiedTitle;

  /// No description provided for @authVerifiedBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re signed in.'**
  String get authVerifiedBody;

  /// No description provided for @authContinueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get authContinueAction;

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

  /// No description provided for @errorNetworkTitle.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get errorNetworkTitle;

  /// No description provided for @errorNetworkBody.
  ///
  /// In en, this message translates to:
  /// **'Check your network and try again.'**
  String get errorNetworkBody;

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
  /// **'Something went wrong. Please try again.'**
  String get errorUnknown;

  /// No description provided for @errorUnknownBody.
  ///
  /// In en, this message translates to:
  /// **'Please try again.'**
  String get errorUnknownBody;

  /// No description provided for @errorLocationPermission.
  ///
  /// In en, this message translates to:
  /// **'Orion needs location access to time your laps.'**
  String get errorLocationPermission;

  /// No description provided for @errorStorage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save to this device. Free up some space.'**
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

  /// No description provided for @menuDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get menuDevices;

  /// No description provided for @menuSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get menuSettings;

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

  /// No description provided for @trackConfigsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No layouts'**
  String get trackConfigsEmptyTitle;

  /// No description provided for @trackConfigsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This track has no layouts yet.'**
  String get trackConfigsEmptyBody;

  /// No description provided for @trackEditorAction.
  ///
  /// In en, this message translates to:
  /// **'Draw a track'**
  String get trackEditorAction;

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

  /// No description provided for @trackMapNotDriven.
  ///
  /// In en, this message translates to:
  /// **'Not driven'**
  String get trackMapNotDriven;

  /// No description provided for @trackMapLegendStart.
  ///
  /// In en, this message translates to:
  /// **'Start: solid line'**
  String get trackMapLegendStart;

  /// No description provided for @trackMapLegendFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish: checkered band'**
  String get trackMapLegendFinish;

  /// No description provided for @trackMapLegendSector.
  ///
  /// In en, this message translates to:
  /// **'Sector: dashed, numbered'**
  String get trackMapLegendSector;

  /// No description provided for @trackMapOutlinePending.
  ///
  /// In en, this message translates to:
  /// **'The outline appears after your first lap here.'**
  String get trackMapOutlinePending;

  /// No description provided for @trackEditTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit track'**
  String get trackEditTrackTitle;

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

  /// No description provided for @trackDeleteTrackKeepsSessions.
  ///
  /// In en, this message translates to:
  /// **'The track and all of its layouts will be deleted. Your sessions here are kept, but lose the track\'s name.'**
  String get trackDeleteTrackKeepsSessions;

  /// No description provided for @trackDeleteTrackConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get trackDeleteTrackConfirm;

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

  /// No description provided for @trackSessionsShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get trackSessionsShowMore;

  /// No description provided for @trackMapSelect.
  ///
  /// In en, this message translates to:
  /// **'Use this layout'**
  String get trackMapSelect;

  /// No description provided for @trackMapDeselect.
  ///
  /// In en, this message translates to:
  /// **'Stop using'**
  String get trackMapDeselect;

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
  /// **'No outline recorded for this layout.'**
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

  /// No description provided for @mapboxAttribution.
  ///
  /// In en, this message translates to:
  /// **'© Mapbox'**
  String get mapboxAttribution;

  /// No description provided for @mapboxAttributionSemantics.
  ///
  /// In en, this message translates to:
  /// **'Open the Mapbox copyright page'**
  String get mapboxAttributionSemantics;

  /// No description provided for @mapboxLogo.
  ///
  /// In en, this message translates to:
  /// **'Mapbox'**
  String get mapboxLogo;

  /// No description provided for @mapCreditOpenFreeMap.
  ///
  /// In en, this message translates to:
  /// **'OpenFreeMap'**
  String get mapCreditOpenFreeMap;

  /// No description provided for @mapCreditOpenMapTiles.
  ///
  /// In en, this message translates to:
  /// **'© OpenMapTiles'**
  String get mapCreditOpenMapTiles;

  /// No description provided for @mapCreditOsm.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap'**
  String get mapCreditOsm;

  /// No description provided for @mapCreditMaxar.
  ///
  /// In en, this message translates to:
  /// **'© Maxar'**
  String get mapCreditMaxar;

  /// No description provided for @mapCreditImprove.
  ///
  /// In en, this message translates to:
  /// **'Improve this map'**
  String get mapCreditImprove;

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

  /// No description provided for @sessionsImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import a session'**
  String get sessionsImportAction;

  /// No description provided for @sessionsImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import a session'**
  String get sessionsImportTitle;

  /// No description provided for @sessionsImportBody.
  ///
  /// In en, this message translates to:
  /// **'Bring in a recording from another lap timer. You can also share one to Orion from another app.'**
  String get sessionsImportBody;

  /// No description provided for @sessionsImportChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get sessionsImportChoose;

  /// No description provided for @sessionsImportChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get sessionsImportChooseAnother;

  /// No description provided for @sessionsImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get sessionsImportConfirm;

  /// No description provided for @sessionsImportOpen.
  ///
  /// In en, this message translates to:
  /// **'Open session'**
  String get sessionsImportOpen;

  /// No description provided for @sessionsImportTrack.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get sessionsImportTrack;

  /// No description provided for @sessionsImportTrackNew.
  ///
  /// In en, this message translates to:
  /// **'New track'**
  String get sessionsImportTrackNew;

  /// No description provided for @sessionsImportTrackNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get sessionsImportTrackNone;

  /// No description provided for @sessionsImportLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get sessionsImportLayout;

  /// No description provided for @sessionsImportDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get sessionsImportDate;

  /// No description provided for @sessionsImportDateMissing.
  ///
  /// In en, this message translates to:
  /// **'Not in the file'**
  String get sessionsImportDateMissing;

  /// No description provided for @sessionsImportMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String sessionsImportMinutes(int minutes);

  /// No description provided for @sessionsImportAlready.
  ///
  /// In en, this message translates to:
  /// **'You\'ve already imported this file.'**
  String get sessionsImportAlready;

  /// No description provided for @sessionsImportNoLaps.
  ///
  /// In en, this message translates to:
  /// **'No complete laps found. This will be saved as a free drive.'**
  String get sessionsImportNoLaps;

  /// No description provided for @sessionsImportTrackName.
  ///
  /// In en, this message translates to:
  /// **'Track name (optional)'**
  String get sessionsImportTrackName;

  /// No description provided for @sessionsImportLayoutName.
  ///
  /// In en, this message translates to:
  /// **'Layout name (optional)'**
  String get sessionsImportLayoutName;

  /// No description provided for @sessionsImportUnopenable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open that file. Make sure it\'s downloaded, then try again.'**
  String get sessionsImportUnopenable;

  /// No description provided for @sessionsImportTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That file is too big. The limit is 64 MB.'**
  String get sessionsImportTooLarge;

  /// No description provided for @sessionsImportUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that file. Try a different one.'**
  String get sessionsImportUnreadable;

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
  /// **'{name}\nThis can\'t be undone.'**
  String sessionsRemoveSheetBody(String name);

  /// No description provided for @sessionsRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get sessionsRemoveConfirm;

  /// No description provided for @sessionsSortFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get sessionsSortFilterTitle;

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

  /// No description provided for @sessionsPersonalBestsOnly.
  ///
  /// In en, this message translates to:
  /// **'Personal bests'**
  String get sessionsPersonalBestsOnly;

  /// No description provided for @sessionsPersonalBest.
  ///
  /// In en, this message translates to:
  /// **'Personal best'**
  String get sessionsPersonalBest;

  /// No description provided for @sessionsFilterSection.
  ///
  /// In en, this message translates to:
  /// **'Filter by'**
  String get sessionsFilterSection;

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

  /// No description provided for @sessionsPendingFailed.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded'**
  String get sessionsPendingFailed;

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
  /// **'Saved on your phone. Orion keeps trying to upload it.'**
  String get sessionsPendingSheetBody;

  /// No description provided for @sessionsPendingSheetFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Saved on your phone.'**
  String get sessionsPendingSheetFailedBody;

  /// No description provided for @sessionsPendingSheetProcessingBody.
  ///
  /// In en, this message translates to:
  /// **'Uploaded. It appears here once scored.'**
  String get sessionsPendingSheetProcessingBody;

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
  /// **'This can take a minute.'**
  String get sessionSummaryScoringBody;

  /// No description provided for @sessionSummaryScoringStalledTitle.
  ///
  /// In en, this message translates to:
  /// **'Scoring didn\'t finish'**
  String get sessionSummaryScoringStalledTitle;

  /// Shown instead of the scoring-in-progress state once the server has exhausted its retry attempts. Sits over a button that asks for another run.
  ///
  /// In en, this message translates to:
  /// **'Your laps are saved.'**
  String get sessionSummaryScoringStalledBody;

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

  /// No description provided for @analysisSector.
  ///
  /// In en, this message translates to:
  /// **'Sector {number}'**
  String analysisSector(int number);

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

  /// No description provided for @lapPlaybackGap.
  ///
  /// In en, this message translates to:
  /// **'Gap'**
  String get lapPlaybackGap;

  /// No description provided for @lapPlaybackTime.
  ///
  /// In en, this message translates to:
  /// **'Lap time'**
  String get lapPlaybackTime;

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'{speed}x'**
  String playbackSpeed(String speed);

  /// No description provided for @playbackSpeedLabel.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playbackSpeedLabel;

  /// No description provided for @compareAction.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get compareAction;

  /// No description provided for @compareTitle.
  ///
  /// In en, this message translates to:
  /// **'Compare with'**
  String get compareTitle;

  /// No description provided for @compareOff.
  ///
  /// In en, this message translates to:
  /// **'Stop comparing'**
  String get compareOff;

  /// No description provided for @compareThisSession.
  ///
  /// In en, this message translates to:
  /// **'This session'**
  String get compareThisSession;

  /// No description provided for @comparePersonalBest.
  ///
  /// In en, this message translates to:
  /// **'Personal best'**
  String get comparePersonalBest;

  /// No description provided for @compareNoLaps.
  ///
  /// In en, this message translates to:
  /// **'No other timed laps.'**
  String get compareNoLaps;

  /// No description provided for @compareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load that lap.'**
  String get compareUnavailable;

  /// No description provided for @lapPlaybackLaps.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get lapPlaybackLaps;

  /// No description provided for @lapPlaybackChooseLap.
  ///
  /// In en, this message translates to:
  /// **'{lap}, {time}. Choose another lap'**
  String lapPlaybackChooseLap(String lap, String time);

  /// No description provided for @compareChangeLap.
  ///
  /// In en, this message translates to:
  /// **'Compared with {lap}. Change'**
  String compareChangeLap(String lap);

  /// No description provided for @playbackViewLabel.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get playbackViewLabel;

  /// No description provided for @playbackViewDrive.
  ///
  /// In en, this message translates to:
  /// **'Drive'**
  String get playbackViewDrive;

  /// No description provided for @driveSceneLabel.
  ///
  /// In en, this message translates to:
  /// **'The road ahead of the car'**
  String get driveSceneLabel;

  /// No description provided for @driveTrackMap.
  ///
  /// In en, this message translates to:
  /// **'Where the car is'**
  String get driveTrackMap;

  /// No description provided for @driveSpeedDial.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get driveSpeedDial;

  /// No description provided for @driveRevDial.
  ///
  /// In en, this message translates to:
  /// **'RPM'**
  String get driveRevDial;

  /// No description provided for @driveGMeter.
  ///
  /// In en, this message translates to:
  /// **'G meter'**
  String get driveGMeter;

  /// No description provided for @driveBehind.
  ///
  /// In en, this message translates to:
  /// **'{gap} s behind'**
  String driveBehind(String gap);

  /// No description provided for @driveAhead.
  ///
  /// In en, this message translates to:
  /// **'{gap} s ahead'**
  String driveAhead(String gap);

  /// No description provided for @driveVersus.
  ///
  /// In en, this message translates to:
  /// **'vs {value}'**
  String driveVersus(String value);

  /// No description provided for @playbackViewLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get playbackViewLine;

  /// No description provided for @playbackViewGraphs.
  ///
  /// In en, this message translates to:
  /// **'Graphs'**
  String get playbackViewGraphs;

  /// No description provided for @playbackBraking.
  ///
  /// In en, this message translates to:
  /// **'Braking'**
  String get playbackBraking;

  /// No description provided for @playbackSteady.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get playbackSteady;

  /// No description provided for @playbackAccelerating.
  ///
  /// In en, this message translates to:
  /// **'Accelerating'**
  String get playbackAccelerating;

  /// No description provided for @playbackMapPhases.
  ///
  /// In en, this message translates to:
  /// **'Braking and acceleration'**
  String get playbackMapPhases;

  /// No description provided for @turnNumber.
  ///
  /// In en, this message translates to:
  /// **'Turn {number}'**
  String turnNumber(int number);

  /// No description provided for @turnPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous turn'**
  String get turnPrevious;

  /// No description provided for @turnNext.
  ///
  /// In en, this message translates to:
  /// **'Next turn'**
  String get turnNext;

  /// No description provided for @turnEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get turnEntry;

  /// No description provided for @turnSlowest.
  ///
  /// In en, this message translates to:
  /// **'Slowest'**
  String get turnSlowest;

  /// No description provided for @turnExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get turnExit;

  /// No description provided for @turnBrakesAt.
  ///
  /// In en, this message translates to:
  /// **'Brakes at'**
  String get turnBrakesAt;

  /// No description provided for @turnNoBraking.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get turnNoBraking;

  /// No description provided for @turnBrakePin.
  ///
  /// In en, this message translates to:
  /// **'Brakes'**
  String get turnBrakePin;

  /// No description provided for @playbackMapToggle.
  ///
  /// In en, this message translates to:
  /// **'Show the map'**
  String get playbackMapToggle;

  /// No description provided for @compareLapOn.
  ///
  /// In en, this message translates to:
  /// **'{lap}, {date}'**
  String compareLapOn(String lap, String date);

  /// No description provided for @playbackFollowToggle.
  ///
  /// In en, this message translates to:
  /// **'Follow the car'**
  String get playbackFollowToggle;

  /// No description provided for @playbackMapRecentre.
  ///
  /// In en, this message translates to:
  /// **'Frame the route again'**
  String get playbackMapRecentre;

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

  /// No description provided for @playbackDisplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get playbackDisplayTitle;

  /// No description provided for @playbackTabMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get playbackTabMap;

  /// No description provided for @playbackMapColourBy.
  ///
  /// In en, this message translates to:
  /// **'Color the map by'**
  String get playbackMapColourBy;

  /// No description provided for @playbackTabGraph.
  ///
  /// In en, this message translates to:
  /// **'Graph'**
  String get playbackTabGraph;

  /// No description provided for @playbackGraphsCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Choose your own'**
  String get playbackGraphsCustomHint;

  /// No description provided for @playbackGraphsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get playbackGraphsClear;

  /// No description provided for @playbackGraphsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String playbackGraphsCount(int count, int max);

  /// No description provided for @lapPlaybackPresetHandling.
  ///
  /// In en, this message translates to:
  /// **'Handling'**
  String get lapPlaybackPresetHandling;

  /// No description provided for @lapPlaybackPresetShifting.
  ///
  /// In en, this message translates to:
  /// **'Shifting'**
  String get lapPlaybackPresetShifting;

  /// No description provided for @lapPlaybackPresetInputs.
  ///
  /// In en, this message translates to:
  /// **'Inputs'**
  String get lapPlaybackPresetInputs;

  /// No description provided for @lapPlaybackPresetPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get lapPlaybackPresetPower;

  /// No description provided for @lapPlaybackPresetTemperatures.
  ///
  /// In en, this message translates to:
  /// **'Temperatures'**
  String get lapPlaybackPresetTemperatures;

  /// No description provided for @lapPlaybackPresetElevation.
  ///
  /// In en, this message translates to:
  /// **'Elevation'**
  String get lapPlaybackPresetElevation;

  /// No description provided for @playbackGraphsCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get playbackGraphsCustom;

  /// No description provided for @playbackGraphsPickEmpty.
  ///
  /// In en, this message translates to:
  /// **'No graphs up. Choose some with the button at the top right.'**
  String get playbackGraphsPickEmpty;

  /// No description provided for @playbackGapGained.
  ///
  /// In en, this message translates to:
  /// **'Gained'**
  String get playbackGapGained;

  /// No description provided for @playbackGapLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get playbackGapLost;

  /// No description provided for @playbackLapShape.
  ///
  /// In en, this message translates to:
  /// **'The lap from above'**
  String get playbackLapShape;

  /// No description provided for @turnCostLost.
  ///
  /// In en, this message translates to:
  /// **'Lost {seconds}s'**
  String turnCostLost(String seconds);

  /// No description provided for @turnCostGained.
  ///
  /// In en, this message translates to:
  /// **'Gained {seconds}s'**
  String turnCostGained(String seconds);

  /// No description provided for @turnCostEven.
  ///
  /// In en, this message translates to:
  /// **'Even'**
  String get turnCostEven;

  /// No description provided for @playbackMoveChannel.
  ///
  /// In en, this message translates to:
  /// **'Hold and drag to reorder {channel}'**
  String playbackMoveChannel(String channel);

  /// No description provided for @lapPlaybackMapNone.
  ///
  /// In en, this message translates to:
  /// **'Lap time'**
  String get lapPlaybackMapNone;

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

  /// No description provided for @lapTimerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No track selected'**
  String get lapTimerEmptyTitle;

  /// No description provided for @lapTimerEmptyLocate.
  ///
  /// In en, this message translates to:
  /// **'Find nearest track'**
  String get lapTimerEmptyLocate;

  /// No description provided for @lapTimerEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a track and layout from the Tracks tab to start timing laps.'**
  String get lapTimerEmptyBody;

  /// No description provided for @lapTimerEmptyNoLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find your location. Try again, or pick a track from the Tracks tab.'**
  String get lapTimerEmptyNoLocationBody;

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

  /// No description provided for @sessionsPendingDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this session?'**
  String get sessionsPendingDiscardTitle;

  /// No description provided for @sessionsPendingDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone.'**
  String get sessionsPendingDiscardBody;

  /// No description provided for @sessionsPendingDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get sessionsPendingDiscard;

  /// No description provided for @timerReadyGps.
  ///
  /// In en, this message translates to:
  /// **'GPS'**
  String get timerReadyGps;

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

  /// No description provided for @timerReadyTapToPair.
  ///
  /// In en, this message translates to:
  /// **'Tap to pair'**
  String get timerReadyTapToPair;

  /// No description provided for @timerReadyConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get timerReadyConnecting;

  /// No description provided for @timerReadyNoFix.
  ///
  /// In en, this message translates to:
  /// **'No GPS fix yet'**
  String get timerReadyNoFix;

  /// No description provided for @timerReadyNoCarData.
  ///
  /// In en, this message translates to:
  /// **'Turn on the ignition'**
  String get timerReadyNoCarData;

  /// No description provided for @timerReadyTapToConnect.
  ///
  /// In en, this message translates to:
  /// **'Tap to connect'**
  String get timerReadyTapToConnect;

  /// No description provided for @timerReadyBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth'**
  String get timerReadyBluetoothOff;

  /// No description provided for @timerReadyLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Location off'**
  String get timerReadyLocationOff;

  /// No description provided for @timerReadyNoPermission.
  ///
  /// In en, this message translates to:
  /// **'Permission needed'**
  String get timerReadyNoPermission;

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

  /// No description provided for @timerReadyConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get timerReadyConnected;

  /// No description provided for @timerReadyCharge.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String timerReadyCharge(int percent);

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
  /// **'You don\'t seem to be at the circuit.'**
  String timerFarBody(String name, String distance);

  /// No description provided for @timerFarStart.
  ///
  /// In en, this message translates to:
  /// **'Start anyway'**
  String get timerFarStart;

  /// No description provided for @preflightTitle.
  ///
  /// In en, this message translates to:
  /// **'Getting ready'**
  String get preflightTitle;

  /// No description provided for @preflightBody.
  ///
  /// In en, this message translates to:
  /// **'The timer opens as soon as everything is ready.'**
  String get preflightBody;

  /// No description provided for @preflightReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving data'**
  String get preflightReceiving;

  /// No description provided for @preflightWaitingCar.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the car'**
  String get preflightWaitingCar;

  /// No description provided for @preflightCheckIgnition.
  ///
  /// In en, this message translates to:
  /// **'No answer yet. Is the ignition on?'**
  String get preflightCheckIgnition;

  /// No description provided for @preflightCheckGpsDevice.
  ///
  /// In en, this message translates to:
  /// **'No answer yet. Is it switched on?'**
  String get preflightCheckGpsDevice;

  /// No description provided for @preflightSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get preflightSkipped;

  /// No description provided for @preflightSkipObd.
  ///
  /// In en, this message translates to:
  /// **'Start without OBD'**
  String get preflightSkipObd;

  /// No description provided for @preflightFixBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Fix Bluetooth'**
  String get preflightFixBluetooth;

  /// No description provided for @timerPhoneGpsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Use phone GPS'**
  String get timerPhoneGpsConfirm;

  /// No description provided for @timerPhoneGpsNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow location so Orion can time laps with this phone.'**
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

  /// No description provided for @stopwatchCurrentLap.
  ///
  /// In en, this message translates to:
  /// **'Current lap'**
  String get stopwatchCurrentLap;

  /// No description provided for @stopwatchEndConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'End this session?'**
  String get stopwatchEndConfirmTitle;

  /// No description provided for @stopwatchEndConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your laps are saved and upload when you have a connection.'**
  String get stopwatchEndConfirmBody;

  /// No description provided for @stopwatchEndNoLapsBody.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t crossed the start line yet.'**
  String get stopwatchEndNoLapsBody;

  /// No description provided for @stopwatchEndDriveBody.
  ///
  /// In en, this message translates to:
  /// **'Your drive is saved and uploads when you have a connection.'**
  String get stopwatchEndDriveBody;

  /// No description provided for @stopwatchNothingSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing was saved'**
  String get stopwatchNothingSavedTitle;

  /// No description provided for @stopwatchNothingSavedBody.
  ///
  /// In en, this message translates to:
  /// **'Orion never got a GPS signal.'**
  String get stopwatchNothingSavedBody;

  /// No description provided for @stopwatchEndParkedBody.
  ///
  /// In en, this message translates to:
  /// **'Drive off to keep going.'**
  String get stopwatchEndParkedBody;

  /// No description provided for @stopwatchEndParkedTitle.
  ///
  /// In en, this message translates to:
  /// **'Ending in {time}'**
  String stopwatchEndParkedTitle(String time);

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

  /// No description provided for @stopwatchTooShortTitle.
  ///
  /// In en, this message translates to:
  /// **'Too short to save'**
  String get stopwatchTooShortTitle;

  /// No description provided for @stopwatchTooShortBody.
  ///
  /// In en, this message translates to:
  /// **'There\'s very little driving in this session. Discarding it can\'t be undone.'**
  String get stopwatchTooShortBody;

  /// No description provided for @stopwatchTooShortDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get stopwatchTooShortDiscard;

  /// No description provided for @stopwatchTooShortKeep.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get stopwatchTooShortKeep;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your profile'**
  String get profileEmptyTitle;

  /// No description provided for @profileEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add your name so your lap times have someone attached to them.'**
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

  /// No description provided for @profileSessionsSince.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 session} other{{count} sessions}} since {month}'**
  String profileSessionsSince(int count, String month);

  /// No description provided for @profileNotSetLabel.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get profileNotSetLabel;

  /// No description provided for @profileEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get profileEditAction;

  /// No description provided for @profileBestScoreSection.
  ///
  /// In en, this message translates to:
  /// **'Best score'**
  String get profileBestScoreSection;

  /// No description provided for @profileAverageScore.
  ///
  /// In en, this message translates to:
  /// **'Average score'**
  String get profileAverageScore;

  /// No description provided for @profileNoScores.
  ///
  /// In en, this message translates to:
  /// **'Finish a session with timed laps to get your first score.'**
  String get profileNoScores;

  /// No description provided for @profileAllTimeSection.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get profileAllTimeSection;

  /// No description provided for @profileDrivingTime.
  ///
  /// In en, this message translates to:
  /// **'Driving time'**
  String get profileDrivingTime;

  /// No description provided for @profileLaps.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get profileLaps;

  /// No description provided for @profileHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String profileHoursMinutes(String hours, int minutes);

  /// No description provided for @profileMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String profileMinutes(int minutes);

  /// No description provided for @profileTracksSection.
  ///
  /// In en, this message translates to:
  /// **'{tracks, plural, =1{1 track} other{{tracks} tracks}}, {layouts, plural, =1{1 layout} other{{layouts} layouts}}'**
  String profileTracksSection(int tracks, int layouts);

  /// No description provided for @profileSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get profileSeeAll;

  /// No description provided for @profileSessionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 session} other{{count} sessions}}'**
  String profileSessionCount(int count);

  /// No description provided for @drivenTracksTitle.
  ///
  /// In en, this message translates to:
  /// **'Your tracks'**
  String get drivenTracksTitle;

  /// No description provided for @drivenTracksOrder.
  ///
  /// In en, this message translates to:
  /// **'Most driven first'**
  String get drivenTracksOrder;

  /// No description provided for @drivenTracksBestLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get drivenTracksBestLap;

  /// No description provided for @scoreHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Scores'**
  String get scoreHistoryTitle;

  /// No description provided for @scoreHistoryAverage.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get scoreHistoryAverage;

  /// No description provided for @scoreHistoryHighest.
  ///
  /// In en, this message translates to:
  /// **'Highest'**
  String get scoreHistoryHighest;

  /// No description provided for @scoreHistorySession.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get scoreHistorySession;

  /// No description provided for @scoreHistoryOrder.
  ///
  /// In en, this message translates to:
  /// **'Highest first'**
  String get scoreHistoryOrder;

  /// No description provided for @scoreHistoryChart.
  ///
  /// In en, this message translates to:
  /// **'Scores of {count, plural, =1{1 session} other{{count} sessions}}, average {average}, highest {highest}'**
  String scoreHistoryChart(int count, int average, int highest);

  /// No description provided for @whereYouDroveTitle.
  ///
  /// In en, this message translates to:
  /// **'Where you drove'**
  String get whereYouDroveTitle;

  /// No description provided for @whereYouDroveDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get whereYouDroveDistance;

  /// No description provided for @whereYouDroveTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get whereYouDroveTime;

  /// No description provided for @whereYouDroveFreeDrives.
  ///
  /// In en, this message translates to:
  /// **'Free drives'**
  String get whereYouDroveFreeDrives;

  /// No description provided for @profileUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get profileUsernameLabel;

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

  /// No description provided for @profilePhotoNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Your details were saved, but your photo wasn\'t. Tap Save to try again.'**
  String get profilePhotoNotSaved;

  /// No description provided for @profilePhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'That photo couldn\'t be used. Check the app\'s camera and photo permissions.'**
  String get profilePhotoFailed;

  /// No description provided for @unitGShort.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get unitGShort;

  /// No description provided for @unitRpmShort.
  ///
  /// In en, this message translates to:
  /// **'rpm'**
  String get unitRpmShort;

  /// No description provided for @unitSecondsShort.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get unitSecondsShort;

  /// No description provided for @unitMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get unitMinutesShort;

  /// No description provided for @unitHoursShort.
  ///
  /// In en, this message translates to:
  /// **'hr'**
  String get unitHoursShort;

  /// No description provided for @unitFeetShort.
  ///
  /// In en, this message translates to:
  /// **'ft'**
  String get unitFeetShort;

  /// No description provided for @unitMetresShort.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get unitMetresShort;

  /// No description provided for @unitMphShort.
  ///
  /// In en, this message translates to:
  /// **'mph'**
  String get unitMphShort;

  /// No description provided for @unitKphShort.
  ///
  /// In en, this message translates to:
  /// **'km/h'**
  String get unitKphShort;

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

  /// No description provided for @errorUsernameTaken.
  ///
  /// In en, this message translates to:
  /// **'That username is unavailable'**
  String get errorUsernameTaken;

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

  /// No description provided for @gpsSourceNoDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'No GPS device paired'**
  String get gpsSourceNoDeviceTitle;

  /// No description provided for @gpsSourceNoDeviceBody.
  ///
  /// In en, this message translates to:
  /// **'Pair one to improve GPS accuracy.'**
  String get gpsSourceNoDeviceBody;

  /// No description provided for @gpsSourcePairAction.
  ///
  /// In en, this message translates to:
  /// **'Pair a GPS device'**
  String get gpsSourcePairAction;

  /// No description provided for @gpsSourceDevice.
  ///
  /// In en, this message translates to:
  /// **'GPS device'**
  String get gpsSourceDevice;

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

  /// No description provided for @gpsSourceDragyRate.
  ///
  /// In en, this message translates to:
  /// **'10 Hz'**
  String get gpsSourceDragyRate;

  /// Under the name of the GPS receiver sessions record from.
  ///
  /// In en, this message translates to:
  /// **'{rate} · In use'**
  String gpsSourceInUse(String rate);

  /// Button that makes a receiver the one sessions record from.
  ///
  /// In en, this message translates to:
  /// **'Use {name}'**
  String gpsSourceUse(String name);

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

  /// No description provided for @settingsColors.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get settingsColors;

  /// No description provided for @settingsColorSafe.
  ///
  /// In en, this message translates to:
  /// **'Colorblind-friendly colors'**
  String get settingsColorSafe;

  /// No description provided for @settingsColorSafeDetail.
  ///
  /// In en, this message translates to:
  /// **'Blue and orange, with extra labels and shapes'**
  String get settingsColorSafeDetail;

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
  /// **'Your account, sessions and tracks are deleted, and you can’t get them back.'**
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

  /// No description provided for @settingsAboutShareLog.
  ///
  /// In en, this message translates to:
  /// **'Share App Log'**
  String get settingsAboutShareLog;

  /// No description provided for @settingsAboutLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open that link.'**
  String get settingsAboutLinkFailed;

  /// No description provided for @settingsAboutVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({buildNumber})'**
  String settingsAboutVersionLabel(String version, String buildNumber);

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

  /// No description provided for @devicesRemoveSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this device?'**
  String get devicesRemoveSheetTitle;

  /// No description provided for @devicesRemoveSheetBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be unpaired from your account.'**
  String devicesRemoveSheetBody(String name);

  /// No description provided for @devicesRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get devicesRemoveConfirm;

  /// No description provided for @devicesBrandRaceBox.
  ///
  /// In en, this message translates to:
  /// **'RaceBox'**
  String get devicesBrandRaceBox;

  /// No description provided for @devicesBrandRaceBoxModels.
  ///
  /// In en, this message translates to:
  /// **'Mini, Mini S, Micro'**
  String get devicesBrandRaceBoxModels;

  /// No description provided for @devicesBrandDragy.
  ///
  /// In en, this message translates to:
  /// **'Dragy'**
  String get devicesBrandDragy;

  /// No description provided for @devicesBrandDragyModels.
  ///
  /// In en, this message translates to:
  /// **'Pro, DRG70'**
  String get devicesBrandDragyModels;

  /// No description provided for @devicesTypeAdapter.
  ///
  /// In en, this message translates to:
  /// **'OBD-II adapter'**
  String get devicesTypeAdapter;

  /// No description provided for @devicesTypeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unsupported device'**
  String get devicesTypeUnknown;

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
  /// **'Turn on Bluetooth on your phone, then try again.'**
  String get bluetoothOffSheetBody;

  /// No description provided for @bluetoothAccessSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth access is off'**
  String get bluetoothAccessSheetTitle;

  /// No description provided for @bluetoothAccessSheetBody.
  ///
  /// In en, this message translates to:
  /// **'Let Orion use Bluetooth in Settings.'**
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

  /// No description provided for @pairingGpsTitle.
  ///
  /// In en, this message translates to:
  /// **'Add GPS device'**
  String get pairingGpsTitle;

  /// No description provided for @pairingShowAllHint.
  ///
  /// In en, this message translates to:
  /// **'Don’t see your adapter? Some use an unrelated Bluetooth name.'**
  String get pairingShowAllHint;

  /// No description provided for @pairingShowAllAction.
  ///
  /// In en, this message translates to:
  /// **'Show all devices'**
  String get pairingShowAllAction;

  /// No description provided for @pairingNotAnAdapter.
  ///
  /// In en, this message translates to:
  /// **'{name} didn’t answer as an OBD-II adapter.'**
  String pairingNotAnAdapter(String name);

  /// No description provided for @pairingAdapterButton.
  ///
  /// In en, this message translates to:
  /// **'{name} isn’t paired with this phone yet. Hold its button for 3 seconds until the green light flashes quickly, then tap it again and accept the pairing request.'**
  String pairingAdapterButton(String name);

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

  /// No description provided for @pairingTypeAlreadyPaired.
  ///
  /// In en, this message translates to:
  /// **'You already have one of these paired. Remove it first.'**
  String get pairingTypeAlreadyPaired;

  /// No description provided for @pairingSignalLabel.
  ///
  /// In en, this message translates to:
  /// **'{rssi} dBm'**
  String pairingSignalLabel(int rssi);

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

  /// No description provided for @obdChannelsSkipped.
  ///
  /// In en, this message translates to:
  /// **'Adapter too slow'**
  String get obdChannelsSkipped;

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
  /// **'Value = raw × scale + offset.'**
  String get obdChannelFormulaHelp;

  /// No description provided for @obdChannelSave.
  ///
  /// In en, this message translates to:
  /// **'Save channel'**
  String get obdChannelSave;

  /// No description provided for @obdChannelDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete channel'**
  String get obdChannelDelete;

  /// No description provided for @obdChannelDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this channel?'**
  String get obdChannelDeleteTitle;

  /// No description provided for @obdChannelDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{channel}\nThis can\'t be undone.'**
  String obdChannelDeleteBody(String channel);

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

  /// No description provided for @scoreExecution.
  ///
  /// In en, this message translates to:
  /// **'Execution'**
  String get scoreExecution;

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

  /// No description provided for @scoreUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not scored'**
  String get scoreUnavailable;

  /// No description provided for @scoreLowConfidence.
  ///
  /// In en, this message translates to:
  /// **'Low confidence'**
  String get scoreLowConfidence;

  /// No description provided for @scoreReasonNoLaps.
  ///
  /// In en, this message translates to:
  /// **'Not applicable to a free drive'**
  String get scoreReasonNoLaps;

  /// No description provided for @scoreReasonInsufficientLaps.
  ///
  /// In en, this message translates to:
  /// **'Not enough clean laps'**
  String get scoreReasonInsufficientLaps;

  /// No description provided for @scoreReasonInsufficientSamples.
  ///
  /// In en, this message translates to:
  /// **'Not enough telemetry'**
  String get scoreReasonInsufficientSamples;

  /// No description provided for @scoreReasonNoSegments.
  ///
  /// In en, this message translates to:
  /// **'This layout has no sectors to compare'**
  String get scoreReasonNoSegments;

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
  /// **'Not enough data for an overall score'**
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

  /// No description provided for @freeDriveRecentre.
  ///
  /// In en, this message translates to:
  /// **'Back to the car'**
  String get freeDriveRecentre;

  /// No description provided for @freeDriveReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay drive'**
  String get freeDriveReplay;

  /// No description provided for @freeDriveReplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get freeDriveReplayTitle;

  /// No description provided for @freeDriveReplayTime.
  ///
  /// In en, this message translates to:
  /// **'Time of day'**
  String get freeDriveReplayTime;

  /// No description provided for @freeDriveReplayElapsed.
  ///
  /// In en, this message translates to:
  /// **'Time into the drive'**
  String get freeDriveReplayElapsed;

  /// No description provided for @freeDriveReplayTimelineLabel.
  ///
  /// In en, this message translates to:
  /// **'Drive timeline'**
  String get freeDriveReplayTimelineLabel;

  /// No description provided for @freeDriveReplayEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to replay'**
  String get freeDriveReplayEmptyTitle;

  /// No description provided for @freeDriveReplayEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This drive has no recorded position data.'**
  String get freeDriveReplayEmptyBody;

  /// No description provided for @freeDriveDriven.
  ///
  /// In en, this message translates to:
  /// **'driven'**
  String get freeDriveDriven;

  /// No description provided for @freeDriveTimeRange.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String freeDriveTimeRange(String start, String end);

  /// No description provided for @unitMilesShort.
  ///
  /// In en, this message translates to:
  /// **'mi'**
  String get unitMilesShort;

  /// No description provided for @unitKilometresShort.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get unitKilometresShort;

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
  /// **'A normal lap. Comparisons use these.'**
  String get lapQualityCleanBody;

  /// No description provided for @lapQualityOutBody.
  ///
  /// In en, this message translates to:
  /// **'Started from rest.'**
  String get lapQualityOutBody;

  /// No description provided for @lapQualityInBody.
  ///
  /// In en, this message translates to:
  /// **'Never crossed the finish line.'**
  String get lapQualityInBody;

  /// No description provided for @lapQualityTrafficBody.
  ///
  /// In en, this message translates to:
  /// **'Slowed by something other than your driving.'**
  String get lapQualityTrafficBody;

  /// No description provided for @lapQualityIncidentBody.
  ///
  /// In en, this message translates to:
  /// **'A spin or an off.'**
  String get lapQualityIncidentBody;

  /// No description provided for @lapQualityInvalidBody.
  ///
  /// In en, this message translates to:
  /// **'The data on this lap can\'t be trusted.'**
  String get lapQualityInvalidBody;

  /// No description provided for @lapQualityUnclassifiedBody.
  ///
  /// In en, this message translates to:
  /// **'Not judged yet.'**
  String get lapQualityUnclassifiedBody;

  /// No description provided for @lapInvalidTooFewSamples.
  ///
  /// In en, this message translates to:
  /// **'Too few GPS points were recorded on this lap.'**
  String get lapInvalidTooFewSamples;

  /// No description provided for @lapInvalidPoorGpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS accuracy was too poor on this lap.'**
  String get lapInvalidPoorGpsAccuracy;

  /// No description provided for @lapInvalidLowSampleRate.
  ///
  /// In en, this message translates to:
  /// **'The recording had gaps too long to trust.'**
  String get lapInvalidLowSampleRate;

  /// No description provided for @lapInvalidShortDistance.
  ///
  /// In en, this message translates to:
  /// **'It covered too little distance to be a full lap.'**
  String get lapInvalidShortDistance;

  /// No description provided for @lapInvalidGpsLostAtLine.
  ///
  /// In en, this message translates to:
  /// **'GPS dropped out at the start line, so the time is uncertain.'**
  String get lapInvalidGpsLostAtLine;

  /// No description provided for @analysisNoRacingLine.
  ///
  /// In en, this message translates to:
  /// **'Lap comparison isn\'t available at this track yet. This layout has no racing line, so two laps can\'t be lined up against each other.'**
  String get analysisNoRacingLine;

  /// No description provided for @analysisInvalidComparison.
  ///
  /// In en, this message translates to:
  /// **'Those two laps can\'t be compared. They don\'t cover the same stretch of track.'**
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

  /// No description provided for @cornerGForce.
  ///
  /// In en, this message translates to:
  /// **'{value}g'**
  String cornerGForce(String value);

  /// No description provided for @segmentsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'No splits or corners recorded for this layout.'**
  String get segmentsEmptyBody;

  /// No description provided for @ggDirection.
  ///
  /// In en, this message translates to:
  /// **'{direction, select, power{Accelerating} powerLeft{Accelerating + left} powerRight{Accelerating + right} brake{Braking} brakeLeft{Braking + left} brakeRight{Braking + right} left{Left} other{Right}}'**
  String ggDirection(String direction);

  /// No description provided for @ggNoteUnaligned.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t tell which way your device was facing, so directions aren\'t labeled.'**
  String get ggNoteUnaligned;

  /// No description provided for @sessionsEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Start timing'**
  String get sessionsEmptyAction;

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

  /// No description provided for @summaryAvgSpeed.
  ///
  /// In en, this message translates to:
  /// **'Avg speed'**
  String get summaryAvgSpeed;

  /// No description provided for @summaryDriverScore.
  ///
  /// In en, this message translates to:
  /// **'Driver score'**
  String get summaryDriverScore;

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

  /// No description provided for @summaryReplayLap.
  ///
  /// In en, this message translates to:
  /// **'Replay lap {number}'**
  String summaryReplayLap(int number);

  /// No description provided for @summaryVsPreviousBest.
  ///
  /// In en, this message translates to:
  /// **'vs previous best'**
  String get summaryVsPreviousBest;

  /// No description provided for @summaryFirstTimeHere.
  ///
  /// In en, this message translates to:
  /// **'First time here'**
  String get summaryFirstTimeHere;

  /// No description provided for @summaryFirstTimeInCar.
  ///
  /// In en, this message translates to:
  /// **'First time in this car'**
  String get summaryFirstTimeInCar;

  /// No description provided for @summaryTimeToBeat.
  ///
  /// In en, this message translates to:
  /// **'Now your time to beat'**
  String get summaryTimeToBeat;

  /// No description provided for @summaryLaps.
  ///
  /// In en, this message translates to:
  /// **'Laps'**
  String get summaryLaps;

  /// No description provided for @summaryLapAxis.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get summaryLapAxis;

  /// No description provided for @summaryLapsChartLabel.
  ///
  /// In en, this message translates to:
  /// **'Lap times by lap. Higher is quicker.'**
  String get summaryLapsChartLabel;

  /// No description provided for @summaryTimeLost.
  ///
  /// In en, this message translates to:
  /// **'Time lost'**
  String get summaryTimeLost;

  /// No description provided for @summaryVsBestSectors.
  ///
  /// In en, this message translates to:
  /// **'Lap {number} vs best sectors'**
  String summaryVsBestSectors(int number);

  /// No description provided for @summaryGForce.
  ///
  /// In en, this message translates to:
  /// **'{value} g'**
  String summaryGForce(String value);

  /// No description provided for @summaryHeading.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summaryHeading;

  /// No description provided for @summaryOnLap.
  ///
  /// In en, this message translates to:
  /// **'On lap {number}'**
  String summaryOnLap(int number);

  /// No description provided for @summaryOnOutLap.
  ///
  /// In en, this message translates to:
  /// **'On the out lap'**
  String get summaryOnOutLap;

  /// No description provided for @summaryTopSpeedMapLabel.
  ///
  /// In en, this message translates to:
  /// **'Where top speed was reached'**
  String get summaryTopSpeedMapLabel;

  /// No description provided for @summaryMaxG.
  ///
  /// In en, this message translates to:
  /// **'Max G'**
  String get summaryMaxG;

  /// No description provided for @summaryLateral.
  ///
  /// In en, this message translates to:
  /// **'Lat'**
  String get summaryLateral;

  /// No description provided for @summaryLongitudinal.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get summaryLongitudinal;

  /// No description provided for @freeDriveSpeedIn.
  ///
  /// In en, this message translates to:
  /// **'Speed, {unit}'**
  String freeDriveSpeedIn(String unit);

  /// No description provided for @freeDriveSpeedChartLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed over the drive'**
  String get freeDriveSpeedChartLabel;

  /// No description provided for @summaryMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get summaryMoreOptions;

  /// No description provided for @summaryShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get summaryShare;

  /// No description provided for @summaryExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get summaryExport;

  /// No description provided for @summaryDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get summaryDelete;

  /// No description provided for @shareSheetLabel.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareSheetLabel;

  /// No description provided for @sharePictureTall.
  ///
  /// In en, this message translates to:
  /// **'Tall picture'**
  String get sharePictureTall;

  /// No description provided for @sharePictureSquare.
  ///
  /// In en, this message translates to:
  /// **'Square picture'**
  String get sharePictureSquare;

  /// No description provided for @shareBackgroundDark.
  ///
  /// In en, this message translates to:
  /// **'Dark background'**
  String get shareBackgroundDark;

  /// No description provided for @shareBackgroundBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue background'**
  String get shareBackgroundBlue;

  /// No description provided for @shareBackgroundLight.
  ///
  /// In en, this message translates to:
  /// **'Light background'**
  String get shareBackgroundLight;

  /// No description provided for @shareRouteTrimmed.
  ///
  /// In en, this message translates to:
  /// **'The start and end of your route are left off.'**
  String get shareRouteTrimmed;

  /// No description provided for @shareRouteTooShort.
  ///
  /// In en, this message translates to:
  /// **'This drive is too short to show its route.'**
  String get shareRouteTooShort;

  /// No description provided for @shareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t share this picture.'**
  String get shareFailed;

  /// No description provided for @shareAppMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get shareAppMessages;

  /// No description provided for @shareAppInstagram.
  ///
  /// In en, this message translates to:
  /// **'Instagram'**
  String get shareAppInstagram;

  /// No description provided for @shareAppWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get shareAppWhatsapp;

  /// No description provided for @shareAppSnapchat.
  ///
  /// In en, this message translates to:
  /// **'Snapchat'**
  String get shareAppSnapchat;

  /// No description provided for @shareAppFacebook.
  ///
  /// In en, this message translates to:
  /// **'Facebook'**
  String get shareAppFacebook;

  /// No description provided for @shareAppX.
  ///
  /// In en, this message translates to:
  /// **'X'**
  String get shareAppX;

  /// No description provided for @shareMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get shareMore;

  /// No description provided for @shareVsPreviousBest.
  ///
  /// In en, this message translates to:
  /// **'vs previous best'**
  String get shareVsPreviousBest;

  /// No description provided for @shareLapTitle.
  ///
  /// In en, this message translates to:
  /// **'{time} at {track}'**
  String shareLapTitle(String time, String track);

  /// No description provided for @shareDriveTitle.
  ///
  /// In en, this message translates to:
  /// **'{distance} drive'**
  String shareDriveTitle(String distance);

  /// No description provided for @scoreBandExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get scoreBandExcellent;

  /// No description provided for @scoreBandGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get scoreBandGood;

  /// No description provided for @scoreBandFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get scoreBandFair;

  /// No description provided for @scoreBandNeedsWork.
  ///
  /// In en, this message translates to:
  /// **'Needs work'**
  String get scoreBandNeedsWork;

  /// Beside the driver score. The strength is one of the scoreStrength strings, e.g. very consistent.
  ///
  /// In en, this message translates to:
  /// **'New best, {strength}'**
  String scoreHeadlineNewBest(String strength);

  /// No description provided for @scoreHeadlineNewBestOnly.
  ///
  /// In en, this message translates to:
  /// **'New best lap'**
  String get scoreHeadlineNewBestOnly;

  /// No description provided for @scoreHeadlineFirstVisit.
  ///
  /// In en, this message translates to:
  /// **'First visit, {strength}'**
  String scoreHeadlineFirstVisit(String strength);

  /// No description provided for @scoreHeadlineFirstVisitOnly.
  ///
  /// In en, this message translates to:
  /// **'First visit done'**
  String get scoreHeadlineFirstVisitOnly;

  /// No description provided for @scoreHeadlineNothing.
  ///
  /// In en, this message translates to:
  /// **'Time to find'**
  String get scoreHeadlineNothing;

  /// No description provided for @scoreStrengthAllRound.
  ///
  /// In en, this message translates to:
  /// **'strong all round'**
  String get scoreStrengthAllRound;

  /// No description provided for @scoreStrengthConsistency.
  ///
  /// In en, this message translates to:
  /// **'consistent laps'**
  String get scoreStrengthConsistency;

  /// No description provided for @scoreStrengthConsistencyGreat.
  ///
  /// In en, this message translates to:
  /// **'very consistent'**
  String get scoreStrengthConsistencyGreat;

  /// No description provided for @scoreStrengthControl.
  ///
  /// In en, this message translates to:
  /// **'good car control'**
  String get scoreStrengthControl;

  /// No description provided for @scoreStrengthControlGreat.
  ///
  /// In en, this message translates to:
  /// **'great car control'**
  String get scoreStrengthControlGreat;

  /// No description provided for @scoreStrengthExecution.
  ///
  /// In en, this message translates to:
  /// **'close to the best sectors'**
  String get scoreStrengthExecution;

  /// No description provided for @scoreStrengthExecutionGreat.
  ///
  /// In en, this message translates to:
  /// **'best sectors in one lap'**
  String get scoreStrengthExecutionGreat;

  /// No description provided for @scorePacePreviousBest.
  ///
  /// In en, this message translates to:
  /// **'Previous best'**
  String get scorePacePreviousBest;

  /// No description provided for @scoreChartLapNumber.
  ///
  /// In en, this message translates to:
  /// **'Lap {number}'**
  String scoreChartLapNumber(int number);

  /// No description provided for @driverScoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Driver score'**
  String get driverScoreTitle;

  /// No description provided for @scoreG.
  ///
  /// In en, this message translates to:
  /// **'{g} g'**
  String scoreG(String g);

  /// No description provided for @scoreGPeak.
  ///
  /// In en, this message translates to:
  /// **'{g} g peak'**
  String scoreGPeak(String g);

  /// No description provided for @ggPeak.
  ///
  /// In en, this message translates to:
  /// **'Typical peak, all directions'**
  String get ggPeak;

  /// No description provided for @ggPeakUnaligned.
  ///
  /// In en, this message translates to:
  /// **'Typical peak, this direction'**
  String get ggPeakUnaligned;

  /// No description provided for @ggPeakDirection.
  ///
  /// In en, this message translates to:
  /// **'{direction, select, power{Typical peak, accelerating} powerLeft{Typical peak, accelerating left} powerRight{Typical peak, accelerating right} brake{Typical peak, braking} brakeLeft{Typical peak, braking left} brakeRight{Typical peak, braking right} left{Typical peak, turning left} other{Typical peak, turning right}}'**
  String ggPeakDirection(String direction);

  /// No description provided for @ggPeakOverall.
  ///
  /// In en, this message translates to:
  /// **'{peak} g overall'**
  String ggPeakOverall(String peak);

  /// No description provided for @scoreSecondsUnit.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get scoreSecondsUnit;

  /// No description provided for @scorePaceVsPrevious.
  ///
  /// In en, this message translates to:
  /// **'vs previous best'**
  String get scorePaceVsPrevious;

  /// No description provided for @scorePaceVsEstimate.
  ///
  /// In en, this message translates to:
  /// **'vs estimated best'**
  String get scorePaceVsEstimate;

  /// No description provided for @scorePaceSince.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String scorePaceSince(String date);

  /// No description provided for @scorePaceSessionsOn.
  ///
  /// In en, this message translates to:
  /// **'Sessions on {date}'**
  String scorePaceSessionsOn(String date);

  /// No description provided for @scoreLapTimes.
  ///
  /// In en, this message translates to:
  /// **'Lap times'**
  String get scoreLapTimes;

  /// No description provided for @scoreAverage.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get scoreAverage;

  /// No description provided for @scoreSpread.
  ///
  /// In en, this message translates to:
  /// **'Spread'**
  String get scoreSpread;

  /// No description provided for @scoreBySector.
  ///
  /// In en, this message translates to:
  /// **'By sector'**
  String get scoreBySector;

  /// No description provided for @scoreSector.
  ///
  /// In en, this message translates to:
  /// **'Sector {number}'**
  String scoreSector(int number);

  /// No description provided for @scoreSectorShort.
  ///
  /// In en, this message translates to:
  /// **'S{number}'**
  String scoreSectorShort(int number);

  /// No description provided for @scoreTurnShort.
  ///
  /// In en, this message translates to:
  /// **'T{number}'**
  String scoreTurnShort(int number);

  /// No description provided for @scoreSectorGraph.
  ///
  /// In en, this message translates to:
  /// **'{sector}, every lap'**
  String scoreSectorGraph(String sector);

  /// No description provided for @scoreSectorLosses.
  ///
  /// In en, this message translates to:
  /// **'Time lost in each sector'**
  String get scoreSectorLosses;

  /// No description provided for @scoreSectorRange.
  ///
  /// In en, this message translates to:
  /// **'Sector range'**
  String get scoreSectorRange;

  /// No description provided for @scoreCornerSpeed.
  ///
  /// In en, this message translates to:
  /// **'Corner speed'**
  String get scoreCornerSpeed;

  /// No description provided for @scoreCornerSpeedGap.
  ///
  /// In en, this message translates to:
  /// **'Lap-to-lap gap'**
  String get scoreCornerSpeedGap;

  /// No description provided for @scoreFirstLaps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{First lap} other{First {count} laps}}'**
  String scoreFirstLaps(int count);

  /// No description provided for @scoreLastLaps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Last lap} other{Last {count} laps}}'**
  String scoreLastLaps(int count);

  /// No description provided for @scorePerLap.
  ///
  /// In en, this message translates to:
  /// **'{change}s a lap'**
  String scorePerLap(String change);

  /// No description provided for @scoreLoadBraking.
  ///
  /// In en, this message translates to:
  /// **'Braking'**
  String get scoreLoadBraking;

  /// No description provided for @scoreLoadCornering.
  ///
  /// In en, this message translates to:
  /// **'Cornering'**
  String get scoreLoadCornering;

  /// No description provided for @scoreLoadAccelerating.
  ///
  /// In en, this message translates to:
  /// **'Accelerating'**
  String get scoreLoadAccelerating;

  /// No description provided for @scoreShareOfLap.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of lap'**
  String scoreShareOfLap(int percent);

  /// No description provided for @scoreZoneLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get scoreZoneLap;

  /// No description provided for @scoreBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get scoreBest;

  /// No description provided for @scoreBestLap.
  ///
  /// In en, this message translates to:
  /// **'Best lap'**
  String get scoreBestLap;

  /// No description provided for @scoreBestSectors.
  ///
  /// In en, this message translates to:
  /// **'Best sectors'**
  String get scoreBestSectors;

  /// No description provided for @scoreOptimalLap.
  ///
  /// In en, this message translates to:
  /// **'Optimal lap'**
  String get scoreOptimalLap;

  /// No description provided for @scoreSpeedChart.
  ///
  /// In en, this message translates to:
  /// **'Speed on lap {lap} and on the best sectors'**
  String scoreSpeedChart(int lap);

  /// No description provided for @scoreNoLaps.
  ///
  /// In en, this message translates to:
  /// **'Not enough clean laps to chart.'**
  String get scoreNoLaps;

  /// No description provided for @scorePaceChart.
  ///
  /// In en, this message translates to:
  /// **'Best lap by day'**
  String get scorePaceChart;

  /// No description provided for @scorePaceChartBySession.
  ///
  /// In en, this message translates to:
  /// **'Best lap by session'**
  String get scorePaceChartBySession;

  /// No description provided for @scoreSignedSeconds.
  ///
  /// In en, this message translates to:
  /// **'{delta}s'**
  String scoreSignedSeconds(String delta);

  /// No description provided for @scoreGgAccel.
  ///
  /// In en, this message translates to:
  /// **'Accelerate'**
  String get scoreGgAccel;

  /// No description provided for @scoreGgBrake.
  ///
  /// In en, this message translates to:
  /// **'Brake'**
  String get scoreGgBrake;

  /// No description provided for @scoreGgLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get scoreGgLeft;

  /// No description provided for @scoreGgRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get scoreGgRight;

  /// No description provided for @scoreGgDiagramLabel.
  ///
  /// In en, this message translates to:
  /// **'Grip used in each direction, peak {g}g'**
  String scoreGgDiagramLabel(String g);

  /// No description provided for @scoreGgDiagramLabelNoPeak.
  ///
  /// In en, this message translates to:
  /// **'Grip used in each direction'**
  String get scoreGgDiagramLabelNoPeak;

  /// No description provided for @scoreControlGrip.
  ///
  /// In en, this message translates to:
  /// **'Grip used'**
  String get scoreControlGrip;

  /// No description provided for @scoreControlSmoothness.
  ///
  /// In en, this message translates to:
  /// **'Smoothness'**
  String get scoreControlSmoothness;

  /// No description provided for @scoreDrilldownOpen.
  ///
  /// In en, this message translates to:
  /// **'{score}, {value}. Open details'**
  String scoreDrilldownOpen(String score, String value);

  /// No description provided for @lapsSplitsSegment.
  ///
  /// In en, this message translates to:
  /// **'S{number}'**
  String lapsSplitsSegment(int number);

  /// No description provided for @lapsSplitsPair.
  ///
  /// In en, this message translates to:
  /// **'S{first} and S{last} together'**
  String lapsSplitsPair(int first, int last);

  /// No description provided for @lapsSplitsRun.
  ///
  /// In en, this message translates to:
  /// **'S{first} to S{last} together'**
  String lapsSplitsRun(int first, int last);

  /// No description provided for @lapsSplitsTogetherNote.
  ///
  /// In en, this message translates to:
  /// **'“Together” means the GPS cut out where one sector ends and the next begins, so only their combined time is known.'**
  String get lapsSplitsTogetherNote;

  /// No description provided for @lapPlay.
  ///
  /// In en, this message translates to:
  /// **'Play lap'**
  String get lapPlay;

  /// No description provided for @timeLostTitle.
  ///
  /// In en, this message translates to:
  /// **'Time lost'**
  String get timeLostTitle;

  /// No description provided for @timeLostLap.
  ///
  /// In en, this message translates to:
  /// **'Lap {number} lost'**
  String timeLostLap(int number);

  /// No description provided for @timeLostLapGained.
  ///
  /// In en, this message translates to:
  /// **'Lap {number} gained'**
  String timeLostLapGained(int number);

  /// No description provided for @timeLostSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String timeLostSeconds(String seconds);

  /// No description provided for @timeLostOptimal.
  ///
  /// In en, this message translates to:
  /// **'Optimal {time}'**
  String timeLostOptimal(String time);

  /// No description provided for @timeLostSectorBest.
  ///
  /// In en, this message translates to:
  /// **'{time}, best is {best} on lap {number}'**
  String timeLostSectorBest(String time, String best, int number);

  /// No description provided for @timeLostSectorIsBest.
  ///
  /// In en, this message translates to:
  /// **'{time}, the best'**
  String timeLostSectorIsBest(String time);

  /// No description provided for @timeLostSectorMissing.
  ///
  /// In en, this message translates to:
  /// **'Not timed, best is {best} on lap {number}'**
  String timeLostSectorMissing(String best, int number);

  /// No description provided for @timeLostSectorPair.
  ///
  /// In en, this message translates to:
  /// **'Sectors {first} and {last} together'**
  String timeLostSectorPair(int first, int last);

  /// No description provided for @timeLostSectorRun.
  ///
  /// In en, this message translates to:
  /// **'Sectors {first} to {last} together'**
  String timeLostSectorRun(int first, int last);

  /// No description provided for @timeLostSectorsBest.
  ///
  /// In en, this message translates to:
  /// **'{time}, best times add up to {best}'**
  String timeLostSectorsBest(String time, String best);

  /// No description provided for @timeLostSectorsMissing.
  ///
  /// In en, this message translates to:
  /// **'Not timed, best times add up to {best}'**
  String timeLostSectorsMissing(String best);

  /// No description provided for @timeLostPerLap.
  ///
  /// In en, this message translates to:
  /// **'Time lost per lap'**
  String get timeLostPerLap;

  /// No description provided for @timeLostAlongLap.
  ///
  /// In en, this message translates to:
  /// **'Time lost along the lap'**
  String get timeLostAlongLap;

  /// No description provided for @timeLostPerTurn.
  ///
  /// In en, this message translates to:
  /// **'Time lost per turn'**
  String get timeLostPerTurn;

  /// No description provided for @timeLostBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get timeLostBest;

  /// No description provided for @timeLostChart.
  ///
  /// In en, this message translates to:
  /// **'Time lost along lap {number}'**
  String timeLostChart(int number);

  /// No description provided for @timeLostEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No sectors to compare'**
  String get timeLostEmptyTitle;

  /// No description provided for @timeLostEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This needs a layout with sectors and a clean lap through each one.'**
  String get timeLostEmptyBody;

  /// No description provided for @turnsTitle.
  ///
  /// In en, this message translates to:
  /// **'Turns'**
  String get turnsTitle;

  /// No description provided for @turnsNeedGpsDevice.
  ///
  /// In en, this message translates to:
  /// **'Timing a single turn needs a GPS device.'**
  String get turnsNeedGpsDevice;

  /// No description provided for @turnsVsQuickest.
  ///
  /// In en, this message translates to:
  /// **'vs the quickest'**
  String get turnsVsQuickest;

  /// No description provided for @turnsUsual.
  ///
  /// In en, this message translates to:
  /// **'Usual'**
  String get turnsUsual;

  /// No description provided for @turnsQuickest.
  ///
  /// In en, this message translates to:
  /// **'Quickest'**
  String get turnsQuickest;

  /// No description provided for @turnsGoingIn.
  ///
  /// In en, this message translates to:
  /// **'Going in'**
  String get turnsGoingIn;

  /// No description provided for @turnsMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get turnsMiddle;

  /// No description provided for @turnsComingOut.
  ///
  /// In en, this message translates to:
  /// **'Coming out'**
  String get turnsComingOut;

  /// No description provided for @turnsSpeedGraph.
  ///
  /// In en, this message translates to:
  /// **'Speed through the turn, usual and quickest'**
  String get turnsSpeedGraph;

  /// No description provided for @turnsQuickestDid.
  ///
  /// In en, this message translates to:
  /// **'The quickest pass {gain}.'**
  String turnsQuickestDid(String gain);

  /// No description provided for @turnsQuickestDidBoth.
  ///
  /// In en, this message translates to:
  /// **'The quickest pass {first} and {second}.'**
  String turnsQuickestDidBoth(String first, String second);

  /// No description provided for @turnsFasterIn.
  ///
  /// In en, this message translates to:
  /// **'came in {speed} faster'**
  String turnsFasterIn(String speed);

  /// No description provided for @turnsBrakesLater.
  ///
  /// In en, this message translates to:
  /// **'braked {distance} later'**
  String turnsBrakesLater(String distance);

  /// No description provided for @turnsBrakesEarlier.
  ///
  /// In en, this message translates to:
  /// **'braked {distance} earlier'**
  String turnsBrakesEarlier(String distance);

  /// No description provided for @turnsFasterMiddle.
  ///
  /// In en, this message translates to:
  /// **'carried {speed} more through the middle'**
  String turnsFasterMiddle(String speed);

  /// No description provided for @turnsSoonerOnPower.
  ///
  /// In en, this message translates to:
  /// **'picked up speed {distance} sooner'**
  String turnsSoonerOnPower(String distance);

  /// No description provided for @turnsFasterOut.
  ///
  /// In en, this message translates to:
  /// **'left {speed} faster'**
  String turnsFasterOut(String speed);

  /// No description provided for @turnsSeeLine.
  ///
  /// In en, this message translates to:
  /// **'See the line'**
  String get turnsSeeLine;

  /// No description provided for @turnsMap.
  ///
  /// In en, this message translates to:
  /// **'Track map'**
  String get turnsMap;

  /// No description provided for @turnsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No turns to compare'**
  String get turnsEmptyTitle;

  /// No description provided for @turnsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This needs a layout with turns, at least three clean laps, and a faster GPS than the phone’s.'**
  String get turnsEmptyBody;

  /// No description provided for @lapTimesColumnLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get lapTimesColumnLap;

  /// No description provided for @tracksConfigCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 layout} other{{count} layouts}}'**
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

  /// No description provided for @lapTimesLegendBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get lapTimesLegendBest;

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

  /// No description provided for @settingsCircuit.
  ///
  /// In en, this message translates to:
  /// **'Driving'**
  String get settingsCircuit;

  /// No description provided for @settingsCircuitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ending when you park'**
  String get settingsCircuitSubtitle;

  /// No description provided for @settingsEndWhenParked.
  ///
  /// In en, this message translates to:
  /// **'End when parked'**
  String get settingsEndWhenParked;

  /// No description provided for @settingsEndWhenParkedDetail.
  ///
  /// In en, this message translates to:
  /// **'Ends the session when you\'ve stopped driving.'**
  String get settingsEndWhenParkedDetail;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacy;

  /// No description provided for @settingsPrivacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Who can see your profile, and app reports'**
  String get settingsPrivacySubtitle;

  /// No description provided for @settingsShareUsage.
  ///
  /// In en, this message translates to:
  /// **'Share usage and crash reports'**
  String get settingsShareUsage;

  /// No description provided for @settingsShareUsageDetail.
  ///
  /// In en, this message translates to:
  /// **'How you use the app, and a report when it fails. They carry your account ID, but not your name or email.'**
  String get settingsShareUsageDetail;

  /// No description provided for @usageConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Help improve Orion?'**
  String get usageConsentTitle;

  /// No description provided for @usageConsentBody.
  ///
  /// In en, this message translates to:
  /// **'Share how you use the app, and a report when it fails. They carry your account ID, but not your name or email. You can change this in Settings.'**
  String get usageConsentBody;

  /// No description provided for @usageConsentAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get usageConsentAllow;

  /// No description provided for @usageConsentDecline.
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get usageConsentDecline;

  /// No description provided for @reportProblemTitle.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblemTitle;

  /// No description provided for @reportProblemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us what went wrong'**
  String get reportProblemSubtitle;

  /// No description provided for @reportProblemNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'What went wrong?'**
  String get reportProblemNoteLabel;

  /// No description provided for @reportProblemNoteHint.
  ///
  /// In en, this message translates to:
  /// **'What you were doing, and what happened'**
  String get reportProblemNoteHint;

  /// No description provided for @reportProblemNoteRequired.
  ///
  /// In en, this message translates to:
  /// **'Tell us what went wrong first.'**
  String get reportProblemNoteRequired;

  /// No description provided for @reportProblemLogDetail.
  ///
  /// In en, this message translates to:
  /// **'Your note goes to us with the app’s log. That holds what the app did recently, data from your car, which can include its VIN, and the places where you crossed a timing line.'**
  String get reportProblemLogDetail;

  /// No description provided for @reportProblemSend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get reportProblemSend;

  /// No description provided for @reportProblemSent.
  ///
  /// In en, this message translates to:
  /// **'Thanks. We have your report.'**
  String get reportProblemSent;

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

  /// No description provided for @stopwatchFaster.
  ///
  /// In en, this message translates to:
  /// **'Faster'**
  String get stopwatchFaster;

  /// No description provided for @stopwatchSlower.
  ///
  /// In en, this message translates to:
  /// **'Slower'**
  String get stopwatchSlower;

  /// No description provided for @stopwatchGapToSessionBest.
  ///
  /// In en, this message translates to:
  /// **'Gap to best lap'**
  String get stopwatchGapToSessionBest;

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

  /// No description provided for @stopwatchPredictedLap.
  ///
  /// In en, this message translates to:
  /// **'Predicted'**
  String get stopwatchPredictedLap;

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

  /// No description provided for @sessionSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Session saved'**
  String get sessionSavedTitle;

  /// No description provided for @sessionSavedAutoEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended when you left the track.'**
  String get sessionSavedAutoEnded;

  /// No description provided for @sessionSavedNoLaps.
  ///
  /// In en, this message translates to:
  /// **'You didn\'t cross the start line. Saved as a free drive.'**
  String get sessionSavedNoLaps;

  /// No description provided for @sessionSavedParked.
  ///
  /// In en, this message translates to:
  /// **'Ended after you parked.'**
  String get sessionSavedParked;

  /// No description provided for @sessionSavedBestLap.
  ///
  /// In en, this message translates to:
  /// **'best lap'**
  String get sessionSavedBestLap;

  /// No description provided for @sessionSavedUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get sessionSavedUploading;

  /// No description provided for @sessionSavedUploadingPercent.
  ///
  /// In en, this message translates to:
  /// **'Uploading {percent}%'**
  String sessionSavedUploadingPercent(int percent);

  /// No description provided for @sessionSavedUploadFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing upload…'**
  String get sessionSavedUploadFinishing;

  /// No description provided for @sessionSavedUploadingBody.
  ///
  /// In en, this message translates to:
  /// **'You can leave this screen. If you close Orion, it uploads next time you open it.'**
  String get sessionSavedUploadingBody;

  /// No description provided for @sessionSavedUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get sessionSavedUploaded;

  /// No description provided for @sessionSavedSyncingBody.
  ///
  /// In en, this message translates to:
  /// **'Loading your summary…'**
  String get sessionSavedSyncingBody;

  /// No description provided for @sessionSavedWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'You can leave this screen. Orion keeps trying while it\'s open, and when you next open it.'**
  String get sessionSavedWaitingBody;

  /// No description provided for @sessionSavedViewSummary.
  ///
  /// In en, this message translates to:
  /// **'View summary'**
  String get sessionSavedViewSummary;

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
  /// **'Tap the outline to add a split. Tap a split to remove it. Optional. Skip it and Orion uses equal thirds.'**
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
  /// **'{count, plural, =1{1 layout} other{{count} layouts}}'**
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

  /// No description provided for @timerLayoutPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Which layout are you driving?'**
  String get timerLayoutPickerTitle;

  /// No description provided for @trackEditTrackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rename it, or change the vehicles it is for.'**
  String get trackEditTrackSubtitle;

  /// No description provided for @explainOpen.
  ///
  /// In en, this message translates to:
  /// **'About {title}'**
  String explainOpen(String title);

  /// No description provided for @explainMeasuresHeading.
  ///
  /// In en, this message translates to:
  /// **'What it measures'**
  String get explainMeasuresHeading;

  /// No description provided for @explainMeasuredHeading.
  ///
  /// In en, this message translates to:
  /// **'How it’s measured'**
  String get explainMeasuredHeading;

  /// No description provided for @explainMeansHeading.
  ///
  /// In en, this message translates to:
  /// **'What it means'**
  String get explainMeansHeading;

  /// No description provided for @explainOverallLine.
  ///
  /// In en, this message translates to:
  /// **'How well you drove this session.'**
  String get explainOverallLine;

  /// No description provided for @explainOverallMeasures.
  ///
  /// In en, this message translates to:
  /// **'Your driving across the whole session, out of 100. You’re only ever scored against yourself, never against other drivers.'**
  String get explainOverallMeasures;

  /// No description provided for @explainOverallMeans.
  ///
  /// In en, this message translates to:
  /// **'Higher is better. Your lowest score below is the best place to start next time.'**
  String get explainOverallMeans;

  /// No description provided for @explainPaceLine.
  ///
  /// In en, this message translates to:
  /// **'Your best lap against your best here before this session.'**
  String get explainPaceLine;

  /// No description provided for @explainPaceMeasures.
  ///
  /// In en, this message translates to:
  /// **'How quick you were at this layout, compared with yourself.'**
  String get explainPaceMeasures;

  /// No description provided for @explainPaceMeans.
  ///
  /// In en, this message translates to:
  /// **'A high score means you’re finding new speed here. A lower one means you were off your best, which can also be down to traffic, weather or tires.'**
  String get explainPaceMeans;

  /// No description provided for @explainConsistencyLine.
  ///
  /// In en, this message translates to:
  /// **'How close your laps were to each other.'**
  String get explainConsistencyLine;

  /// No description provided for @explainConsistencyMeasures.
  ///
  /// In en, this message translates to:
  /// **'How well you can repeat the same lap.'**
  String get explainConsistencyMeasures;

  /// No description provided for @explainConsistencyMeans.
  ///
  /// In en, this message translates to:
  /// **'The closer your laps, the higher the score. The shaded band shows where most of them landed.\n\nThe sectors and turns with the most variation are the ones to practice.'**
  String get explainConsistencyMeans;

  /// No description provided for @explainControlLine.
  ///
  /// In en, this message translates to:
  /// **'How much of the car’s grip you used, and how smoothly.'**
  String get explainControlLine;

  /// No description provided for @explainControlMeasures.
  ///
  /// In en, this message translates to:
  /// **'How hard you leaned on the tires in every direction, and how gently you got there.'**
  String get explainControlMeasures;

  /// No description provided for @explainControlMeans.
  ///
  /// In en, this message translates to:
  /// **'Long petals all the way round mean you use the grip everywhere. Short ones between Brake and the sides mean you rarely brake and turn together. A short Accelerate petal is usually the engine’s limit, not yours.'**
  String get explainControlMeans;

  /// No description provided for @explainControlPeak.
  ///
  /// In en, this message translates to:
  /// **'Typical peak'**
  String get explainControlPeak;

  /// No description provided for @explainControlPeakMeans.
  ///
  /// In en, this message translates to:
  /// **'is the hardest you push regularly, in g. At 1 g, you’re pushed as hard as your own weight. Max G is your single hardest moment, so it won’t match.'**
  String get explainControlPeakMeans;

  /// No description provided for @explainExecutionLine.
  ///
  /// In en, this message translates to:
  /// **'How close your best lap came to your best sectors put together.'**
  String get explainExecutionLine;

  /// No description provided for @explainExecutionMeasures.
  ///
  /// In en, this message translates to:
  /// **'How much of your best driving made it into one lap.'**
  String get explainExecutionMeasures;

  /// No description provided for @explainExecutionMeans.
  ///
  /// In en, this message translates to:
  /// **'A high score means your best lap was close to your best everywhere. A low one means the speed is there, but spread over different laps.'**
  String get explainExecutionMeans;

  /// No description provided for @explainImprovementLine.
  ///
  /// In en, this message translates to:
  /// **'Whether you got quicker as the session went on.'**
  String get explainImprovementLine;

  /// No description provided for @explainImprovementMeasures.
  ///
  /// In en, this message translates to:
  /// **'The trend in your lap times over the session.'**
  String get explainImprovementMeasures;

  /// No description provided for @explainImprovementMeans.
  ///
  /// In en, this message translates to:
  /// **'A high score means you kept finding time. A low one means your laps got slower, often from worn tires or a tired driver.'**
  String get explainImprovementMeans;

  /// No description provided for @explainTimeLostLine.
  ///
  /// In en, this message translates to:
  /// **'How far each lap was off your best sectors put together.'**
  String get explainTimeLostLine;

  /// No description provided for @explainTimeLostMeasures.
  ///
  /// In en, this message translates to:
  /// **'The time you left on the track on each lap.'**
  String get explainTimeLostMeasures;

  /// No description provided for @explainTimeLostMeasured.
  ///
  /// In en, this message translates to:
  /// **'Your best time in each sector is added up to make the optimal lap. Time lost is the difference between your lap and that.\n\nThe graph adds it up from the start line to the finish.'**
  String get explainTimeLostMeasured;

  /// No description provided for @explainTimeLostMeans.
  ///
  /// In en, this message translates to:
  /// **'This is time you’ve already shown you can find. Where the line drops, you were losing time. Where it’s flat, you were matching your best.'**
  String get explainTimeLostMeans;

  /// No description provided for @explainTurnsLine.
  ///
  /// In en, this message translates to:
  /// **'What each turn usually costs you.'**
  String get explainTurnsLine;

  /// No description provided for @explainTurnsMeasures.
  ///
  /// In en, this message translates to:
  /// **'The gap between your usual time through a turn and your quickest.'**
  String get explainTurnsMeasures;

  /// No description provided for @explainTurnsMeasured.
  ///
  /// In en, this message translates to:
  /// **'Each turn is timed on every clean lap, including the run in and the run out.'**
  String get explainTurnsMeasured;

  /// No description provided for @explainTurnsMeans.
  ///
  /// In en, this message translates to:
  /// **'The tallest bar is where you have the most to gain. The graph shows whether you lose it going in, in the middle, or coming out.'**
  String get explainTurnsMeans;

  /// No description provided for @menuShared.
  ///
  /// In en, this message translates to:
  /// **'Shared with you'**
  String get menuShared;

  /// No description provided for @menuRequestsSemantic.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 follow request waiting} other{{count} follow requests waiting}}'**
  String menuRequestsSemantic(int count);

  /// No description provided for @driversFindTitle.
  ///
  /// In en, this message translates to:
  /// **'Find drivers'**
  String get driversFindTitle;

  /// No description provided for @driversSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get driversSearchHint;

  /// No description provided for @driversSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear the username'**
  String get driversSearchClear;

  /// No description provided for @driversSearchIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Look up a driver'**
  String get driversSearchIntroTitle;

  /// No description provided for @driversSearchIntroBody.
  ///
  /// In en, this message translates to:
  /// **'Type a username. A private profile only shows up when you type all of it.'**
  String get driversSearchIntroBody;

  /// No description provided for @driversSearchNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No driver found'**
  String get driversSearchNoneTitle;

  /// No description provided for @driversSearchNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling. A private profile only shows up when you type the whole username.'**
  String get driversSearchNoneBody;

  /// No description provided for @driverUsername.
  ///
  /// In en, this message translates to:
  /// **'@{username}'**
  String driverUsername(String username);

  /// No description provided for @driverFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get driverFollow;

  /// No description provided for @driverFollowBack.
  ///
  /// In en, this message translates to:
  /// **'Follow back'**
  String get driverFollowBack;

  /// No description provided for @driverRequested.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get driverRequested;

  /// No description provided for @driverFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get driverFollowing;

  /// No description provided for @driverAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get driverAccept;

  /// No description provided for @driverDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get driverDecline;

  /// No description provided for @driverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get driverRemove;

  /// No description provided for @driverUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get driverUnblock;

  /// No description provided for @driverUnfollowTitle.
  ///
  /// In en, this message translates to:
  /// **'Unfollow {name}?'**
  String driverUnfollowTitle(String name);

  /// No description provided for @driverUnfollowBody.
  ///
  /// In en, this message translates to:
  /// **'Their profile is private, so you\'ll have to ask to follow them again.'**
  String get driverUnfollowBody;

  /// No description provided for @driverUnfollow.
  ///
  /// In en, this message translates to:
  /// **'Unfollow'**
  String get driverUnfollow;

  /// No description provided for @driverRemoveFollower.
  ///
  /// In en, this message translates to:
  /// **'Remove from followers'**
  String get driverRemoveFollower;

  /// No description provided for @driverRemoveFollowerTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String driverRemoveFollowerTitle(String name);

  /// No description provided for @driverRemoveFollowerBody.
  ///
  /// In en, this message translates to:
  /// **'They won\'t be told. If your profile is private, they\'ll stop seeing your sessions.'**
  String get driverRemoveFollowerBody;

  /// No description provided for @driverBlock.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get driverBlock;

  /// No description provided for @driverBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String driverBlockTitle(String name);

  /// No description provided for @driverBlockBody.
  ///
  /// In en, this message translates to:
  /// **'You won\'t see each other\'s profiles or sessions. They won\'t be told.'**
  String get driverBlockBody;

  /// No description provided for @driverReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get driverReport;

  /// No description provided for @driverReportNote.
  ///
  /// In en, this message translates to:
  /// **'About @{username}: '**
  String driverReportNote(String username);

  /// No description provided for @driverMenu.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get driverMenu;

  /// No description provided for @driverAskedToFollow.
  ///
  /// In en, this message translates to:
  /// **'{name} asked to follow you'**
  String driverAskedToFollow(String name);

  /// No description provided for @driverLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'This profile is private'**
  String get driverLockedTitle;

  /// No description provided for @driverLockedBody.
  ///
  /// In en, this message translates to:
  /// **'Follow {name} to see their sessions. They have to accept first.'**
  String driverLockedBody(String name);

  /// No description provided for @driverLockedRequestedBody.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to accept your request.'**
  String driverLockedRequestedBody(String name);

  /// No description provided for @driverGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This driver isn\'t available'**
  String get driverGoneTitle;

  /// No description provided for @driverGoneBody.
  ///
  /// In en, this message translates to:
  /// **'They may have deleted their account.'**
  String get driverGoneBody;

  /// No description provided for @driverNoSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'No sessions to see'**
  String get driverNoSessionsTitle;

  /// No description provided for @driverNoSessionsBody.
  ///
  /// In en, this message translates to:
  /// **'Sessions {name} shares show up here.'**
  String driverNoSessionsBody(String name);

  /// No description provided for @driverSessionsSection.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get driverSessionsSection;

  /// No description provided for @profileFollowers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{follower} other{followers}}'**
  String profileFollowers(int count);

  /// No description provided for @profileFollowing.
  ///
  /// In en, this message translates to:
  /// **'following'**
  String get profileFollowing;

  /// No description provided for @profileRequests.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 follow request} other{{count} follow requests}}'**
  String profileRequests(int count);

  /// No description provided for @profileRequestsBody.
  ///
  /// In en, this message translates to:
  /// **'Accept or decline'**
  String get profileRequestsBody;

  /// No description provided for @profileIsPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private profile'**
  String get profileIsPrivate;

  /// No description provided for @profileIsPublic.
  ///
  /// In en, this message translates to:
  /// **'Public profile'**
  String get profileIsPublic;

  /// No description provided for @followersTitle.
  ///
  /// In en, this message translates to:
  /// **'Followers'**
  String get followersTitle;

  /// No description provided for @followersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No followers yet'**
  String get followersEmptyTitle;

  /// No description provided for @followersEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Followers see your profile, and every session you haven\'t made private.'**
  String get followersEmptyBody;

  /// No description provided for @followingTitle.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get followingTitle;

  /// No description provided for @followingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Not following anyone yet'**
  String get followingEmptyTitle;

  /// No description provided for @followingEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Follow a driver to see their sessions.'**
  String get followingEmptyBody;

  /// No description provided for @requestsTitle.
  ///
  /// In en, this message translates to:
  /// **'Follow requests'**
  String get requestsTitle;

  /// No description provided for @requestsIntro.
  ///
  /// In en, this message translates to:
  /// **'Drivers you accept see your profile, and every session you haven\'t made private.'**
  String get requestsIntro;

  /// No description provided for @requestsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No requests waiting'**
  String get requestsEmptyTitle;

  /// No description provided for @requestsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Drivers who ask to follow you show up here.'**
  String get requestsEmptyBody;

  /// No description provided for @blockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked drivers'**
  String get blockedTitle;

  /// No description provided for @blockedEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No one is blocked'**
  String get blockedEmptyTitle;

  /// No description provided for @blockedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'A driver you block can\'t find you, follow you or open your sessions.'**
  String get blockedEmptyBody;

  /// No description provided for @sharingNeedsProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your profile first'**
  String get sharingNeedsProfileTitle;

  /// No description provided for @sharingNeedsProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Drivers find each other by username, so you need one too.'**
  String get sharingNeedsProfileBody;

  /// No description provided for @sharedEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing shared yet'**
  String get sharedEmptyTitle;

  /// No description provided for @sharedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Sessions from drivers you follow show up here, and so does any session shared with you.'**
  String get sharedEmptyBody;

  /// No description provided for @sharedSessionGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This session isn\'t available'**
  String get sharedSessionGoneTitle;

  /// No description provided for @sharedSessionGoneBody.
  ///
  /// In en, this message translates to:
  /// **'Its driver may have deleted it, or changed who can see it.'**
  String get sharedSessionGoneBody;

  /// No description provided for @sharedSessionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from my list'**
  String get sharedSessionRemove;

  /// No description provided for @sharedSessionSeeProfile.
  ///
  /// In en, this message translates to:
  /// **'See {name}\'s profile'**
  String sharedSessionSeeProfile(String name);

  /// No description provided for @sharedDriveHiddenEnds.
  ///
  /// In en, this message translates to:
  /// **'The roads around the start and end aren\'t shown.'**
  String get sharedDriveHiddenEnds;

  /// No description provided for @accessTitle.
  ///
  /// In en, this message translates to:
  /// **'Who can see this'**
  String get accessTitle;

  /// No description provided for @accessFollowers.
  ///
  /// In en, this message translates to:
  /// **'Your followers'**
  String get accessFollowers;

  /// No description provided for @accessFollowersDetail.
  ///
  /// In en, this message translates to:
  /// **'Drivers you\'ve accepted'**
  String get accessFollowersDetail;

  /// No description provided for @accessEveryone.
  ///
  /// In en, this message translates to:
  /// **'Anyone on Orion'**
  String get accessEveryone;

  /// No description provided for @accessEveryoneDetail.
  ///
  /// In en, this message translates to:
  /// **'Your profile is public'**
  String get accessEveryoneDetail;

  /// No description provided for @accessPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only you'**
  String get accessPrivate;

  /// No description provided for @accessPrivateDetail.
  ///
  /// In en, this message translates to:
  /// **'And drivers you share it with below'**
  String get accessPrivateDetail;

  /// No description provided for @accessSharedSection.
  ///
  /// In en, this message translates to:
  /// **'Shared with'**
  String get accessSharedSection;

  /// No description provided for @accessAddDriver.
  ///
  /// In en, this message translates to:
  /// **'Share with a driver'**
  String get accessAddDriver;

  /// No description provided for @accessAddDriverTitle.
  ///
  /// In en, this message translates to:
  /// **'Share with'**
  String get accessAddDriverTitle;

  /// No description provided for @accessShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get accessShare;

  /// No description provided for @accessShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get accessShared;

  /// No description provided for @accessDriveNote.
  ///
  /// In en, this message translates to:
  /// **'The roads around the start and end are hidden from everyone else.'**
  String get accessDriveNote;

  /// No description provided for @accessReadOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'Other drivers can look at a session. They can\'t change it, export it or see your car.'**
  String get accessReadOnlyNote;

  /// No description provided for @settingsProfileVisibility.
  ///
  /// In en, this message translates to:
  /// **'Who can see your profile'**
  String get settingsProfileVisibility;

  /// No description provided for @settingsProfilePrivate.
  ///
  /// In en, this message translates to:
  /// **'Only followers you accept'**
  String get settingsProfilePrivate;

  /// No description provided for @settingsProfilePrivateDetail.
  ///
  /// In en, this message translates to:
  /// **'Others see your username, first name and last initial'**
  String get settingsProfilePrivateDetail;

  /// No description provided for @settingsProfilePublic.
  ///
  /// In en, this message translates to:
  /// **'Anyone on Orion'**
  String get settingsProfilePublic;

  /// No description provided for @settingsProfilePublicDetail.
  ///
  /// In en, this message translates to:
  /// **'Anyone can follow you and see your sessions'**
  String get settingsProfilePublicDetail;

  /// No description provided for @settingsProfileVisibilityNote.
  ///
  /// In en, this message translates to:
  /// **'Private sessions stay private either way. Free drives start out private.'**
  String get settingsProfileVisibilityNote;

  /// No description provided for @settingsMakePublicTitle.
  ///
  /// In en, this message translates to:
  /// **'Make your profile public?'**
  String get settingsMakePublicTitle;

  /// No description provided for @settingsMakePublicBody.
  ///
  /// In en, this message translates to:
  /// **'Anyone on Orion will see your name, your photo and every session you haven\'t made private. Drivers waiting to follow you are accepted.'**
  String get settingsMakePublicBody;

  /// No description provided for @settingsMakePublicConfirm.
  ///
  /// In en, this message translates to:
  /// **'Make it public'**
  String get settingsMakePublicConfirm;

  /// No description provided for @settingsUsageSection.
  ///
  /// In en, this message translates to:
  /// **'App reports'**
  String get settingsUsageSection;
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
