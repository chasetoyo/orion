import '../../l10n/generated/app_strings.dart';

/// Every recoverable error in the app is one of these.
///
/// Services never throw raw platform exceptions past their own boundary — they
/// map to an [AppFailure] so the UI never has to know whether the identity
/// provider is Firebase or the transport is Dio. [describe] resolves the
/// localized message, which keeps error copy in the ARB file and out of widgets.
sealed class AppFailure implements Exception {
  const AppFailure({this.cause, this.stackTrace});

  /// The underlying error, kept for logging. Never shown to the user.
  final Object? cause;
  final StackTrace? stackTrace;

  /// [error] as a failure, for a screen handed whatever a provider threw.
  static AppFailure of(Object? error) =>
      error is AppFailure ? error : UnknownFailure(cause: error);

  /// The whole message as one line, for a notice.
  String describe(AppStrings strings);

  /// The same message as a heading and a sentence, for a screen or a sheet that
  /// has room for both.
  String title(AppStrings strings) => strings.errorTitle;
  String detail(AppStrings strings) => describe(strings);

  @override
  String toString() => '$runtimeType(cause: $cause)';
}

/// The server never answered. One message for all of them: checking the
/// network is the only thing the driver can do about any.
sealed class ConnectionFailure extends AppFailure {
  const ConnectionFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorNetwork;

  @override
  String title(AppStrings strings) => strings.errorNetworkTitle;

  @override
  String detail(AppStrings strings) => strings.errorNetworkBody;
}

/// The server answered with an error, or something broke that the driver can't
/// fix. One message for all of them: which status it was is not theirs to act
/// on. An error that they can act on gets its own type instead.
sealed class UnexplainedFailure extends AppFailure {
  const UnexplainedFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorUnknown;

  @override
  String detail(AppStrings strings) => strings.errorUnknownBody;
}

/// No usable connection, DNS failure, or the socket dropped.
class NetworkFailure extends ConnectionFailure {
  const NetworkFailure({super.cause, super.stackTrace});
}

/// The request was sent but nothing came back in time.
class TimeoutFailure extends ConnectionFailure {
  const TimeoutFailure({super.cause, super.stackTrace});
}

/// The request was never sent, because the provider could not hand over a token
/// for a reason that may pass: a rate limit, or a fault of its own.
///
/// Apart from [UnknownFailure], which a request that did reach the server can
/// end in too.
class TokenUnavailableFailure extends UnexplainedFailure {
  const TokenUnavailableFailure({super.cause, super.stackTrace});
}

/// 401 — the caller's token is missing, expired or rejected.
class UnauthorizedFailure extends UnexplainedFailure {
  const UnauthorizedFailure({super.cause, super.stackTrace});
}

/// 403 — the session is fine, but this account may not do that.
///
/// Apart from [UnauthorizedFailure], because signing in again changes nothing.
class ForbiddenFailure extends UnexplainedFailure {
  const ForbiddenFailure({super.cause, super.stackTrace});
}

/// 404.
class NotFoundFailure extends UnexplainedFailure {
  const NotFoundFailure({super.cause, super.stackTrace});
}

/// Any other non-2xx response.
class ServerFailure extends UnexplainedFailure {
  const ServerFailure({
    required this.statusCode,
    this.serverMessage,
    super.cause,
    super.stackTrace,
  });

  final int statusCode;

  /// The `error` field from Perseus' `model.ErrorResponse`, when present.
  /// Not localized — kept for logs and debug builds only.
  final String? serverMessage;

  @override
  String toString() => 'ServerFailure($statusCode, $serverMessage)';
}

/// A required placeholder (Firebase keys, API base URL) has not been filled in.
class ConfigurationFailure extends AppFailure {
  const ConfigurationFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorAuthConfigMissing;
}

/// Identity-provider errors, normalized away from provider-specific codes.
class AuthFailure extends AppFailure {
  const AuthFailure(this.reason, {super.cause, super.stackTrace});

  final AuthFailureReason reason;

  @override
  String describe(AppStrings strings) => switch (reason) {
    AuthFailureReason.invalidCredentials => strings.errorInvalidCredentials,
    AuthFailureReason.emailAlreadyInUse => strings.errorEmailInUse,
    AuthFailureReason.weakPassword => strings.errorWeakPassword,
    AuthFailureReason.userDisabled => strings.errorUserDisabled,
    AuthFailureReason.sessionExpired => strings.errorUnauthorized,
    AuthFailureReason.tooManyRequests => strings.errorTooManyRequests,
    AuthFailureReason.network => strings.errorNetwork,
    AuthFailureReason.requiresRecentLogin => strings.errorRequiresRecentLogin,
    AuthFailureReason.unknown => strings.errorUnknown,
  };

  @override
  String title(AppStrings strings) => switch (reason) {
    AuthFailureReason.network => strings.errorNetworkTitle,
    _ => strings.errorTitle,
  };

