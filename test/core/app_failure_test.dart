import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/l10n/generated/app_strings_en.dart';

void main() {
  final AppStringsEn strings = AppStringsEn();

  test('no answer from the server has one message', () {
    for (final AppFailure failure in const <AppFailure>[
      NetworkFailure(),
      TimeoutFailure(),
      AuthFailure(AuthFailureReason.network),
    ]) {
      expect(
        failure.describe(strings),
        'No connection. Check your network and try again.',
      );
      expect(failure.title(strings), 'No connection');
      expect(failure.detail(strings), 'Check your network and try again.');
    }
  });

  test('every error from the server has one message', () {
    for (final AppFailure failure in <AppFailure>[
      const UnauthorizedFailure(),
      const ForbiddenFailure(),
      const NotFoundFailure(),
      const TokenUnavailableFailure(),
      for (final int status in const <int>[200, 400, 429, 500, 503])
        ServerFailure(statusCode: status),
      AppFailure.of(StateError('anything else')),
    ]) {
      expect(
        failure.describe(strings),
        'Something went wrong. Please try again.',
      );
      expect(failure.title(strings), 'Something went wrong');
      expect(failure.detail(strings), 'Please try again.');
    }
  });

  test('an error the driver can fix keeps its own message', () {
    const AppFailure failure = AuthFailure(
      AuthFailureReason.invalidCredentials,
    );
    expect(failure.describe(strings), "That email and password don't match.");
    expect(failure.detail(strings), failure.describe(strings));
  });
}
