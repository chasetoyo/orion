/// Supplies bearer tokens to the HTTP layer.
///
/// This one-way dependency is what keeps transport and identity independent:
/// the HTTP layer knows it needs a token and who to tell when one is rejected,
/// but nothing about how tokens are obtained. `AuthTokenProviderAdapter` in
/// `services/auth` wires an [AuthService] up to it.
abstract interface class AuthTokenProvider {
  /// The current bearer token, or null when nobody is signed in.
  ///
  /// [forceRefresh] is set when a request came back 401, to bypass any cache
  /// before the single retry.
  Future<String?> token({bool forceRefresh = false});

  /// Called when a retry with a fresh token still came back 401 — the session
  /// is genuinely dead and the app should return to the auth flow.
  Future<void> onAuthenticationLost();
}

/// Always-anonymous provider, for unauthenticated clients and tests.
class NullAuthTokenProvider implements AuthTokenProvider {
  const NullAuthTokenProvider();

  @override
  Future<String?> token({bool forceRefresh = false}) async => null;

  @override
  Future<void> onAuthenticationLost() async {}
}
