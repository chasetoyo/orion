import '../../core/result/result.dart';
import 'auth_user.dart';

/// The app's entire dependency on an identity provider.
///
/// Swapping Firebase for anything else (Supabase, Auth0, a Perseus-issued JWT)
/// means writing one class that implements this interface and changing the
/// single line in `auth_providers.dart` that constructs it. No feature code,
/// widget or route refers to a provider type.
///
/// Implementations must:
/// * never throw across this boundary — map provider errors to [AppFailure]
///   and return an [Err];
/// * emit the current user immediately on subscription to [authStateChanges],
///   so the auth gate can resolve without an extra round trip;
/// * refresh tokens transparently in [idToken].
abstract interface class AuthService {
  /// Emits on sign-in, sign-out and token-identity changes. Emits `null` when
  /// no user is signed in. Must replay the current value to new subscribers.
  Stream<AuthUser?> authStateChanges();

  /// The signed-in user as of the last emission, or null. Synchronous so the
  /// UI can build its first frame without waiting.
  AuthUser? get currentUser;

  Future<Result<AuthUser>> signIn({
    required String email,
    required String password,
  });

  Future<Result<AuthUser>> signUp({
    required String email,
    required String password,
  });

  Future<VoidResult> sendPasswordReset({required String email});

  /// Dispatches (or re-dispatches) the confirmation email to the signed-in
  /// user's address. Errors if nobody is signed in.
  Future<VoidResult> sendEmailVerification();

  /// Re-reads the user from the provider and emits the result on
  /// [authStateChanges].
  ///
  /// This is how the app learns that an email was confirmed: no identity
  /// provider pushes that event to the device, so the confirmation screen polls
  /// this and the emission drives the gate forward. Implementations **must**
  /// emit even when nothing changed, so callers can rely on the stream rather
  /// than on the return value.
  Future<Result<AuthUser?>> refreshUser();

  Future<VoidResult> signOut();

  /// A bearer token for the Perseus API.
  ///
  /// Returns null when nobody is signed in. Pass [forceRefresh] after a 401 to
  /// bypass any cached token.
  Future<Result<String?>> idToken({bool forceRefresh = false});

  /// Permanently removes the account at the identity provider. The backend's
  /// `DELETE /api/v1/users/{id}` handles its own cascade separately.
  Future<VoidResult> deleteAccount();

  /// Releases stream controllers and provider subscriptions.
  Future<void> dispose();
}
