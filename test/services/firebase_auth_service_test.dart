import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/auth/firebase/firebase_auth_service.dart';

/// An SDK whose server never answers.
class _SilentFirebaseAuth implements fb.FirebaseAuth {
  @override
  fb.User? get currentUser => _SilentUser();

  @override
  Stream<fb.User?> userChanges() => const Stream<fb.User?>.empty();

  @override
  Future<fb.UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => Completer<fb.UserCredential>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SilentUser implements fb.User {
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) =>
      Completer<String?>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FirebaseAuthService service;

  setUp(() {
    // The Firebase options exist for the phone platforms only.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    service = FirebaseAuthService(
      _SilentFirebaseAuth(),
      longestWait: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);
  });

  test('sign-in gives up on a server that never answers', () async {
    final Result<AuthUser> result = await service.signIn(
      email: 'driver@example.com',
      password: 'password1',
    );
    expect(result.failureOrNull, isA<TimeoutFailure>());
  });

  test('so does fetching a token', () async {
    expect((await service.idToken()).failureOrNull, isA<TimeoutFailure>());
  });
}
