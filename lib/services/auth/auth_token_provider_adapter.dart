import '../../core/result/result.dart';
import '../http/auth_token_provider.dart';
import 'auth_service.dart';

/// Bridges [AuthService] to the HTTP layer's [AuthTokenProvider].
///
/// The dependency runs one way only — auth knows about the transport's token
/// interface, transport knows nothing about auth. Replacing the identity
/// provider leaves the HTTP layer untouched.
class AuthTokenProviderAdapter implements AuthTokenProvider {
  AuthTokenProviderAdapter(this._authService, {Future<void> Function()? onLost})
    : _onLost = onLost;

  final AuthService _authService;
  final Future<void> Function()? _onLost;

  @override
  Future<String?> token({bool forceRefresh = false}) async {
    final Result<String?> result = await _authService.idToken(
      forceRefresh: forceRefresh,
    );
    // A token we cannot fetch is indistinguishable, from the transport's point
    // of view, from not being signed in.
    return result.valueOrNull;
  }

  @override
  Future<void> onAuthenticationLost() async {
    await _onLost?.call();
    // Signing out flips the auth stream, which drops the UI back to the auth
    // flow through the normal gate rather than by imperative navigation.
    await _authService.signOut();
  }
}
