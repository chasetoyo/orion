import 'dart:async';

import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/auth/auth_service.dart';
import 'package:orion/services/auth/auth_user.dart';

/// An in-memory [AuthService].
///
/// The whole point of the interface: tests (and any future provider swap) need
/// nothing from Firebase. Push failures with [nextFailure] to exercise error
/// paths.
class FakeAuthService implements AuthService {
  FakeAuthService({
    AuthUser? initialUser,
    this.verifiedEmails = const <String>{},
  }) : _user = initialUser {
    _controller.add(_user);
  }

  /// Emails whose accounts are already confirmed, so signing in as one lands
  /// in the app rather than on the confirmation screen. Anyone else — every
  /// sign-up included — starts unconfirmed.
  final Set<String> verifiedEmails;

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  AuthUser? _user;

  /// Returned by the next call to any failing operation, then cleared.
  AppFailure? nextFailure;

  /// Holds a password reset open until completed, when set.
  Completer<void>? resetGate;

  /// Holds sign-in and sign-up open until completed, when set.
  Completer<void>? authGate;

  /// Holds the next [refreshUser] open until completed, when set.
  Completer<void>? refreshGate;

  /// Records what was asked of the service, for assertions.
  final List<String> calls = <String>[];

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;

  @override
  Future<Result<AuthUser>> signIn({
    required String email,
    required String password,
  }) async {
    calls.add('signIn:$email');
    await authGate?.future;
    return _authenticate(email);
  }

  @override
  Future<Result<AuthUser>> signUp({
    required String email,
    required String password,
  }) async {
    calls.add('signUp:$email');
    await authGate?.future;
    return _authenticate(email);
  }

  @override
  Future<VoidResult> sendPasswordReset({required String email}) async {
    calls.add('reset:$email');
    await resetGate?.future;
    final AppFailure? failure = _takeFailure();
    return failure == null ? const Ok<void>(null) : Err<void>(failure);
  }

  @override
  Future<VoidResult> sendEmailVerification() async {
    calls.add('sendEmailVerification');
    final AppFailure? failure = _takeFailure();
    return failure == null ? const Ok<void>(null) : Err<void>(failure);
  }

  @override
  Future<Result<AuthUser?>> refreshUser() async {
    calls.add('refreshUser');
    final Completer<void>? gate = refreshGate;
    refreshGate = null;
    await gate?.future;
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<AuthUser?>(failure);
    // Mirrors the real contract: emit even when nothing changed.
    _controller.add(_user);
    return Ok<AuthUser?>(_user);
  }

  /// Simulates the user clicking the link in their inbox. The emission is what
  /// the confirmation screen and the auth gate are actually waiting on.
  void confirmEmail() => setEmailVerified();

  /// [silently] confirms the account without emitting, so a test can prove the
  /// polling loop — not the write — is what surfaces the change.
  void setEmailVerified({bool silently = false}) {
    final AuthUser? user = _user;
    if (user == null) return;
    _user = user.copyWith(isEmailVerified: true);
    if (!silently) _controller.add(_user);
  }

  @override
  Future<VoidResult> signOut() async {
    calls.add('signOut');
    // Honours [nextFailure] like every other operation: a sign-out that fails
    // has to leave the session standing, and what the app does with the
    // device's data afterwards depends on it.
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<void>(failure);
    _user = null;
    _controller.add(null);
    return const Ok<void>(null);
  }

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) async {
    calls.add('idToken:$forceRefresh');
    return Ok<String?>(_user == null ? null : 'token-${_user!.id}');
  }

  @override
  Future<VoidResult> deleteAccount() async {
    calls.add('deleteAccount');
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<void>(failure);
    // Mirrors Firebase: deleting the account signs it out too.
    _user = null;
    _controller.add(null);
    return const Ok<void>(null);
  }

  @override
  Future<void> dispose() => _controller.close();

  Result<AuthUser> _authenticate(String email) {
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<AuthUser>(failure);
    final AuthUser user = AuthUser(
      id: 'uid-1',
      email: email.trim(),
      isEmailVerified: verifiedEmails.contains(email.trim()),
    );
    _user = user;
    _controller.add(user);
    return Ok<AuthUser>(user);
  }

  AppFailure? _takeFailure() {
    final AppFailure? failure = nextFailure;
    nextFailure = null;
    return failure;
  }
}
