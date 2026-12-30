import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/auth_token_provider.dart';
import 'auth_service.dart';

/// Bridges [AuthService] to the HTTP layer's [AuthTokenProvider].
///
/// The dependency runs one way only — auth knows about the transport's token
/// interface, transport knows nothing about auth. Replacing the identity
/// provider leaves the HTTP layer untouched.
///
/// This is also where "we cannot authenticate" becomes "you are signed out".
/// A session the provider says is over is not a session, so rather than letting
/// the app sit in a signed-in state that fails every request, it signs out and
/// the gate returns to the auth flow.
class AuthTokenProviderAdapter implements AuthTokenProvider {
  AuthTokenProviderAdapter(this._authService, {Future<void> Function()? onLost})
    : _onLost = onLost;

  final AuthService _authService;
  final Future<void> Function()? _onLost;

  @override
  Future<Result<String?>> token({bool forceRefresh = false}) async {
    final Result<String?> result = await _authService.idToken(
      forceRefresh: forceRefresh,
    );

    switch (result) {
      case Err<String?>(:final AppFailure failure):
        if (!_isUnrecoverable(failure)) {
          return Err<String?>(_neutral(failure));
        }
        // Someone who signed out while the token was being fetched has nothing
        // left to sign out of.
        if (_authService.currentUser != null) await onAuthenticationLost();
        return const Ok<String?>(null);

      case Ok<String?>(:final String? value):
        // Null with nobody signed in is normal — an anonymous request. Null
        // while a user is present means the provider disowned the session.
        if (value == null && _authService.currentUser != null) {
          await onAuthenticationLost();
        }
        return result;
    }
  }

  @override
  Future<void> onAuthenticationLost() async {
    await _onLost?.call();
    // Signing out flips the auth stream, which drops the UI back to the auth
    // flow through the normal gate rather than by imperative navigation.
    await _authService.signOut();
  }

  /// [failure] without the provider's own reasons, whose messages are written
  /// for the sign-in form.
  ///
  /// Only a lost connection reads as one. A rate limit or a fault at the
  /// provider is unexplained to whoever wanted the token.
  AppFailure _neutral(AppFailure failure) => switch (failure) {
    AuthFailure(reason: AuthFailureReason.network) => NetworkFailure(
      cause: failure,
    ),
    NetworkFailure() || TimeoutFailure() => failure,
    _ => TokenUnavailableFailure(cause: failure),
  };

  /// Only an answer that the account or session is no longer valid ends it.
  ///
  /// Anything else may pass: no connection, a rate limit, a fault at the
  /// provider. The request that wanted the token fails and nothing is retried
  /// here, so staying signed in cannot loop.
  bool _isUnrecoverable(AppFailure failure) => switch (failure) {
    AuthFailure(:final AuthFailureReason reason) => switch (reason) {
      AuthFailureReason.invalidCredentials ||
      AuthFailureReason.userDisabled ||
      AuthFailureReason.sessionExpired ||
      AuthFailureReason.requiresRecentLogin => true,
      _ => false,
    },
    ConfigurationFailure() => true,
    _ => false,
  };
}
