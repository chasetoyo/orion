import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/features/auth/application/account_check.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_auth_service.dart';
import '../support/scripted_http_service.dart';

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

class _SilentTokenAuthService extends FakeAuthService {
  _SilentTokenAuthService() : super(initialUser: _user);

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) =>
      Completer<Result<String?>>().future;
}

/// Runs the check against [answer] and reports whether the account was let in
/// and whether it is still signed in.
Future<(bool, bool)> _check(Object answer) async {
  final FakeAuthService auth = FakeAuthService(initialUser: _user);
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      authServiceProvider.overrideWithValue(auth),
      httpServiceProvider.overrideWithValue(
        ScriptedHttpService(<Object?>[answer]),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen<AsyncValue<bool>>(accountCheckProvider, (_, _) {});
  final bool allowed = await container.read(accountCheckProvider.future);
  return (allowed, auth.currentUser != null);
}

void main() {
  test('an answer lets the account in', () async {
    final Map<String, Object?> user = <String, Object?>{'id': 'user-uuid'};
    expect(await _check(user), (true, true));
  });

  test('a failing server keeps the account signed in', () async {
    for (final int status in const <int>[500, 502, 503]) {
      expect(await _check(ServerFailure(statusCode: status)), (
        true,
        true,
      ), reason: '$status');
    }
  });

  test('no answer keeps the account signed in', () async {
    expect(await _check(const NetworkFailure()), (true, true));
    expect(await _check(const TimeoutFailure()), (true, true));
  });

  testWidgets('a server that never answers holds the app up for 10 seconds', (
    WidgetTester tester,
  ) async {
    final FakeAuthService auth = _SilentTokenAuthService();
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[authServiceProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    container.listen<AsyncValue<bool>>(accountCheckProvider, (_, _) {});

    await tester.pump(const Duration(seconds: 9));
    expect(container.read(accountCheckProvider).isLoading, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(container.read(accountCheckProvider).valueOrNull, isTrue);
    expect(auth.currentUser, isNotNull);
  });

  test('a rejection signs out', () async {
    for (final AppFailure failure in const <AppFailure>[
      UnauthorizedFailure(),
      NotFoundFailure(),
      // A 200 whose body could not be read.
      ServerFailure(statusCode: 200),
    ]) {
      expect((await _check(failure)).$2, isFalse, reason: '$failure');
    }
  });

  test('a refusal that is not about the account keeps it signed in', () async {
    for (final AppFailure failure in const <AppFailure>[
      ForbiddenFailure(),
      ServerFailure(statusCode: 429),
      ServerFailure(statusCode: 400),
      // A reply that could not be read and carried no status.
      ServerFailure(statusCode: 0),
    ]) {
      expect(await _check(failure), (true, true), reason: '$failure');
    }
  });
}
