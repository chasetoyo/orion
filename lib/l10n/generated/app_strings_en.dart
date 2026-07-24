// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppStringsEn extends AppStrings {
  AppStringsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'RaceLine';

  @override
  String get appTagline => 'A pocket race engineer';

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
  String get authSignInTitle => 'Welcome back';

  @override
  String get authSignInSubtitle => 'Sign in to pick up where you left off.';

  @override
  String get authSignUpTitle => 'Create your account';

  @override
  String get authSignUpSubtitle =>
      'Track days, laps and telemetry — all in one place.';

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
  String get authPasswordHint => 'At least 8 characters';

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
  String get authSignOutSheetTitle => 'Sign out of RaceLine?';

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
  String get errorAuthConfigMissing =>
      'Auth isn\'t configured yet. Fill in the Firebase placeholders.';

  @override
  String get tabTracks => 'Tracks';

  @override
  String get tabSessions => 'Sessions';

  @override
  String get tabLive => 'Live';

  @override
  String get tabProfile => 'Profile';

  @override
  String get menuTitle => 'Menu';

  @override
  String get menuSettings => 'Settings';

  @override
  String get menuLeaderboard => 'Leaderboard';

  @override
  String get menuVehicle => 'Vehicle & OBD2';

  @override
  String get menuAbout => 'About';

  @override
  String menuSignedInAs(String email) {
    return 'Signed in as $email';
  }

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
  String get sessionsTitle => 'Sessions';

  @override
  String get sessionsEmptyTitle => 'No sessions recorded';

  @override
  String get sessionsEmptyBody =>
      'Pick a track, connect your adapter and your first session will show up here.';

  @override
  String get liveTitle => 'Live';

  @override
  String get liveEmptyTitle => 'Nobody on track';

  @override
  String get liveEmptyBody =>
      'Opted-in drivers appear here in real time while a session is running.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileDisplayNameLabel => 'Display name';

  @override
  String get profileVehicleLabel => 'Vehicle';

  @override
  String get profileSessionHistory => 'Session history';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsThemeSystem => 'Match system';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsUnits => 'Units';

  @override
  String get settingsUnitsImperial => 'mph';

  @override
  String get settingsUnitsMetric => 'km/h';

  @override
  String get settingsAccount => 'Account';

  @override
  String get comingSoonLabel => 'Coming soon';
}