  @override
  String detail(AppStrings strings) => switch (reason) {
    AuthFailureReason.network => strings.errorNetworkBody,
    AuthFailureReason.unknown => strings.errorUnknownBody,
    _ => describe(strings),
  };

  @override
  String toString() => 'AuthFailure(${reason.name}, cause: $cause)';
}

/// Provider-neutral reasons. A new [AuthService] implementation maps its own
/// error codes onto these; nothing downstream changes.
enum AuthFailureReason {
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  userDisabled,

  /// The provider ended the session: revoked, or its account was deleted.
  sessionExpired,
  tooManyRequests,
  network,

  /// A sensitive action (deleting the account) needs a session younger than
  /// the provider will accept without a fresh sign-in. There's no
  /// reauthentication flow in the app, so the fix is: sign out, sign back
  /// in, try again.
  requiresRecentLogin,
  unknown,
}

/// The OS refused something the user has to grant — location, most of all.
///
/// Distinct from [UnauthorizedFailure], which is about a bearer token: this
/// one is fixed by the user changing their mind, not by signing in again.
class PermissionFailure extends AppFailure {
  const PermissionFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorLocationPermission;
}

/// The Bluetooth link failed, or was never allowed to start.
///
/// Separate from [PermissionFailure], which speaks about location: a driver
/// who has granted location for the timer can still have Bluetooth switched
/// off, and telling them to check location permissions would send them to the
/// wrong screen.
class BluetoothFailure extends AppFailure {
  const BluetoothFailure(this.reason, {super.cause, super.stackTrace});

  final BluetoothFailureReason reason;

  /// Whether the phone is what stopped it, rather than the device not
  /// answering.
  bool get isPhoneSide => switch (reason) {
    BluetoothFailureReason.permissionDenied ||
    BluetoothFailureReason.adapterOff ||
    BluetoothFailureReason.unsupported => true,
    BluetoothFailureReason.connectionFailed ||
    BluetoothFailureReason.deviceNotFound ||
    BluetoothFailureReason.wrongDevice ||
    BluetoothFailureReason.unknown => false,
  };

  @override
  String describe(AppStrings strings) => switch (reason) {
    BluetoothFailureReason.permissionDenied => strings.errorBluetoothPermission,
    BluetoothFailureReason.adapterOff => strings.errorBluetoothOff,
    BluetoothFailureReason.unsupported => strings.errorBluetoothUnsupported,
    BluetoothFailureReason.connectionFailed => strings.errorBluetoothConnect,
    BluetoothFailureReason.deviceNotFound => strings.errorBluetoothNotFound,
    BluetoothFailureReason.wrongDevice => strings.errorBluetoothWrongDevice,
    BluetoothFailureReason.unknown => strings.errorUnknown,
  };

  @override
  String toString() => 'BluetoothFailure(${reason.name}, cause: $cause)';
}

/// Vendor-neutral BLE failure reasons, mapped at the `ble_core` boundary the
/// same way provider error codes are mapped for auth.
enum BluetoothFailureReason {
  permissionDenied,
  adapterOff,
  unsupported,

  /// The device refused, went out of range, or dropped mid-handshake.
  connectionFailed,

  /// A scan completed and nothing matching the paired identifier answered.
  ///
  /// Distinct from [connectionFailed] because it is the one failure that can
  /// mean the pairing itself is stale rather than the device being off: iOS
  /// hands out the Core Bluetooth UUID that an ELM327 clone is recorded
  /// under, and forgetting the device in system settings can retire it. The
  /// hardware is then present, advertising, and unrecognisable. That needs
  /// "pair it again", where [connectionFailed] needs "move closer".
  deviceNotFound,

  /// The link opened but the device does not carry the profile we expected —
  /// usually the wrong device picked from a list, not a fault.
  wrongDevice,
  unknown,
}

/// The device picked as an OBD-II adapter is not one.
///
/// Its own type because the copy names the device: it was picked from a list of
/// everything nearby, and that says which entry to rule out.
class NotAnObdAdapterFailure extends AppFailure {
  const NotAnObdAdapterFailure(
    this.deviceName, {
    super.cause,
    super.stackTrace,
  });

  final String deviceName;

  @override
  String describe(AppStrings strings) =>
      strings.pairingNotAnAdapter(deviceName);

  @override
  String toString() => 'NotAnObdAdapterFailure($deviceName)';
}

/// An adapter will not talk until the phone has been paired with it.
///
/// Kept apart from [NotAnObdAdapterFailure] because the driver picked the right
/// device and can fix this with the button on it.
class AdapterPairingRequiredFailure extends AppFailure {
  const AdapterPairingRequiredFailure(
    this.deviceName, {
    super.cause,
    super.stackTrace,
  });

  final String deviceName;

  @override
  String describe(AppStrings strings) =>
      strings.pairingAdapterButton(deviceName);

  @override
  String toString() => 'AdapterPairingRequiredFailure($deviceName)';
}

