import 'dart:async';

import 'package:raceline/core/result/app_failure.dart';
import 'package:raceline/core/result/result.dart';
import 'package:raceline/services/auth/auth_service.dart';
import 'package:raceline/services/auth/auth_user.dart';

/// An in-memory [AuthService].
///
/// The whole point of the interface: tests (and any future provider swap) need
/// nothing from Firebase. Push failures with [nextFailure] to exercise error
/// paths.
class FakeAuthService implements AuthService {
  FakeAuthService({AuthUser? initialUser}) : _user = initialUser {
    _controller.add(_user);
  }

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  AuthUser? _user;

  /// Returned by the next call to any failing operation, then cleared.
  AppFailure? nextFailure;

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
    return _authenticate(email);
  }

  @override
  Future<Result<AuthUser>> signUp({
    required String email,
    required String password,
  }) async {
    calls.add('signUp:$email');
    return _authenticate(email);
  }

  @override
  Future<VoidResult> sendPasswordReset({required String email}) async {
    calls.add('reset:$email');
    final AppFailure? failure = _takeFailure();
    return failure == null ? const Ok<void>(null) : Err<void>(failure);
  }

  @override
  Future<VoidResult> signOut() async {
    calls.add('signOut');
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
    return const Ok<void>(null);
  }

  @override
  Future<void> dispose() => _controller.close();

  Result<AuthUser> _authenticate(String email) {
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<AuthUser>(failure);
    final AuthUser user = AuthUser(id: 'uid-1', email: email.trim());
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
