import 'dart:async';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'auth_service.dart';
import 'auth_user.dart';

/// Stands in for a real [AuthService] when the Firebase placeholders in
/// `core/config/firebase_options.dart` have not been filled in.
///
/// Without it, a fresh checkout crashes at startup. With it, the app boots into
/// the sign-in screen and every action returns a [ConfigurationFailure] whose
/// message tells you exactly what is missing. It doubles as the reference for
/// how small an [AuthService] implementation is.
class UnconfiguredAuthService implements AuthService {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield null;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => null;

  @override
  Future<Result<AuthUser>> signIn({
    required String email,
    required String password,
  }) async => const Err<AuthUser>(ConfigurationFailure());

  @override
  Future<Result<AuthUser>> signUp({
    required String email,
    required String password,
  }) async => const Err<AuthUser>(ConfigurationFailure());

  @override
  Future<VoidResult> sendPasswordReset({required String email}) async =>
      const Err<void>(ConfigurationFailure());

  @override
  Future<VoidResult> sendEmailVerification() async =>
      const Err<void>(ConfigurationFailure());

  @override
  Future<Result<AuthUser?>> refreshUser() async => const Ok<AuthUser?>(null);

  @override
  Future<VoidResult> signOut() async => const Ok<void>(null);

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) async =>
      const Ok<String?>(null);

  @override
  Future<VoidResult> deleteAccount() async =>
      const Err<void>(ConfigurationFailure());

  @override
  Future<void> dispose() => _controller.close();
}
