import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../../core/config/app_config.dart';
import '../../../core/config/firebase_options.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../auth_service.dart';
import '../auth_user.dart';

/// Firebase implementation of [AuthService].
///
/// This is the only file in the app allowed to import `firebase_auth`. Every
/// Firebase type is translated at this boundary: `User` becomes [AuthUser],
/// `FirebaseAuthException` becomes an [AuthFailure].
class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth, {this.longestWait = AppConfig.longestWait}) {
    // `userChanges` rather than `authStateChanges`: the latter fires only on
    // sign-in and sign-out, and would not report a newly confirmed email.
    _subscription = _auth.userChanges().listen(
      (fb.User? user) => _emit(_toAuthUser(user)),
      onError: _users.addError,
    );
  }

  /// Uses the default [fb.FirebaseApp], which must already be initialized.
  factory FirebaseAuthService.instance() =>
      FirebaseAuthService(fb.FirebaseAuth.instance);

  /// Points the Auth SDK at the emulator named by [emulatorHost]. Call this
  /// once, immediately after [Firebase.initializeApp], before any auth
  /// operations. No-ops when [emulatorHost] is empty — including release
  /// builds, unless `FIREBASE_AUTH_EMULATOR_HOST` was set at build time via
  /// `--dart-define-from-file`.
  static Future<void> useAuthEmulatorIfConfigured(String emulatorHost) async {
    if (emulatorHost.isEmpty) return;
    final int colon = emulatorHost.lastIndexOf(':');
    if (colon < 0) return;
    final String host = emulatorHost.substring(0, colon);
    final int? port = int.tryParse(emulatorHost.substring(colon + 1));
    if (port == null) return;
    await fb.FirebaseAuth.instance.useAuthEmulator(host, port);
  }

  final fb.FirebaseAuth _auth;

  /// How long one call may take. The SDK has no setting for this.
  final Duration longestWait;

  /// Merges Firebase's own emissions with the ones [refreshUser] forces, so a
  /// confirmation picked up by polling reaches the gate either way.
  final StreamController<AuthUser?> _users =
      StreamController<AuthUser?>.broadcast();

  late final StreamSubscription<fb.User?> _subscription;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    // Replay the current value so a new subscriber resolves without waiting for
    // Firebase's first emission.
    yield currentUser;
    yield* _users.stream.distinct();
  }

  void _emit(AuthUser? user) {
    if (!_users.isClosed) _users.add(user);
  }

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Future<Result<AuthUser>> signIn({
    required String email,
    required String password,
  }) {
    return _run(() async {
      final fb.UserCredential credential = await _auth
          .signInWithEmailAndPassword(email: email.trim(), password: password);
      return _requireUser(credential.user);
    });
  }

  @override
  Future<Result<AuthUser>> signUp({
    required String email,
    required String password,
  }) {
    return _run(() async {
      final fb.UserCredential credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );
      return _requireUser(credential.user);
    });
  }

  @override
  Future<VoidResult> sendPasswordReset({required String email}) {
    return _run(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  @override
  Future<VoidResult> sendEmailVerification() {
    return _run(() async {
      final fb.User? user = _auth.currentUser;
      if (user == null) {
        throw const AuthFailure(AuthFailureReason.invalidCredentials);
      }
      await user.sendEmailVerification();
    });
  }

  @override
  Future<Result<AuthUser?>> refreshUser() {
    return _run(() async {
      final fb.User? user = _auth.currentUser;
      if (user == null) return null;
      // `reload` mutates the cached User in place; re-read it afterwards.
      await user.reload();
      final AuthUser? refreshed = _toAuthUser(_auth.currentUser);
      _emit(refreshed);
      return refreshed;
    });
  }

  @override
  Future<VoidResult> signOut() => _run(_auth.signOut);

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) {
    return _run(() async {
      final fb.User? user = _auth.currentUser;
      if (user == null) return null;
      return user.getIdToken(forceRefresh);
    });
  }

  @override
  Future<VoidResult> deleteAccount() {
    return _run(() async {
      final fb.User? user = _auth.currentUser;
      if (user == null) {
        throw const AuthFailure(AuthFailureReason.invalidCredentials);
      }
      await user.delete();
    });
  }

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _users.close();
  }

  /// Runs [action], converting Firebase errors into [AppFailure]s.
  Future<Result<T>> _run<T>(Future<T> Function() action) async {
    if (!DefaultFirebaseOptions.isConfigured) {
      return const Err<Never>(ConfigurationFailure());
    }
    try {
      // Gives up the wait, not the work: a call that lands late still reaches
      // the auth stream.
      return Ok<T>(await action().timeout(longestWait));
    } on TimeoutException catch (error, stackTrace) {
      return Err<T>(TimeoutFailure(cause: error, stackTrace: stackTrace));
    } on fb.FirebaseAuthException catch (error, stackTrace) {
      return Err<T>(
        AuthFailure(
          _reasonFor(error.code),
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on AppFailure catch (failure) {
      return Err<T>(failure);
    } catch (error, stackTrace) {
      return Err<T>(UnknownFailure(cause: error, stackTrace: stackTrace));
    }
  }

  AuthUser _requireUser(fb.User? user) {
    final AuthUser? mapped = _toAuthUser(user);
    if (mapped == null) {
      throw const AuthFailure(AuthFailureReason.unknown);
    }
    return mapped;
  }

  AuthUser? _toAuthUser(fb.User? user) {
    if (user == null) return null;
    return AuthUser(
      id: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      isEmailVerified: user.emailVerified,
    );
  }

  /// Maps Firebase error codes onto the app's provider-neutral reasons.
  /// Anything unrecognised falls through to [AuthFailureReason.unknown] rather
  /// than leaking a raw code to the user.
  static AuthFailureReason _reasonFor(String code) => switch (code) {
    'invalid-email' ||
    'wrong-password' ||
    'user-not-found' ||
    'invalid-credential' => AuthFailureReason.invalidCredentials,
    'email-already-in-use' => AuthFailureReason.emailAlreadyInUse,
    'weak-password' => AuthFailureReason.weakPassword,
    'user-disabled' => AuthFailureReason.userDisabled,
    // `no-current-user` is the SDK's native side having lost a user its Dart
    // side still holds. With nobody signed in, no call here gets that far.
    'user-token-expired' ||
    'invalid-user-token' ||
    'no-current-user' => AuthFailureReason.sessionExpired,
    'too-many-requests' => AuthFailureReason.tooManyRequests,
    'network-request-failed' => AuthFailureReason.network,
    'requires-recent-login' => AuthFailureReason.requiresRecentLogin,
    _ => AuthFailureReason.unknown,
  };
}
