import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/auth/auth_service.dart';
import 'package:orion/services/auth/auth_token_provider_adapter.dart';
import 'package:orion/services/auth/auth_user.dart';

import '../support/fake_auth_service.dart';

/// Wraps [FakeAuthService] so a token lookup fails, or comes back empty while a
/// user is still nominally signed in.
class _TokenFailingAuthService extends FakeAuthService {
  _TokenFailingAuthService({super.initialUser, this.failure});

  final AppFailure? failure;

  @override
  Future<Result<String?>> idToken({bool forceRefresh = false}) async {
    calls.add('idToken:$forceRefresh');
    if (failure != null) return Err<String?>(failure!);
    return const Ok<String?>(null);
  }
}

const AuthUser _user = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

void main() {
  group('AuthTokenProviderAdapter', () {
    test('returns the token when one is available', () async {
      final AuthService auth = FakeAuthService(initialUser: _user);
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect((await adapter.token()).valueOrNull, 'token-uid-1');
      expect(auth.currentUser, isNotNull);
    });

    test('signs out when the token cannot be produced at all', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService(
        initialUser: _user,
        failure: const AuthFailure(AuthFailureReason.userDisabled),
      );
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect(await adapter.token(), isA<Ok<String?>>());
      expect(auth.calls, contains('signOut'));
      expect(auth.currentUser, isNull);
    });

    test('signs out only when the session is over', () async {
      const Map<AppFailure, bool> endsSession = <AppFailure, bool>{
        AuthFailure(AuthFailureReason.sessionExpired): true,
        AuthFailure(AuthFailureReason.invalidCredentials): true,
        AuthFailure(AuthFailureReason.tooManyRequests): false,
        AuthFailure(AuthFailureReason.unknown): false,
        UnknownFailure(): false,
      };
      for (final MapEntry<AppFailure, bool> entry in endsSession.entries) {
        final _TokenFailingAuthService auth = _TokenFailingAuthService(
          initialUser: _user,
          failure: entry.key,
        );

        final Result<String?> token = await AuthTokenProviderAdapter(
          auth,
        ).token();

        expect(auth.currentUser == null, entry.value, reason: '${entry.key}');
        expect(token.isOk, entry.value, reason: '${entry.key}');
      }
    });

    test('only a lost connection reads as one', () async {
      Future<AppFailure?> tokenFailure(AppFailure failure) async =>
          (await AuthTokenProviderAdapter(
            _TokenFailingAuthService(initialUser: _user, failure: failure),
          ).token()).failureOrNull;

      for (final AppFailure failure in const <AppFailure>[
        AuthFailure(AuthFailureReason.tooManyRequests),
        AuthFailure(AuthFailureReason.unknown),
        UnknownFailure(),
      ]) {
        expect(await tokenFailure(failure), isA<TokenUnavailableFailure>());
      }
    });

    test('a session that ends with nobody signed in changes nothing', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService(
        failure: const AuthFailure(AuthFailureReason.sessionExpired),
      );

      expect(await AuthTokenProviderAdapter(auth).token(), isA<Ok<String?>>());
      expect(auth.calls, isNot(contains('signOut')));
    });

    test('signs out when a signed-in user yields no token', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService(
        initialUser: _user,
      );
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect(await adapter.token(), isA<Ok<String?>>());
      expect(auth.calls, contains('signOut'));
    });

    test(
      'stays signed in when the failure is only a lost connection',
      () async {
        final _TokenFailingAuthService auth = _TokenFailingAuthService(
          initialUser: _user,
          failure: const NetworkFailure(),
        );
        final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

        expect((await adapter.token()).failureOrNull, isA<NetworkFailure>());
        expect(auth.calls, isNot(contains('signOut')));
        expect(auth.currentUser, isNotNull);
      },
    );

    test('stays signed in when the provider could not be reached', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService(
        initialUser: _user,
        failure: const AuthFailure(AuthFailureReason.network),
      );
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect(
        (await adapter.token(forceRefresh: true)).failureOrNull,
        isA<NetworkFailure>(),
      );
      expect(auth.calls, isNot(contains('signOut')));
      expect(auth.currentUser, isNotNull);
    });

    test('stays signed in when a timeout is what failed', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService(
        initialUser: _user,
        failure: const TimeoutFailure(),
      );
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect((await adapter.token()).failureOrNull, isA<TimeoutFailure>());

      expect(auth.calls, isNot(contains('signOut')));
    });

    test('a null token with nobody signed in is not a sign-out', () async {
      final _TokenFailingAuthService auth = _TokenFailingAuthService();
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(auth);

      expect(await adapter.token(), isA<Ok<String?>>());
      expect(auth.calls, isNot(contains('signOut')));
    });

    test('onAuthenticationLost runs the hook before signing out', () async {
      final FakeAuthService auth = FakeAuthService(initialUser: _user);
      final List<String> order = <String>[];
      final AuthTokenProviderAdapter adapter = AuthTokenProviderAdapter(
        auth,
        onLost: () async => order.add('hook'),
      );

      await adapter.onAuthenticationLost();

      expect(order, <String>['hook']);
      expect(auth.currentUser, isNull);
    });
  });
}