/// Perseus refused a pairing because this account already has that device type.
///
/// Its own type rather than a [ServerFailure] with a 409 in it, so that no
/// widget switches on a status code to pick the copy.
class DeviceTypeConflictFailure extends AppFailure {
  const DeviceTypeConflictFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.pairingTypeAlreadyPaired;

  @override
  String toString() => 'DeviceTypeConflictFailure';
}

/// Perseus refused an edit because sessions have been timed on the track or
/// layout.
///
/// Its own type rather than a [ServerFailure] with a 409 in it, because a 409
/// here means something a driver can act on — copy the layout and edit that — and
/// the copy has to say so rather than "something went wrong".
class LayoutLockedFailure extends AppFailure {
  const LayoutLockedFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.trackLockedFailure;

  @override
  String toString() => 'LayoutLockedFailure';
}

/// Another profile already has the username.
///
/// Its own type for the same reason as [LayoutLockedFailure]: picking a
/// different name fixes it, where "something went wrong" invites a retry that
/// can only fail again.
class UsernameTakenFailure extends AppFailure {
  const UsernameTakenFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorUsernameTaken;

  @override
  String toString() => 'UsernameTakenFailure';
}

/// Two engine channels cannot share a name.
///
/// The name is the channel's identity *and* its column header in an exported
/// file, so a duplicate would collide in both places.
class DuplicateChannelNameFailure extends AppFailure {
  const DuplicateChannelNameFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.obdChannelDuplicateName;
}

/// A file could not be turned into a session, for a reason about the file.
class SessionImportFailure extends AppFailure {
  const SessionImportFailure(this.reason, {super.cause, super.stackTrace});

  final SessionImportFailureReason reason;

  @override
  String describe(AppStrings strings) => switch (reason) {
    SessionImportFailureReason.unopenable => strings.sessionsImportUnopenable,
    SessionImportFailureReason.tooLarge => strings.sessionsImportTooLarge,
    SessionImportFailureReason.unreadable => strings.sessionsImportUnreadable,
  };

  @override
  String toString() => 'SessionImportFailure(${reason.name}, cause: $cause)';
}

enum SessionImportFailureReason {
  /// The phone could not hand the file over.
  unopenable,
  tooLarge,

  /// Not a format the server reads, or nothing usable inside.
  unreadable,
}

/// An analysis endpoint declined, for a reason that is about the data rather
/// than about the network.
///
/// Its own type rather than a [ServerFailure] with a status code in it, for the
/// same reason as [LayoutLockedFailure]: these four outcomes need four
/// different sentences, and a widget must never switch on a status code to pick
/// which. The failure describes itself.
class AnalysisFailure extends AppFailure {
  const AnalysisFailure(this.reason, {super.cause, super.stackTrace});

  final AnalysisFailureReason reason;

  @override
  String describe(AppStrings strings) => switch (reason) {
    AnalysisFailureReason.noRacingLine => strings.analysisNoRacingLine,
    AnalysisFailureReason.invalidComparison =>
      strings.analysisInvalidComparison,
    AnalysisFailureReason.noCleanLaps => strings.analysisNoCleanLaps,
    AnalysisFailureReason.notAvailable => strings.analysisNotAvailableHere,
  };

  @override
  String toString() => 'AnalysisFailure(${reason.name}, cause: $cause)';
}

/// Why an analysis could not be produced. Each is a state of the recording or
/// the track, not a fault.
enum AnalysisFailureReason {
  /// The track configuration carries no racing line, so the samples have no
  /// distance and two laps cannot be aligned. **The delta trace is the only
  /// feature in this group that fails rather than degrading** — everything
  /// else returns an empty collection — because a trace built on sample index
  /// would look plausible and mean nothing.
  ///
  /// Perseus flattens every `ErrBadRequest` on these routes to one opaque
  /// `{"error":"invalid request"}`, so the transport cannot tell this apart
  /// from [invalidComparison] on its own. The caller resolves it from the
  /// configuration's geometry, which this app already holds locally — see
  /// `SessionDeltaController`.
  noRacingLine,

  /// The two laps share no common distance range, the reference wasn't
  /// recognised, or the named lap was never completed.
  invalidComparison,

  /// There is no clean lap to examine or to compare against — or no personal
  /// best at this configuration yet.
  noCleanLaps,

  /// The server has the route but not the machinery behind it (`501`). A
  /// deployment state, not a track state, and the copy says so without
  /// blaming the recording.
  notAvailable,
}

/// The local database refused a write.
///
/// Rare, and almost always a full disk. Worth its own case because the thing
/// at risk is a recording that exists nowhere else, so the message has to say
/// what is in danger rather than shrugging.
class StorageFailure extends AppFailure {
  const StorageFailure({super.cause, super.stackTrace});

  @override
  String describe(AppStrings strings) => strings.errorStorage;
}

/// Anything we failed to classify.
class UnknownFailure extends UnexplainedFailure {
  const UnknownFailure({super.cause, super.stackTrace});
}
