import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/features/auth/application/auth_form_controller.dart';
import 'package:orion/features/auth/application/resend_wait.dart';
import 'package:orion/services/auth/auth_providers.dart';

import '../support/fake_auth_service.dart';

void main() {
  late FakeAuthService auth;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthService();
    container = ProviderContainer(
      overrides: <Override>[authServiceProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
  });

  AuthFormController controller() =>
      container.read(authFormControllerProvider(AuthForm.signIn).notifier);

  AuthFormState state() =>
      container.read(authFormControllerProvider(AuthForm.signIn));

  test('starts idle', () {
    expect(state().isSubmitting, isFalse);
    expect(state().failure, isNull);
  });

  test(
    'a successful sign-in clears submitting and reports no failure',
    () async {
      await controller().signIn(
        email: 'driver@example.com',
        password: 'hunter22',
      );

      expect(auth.calls, contains('signIn:driver@example.com'));
      expect(state().isSubmitting, isFalse);
      expect(state().failure, isNull);
    },
  );

  test('a failed sign-in surfaces the failure', () async {
    auth.nextFailure = const AuthFailure(AuthFailureReason.invalidCredentials);

    await controller().signIn(
      email: 'driver@example.com',
      password: 'wrong123',
    );

    expect(state().isSubmitting, isFalse);
    expect(state().failure, isA<AuthFailure>());
    expect(
      (state().failure! as AuthFailure).reason,
      AuthFailureReason.invalidCredentials,
    );
  });

  test('clearFailure resets the error once the user edits the form', () async {
    auth.nextFailure = const AuthFailure(AuthFailureReason.unknown);
    await controller().signIn(email: 'a@b.co', password: 'password1');
    expect(state().failure, isNotNull);

    controller().clearFailure();

    expect(state().failure, isNull);
  });

  test(
    'a sent reset records the address and clears any prior failure',
    () async {
      auth.nextFailure = const NetworkFailure();
      await controller().sendPasswordReset(email: 'driver@example.com');
      expect(state().failure, isA<NetworkFailure>());

      await controller().sendPasswordReset(email: 'driver@example.com');

      expect(state().failure, isNull);
      expect(state().passwordResetSentTo, 'driver@example.com');
    },
  );

  test('asking twice for the same address sends one reset email', () async {
    final AuthFormController reset = container.read(
      authFormControllerProvider(AuthForm.passwordReset).notifier,
    );
    await reset.sendPasswordReset(email: 'driver@example.com');
    await reset.sendPasswordReset(email: ' Driver@example.com');
    await reset.resendPasswordReset();

    expect(
      auth.calls.where((String call) => call.startsWith('reset:')),
      hasLength(1),
    );
  });

  test('a failed resend stays on the sent screen and can be retried', () async {
    DateTime now = DateTime(2026);
    final ProviderContainer timed = ProviderContainer(
      overrides: <Override>[
        authServiceProvider.overrideWithValue(auth),
        resendClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(timed.dispose);
    timed.listen(authFormControllerProvider(AuthForm.passwordReset), (_, _) {});
    final AuthFormController reset = timed.read(
      authFormControllerProvider(AuthForm.passwordReset).notifier,
    );
    AuthFormState read() =>
        timed.read(authFormControllerProvider(AuthForm.passwordReset));

    await reset.sendPasswordReset(email: 'driver@example.com');
    now = now.add(const Duration(minutes: 1));
    // The wait's own ticker is real time here, so ask it to look again.
    timed.invalidate(resendWaitProvider);
    auth.nextFailure = const NetworkFailure();
    await reset.resendPasswordReset();

    expect(read().passwordResetSentTo, 'driver@example.com');
    expect(read().failure, isA<NetworkFailure>());

    await reset.resendPasswordReset();
    expect(read().failure, isNull);
    expect(auth.calls, hasLength(3));
  });

  test('sign-up starts the wait on the verification email', () async {
    Duration wait() => container.read(
      resendWaitProvider(SentEmail(EmailKind.verification, 'new@example.com')),
    );
    auth.nextFailure = const AuthFailure(AuthFailureReason.unknown);
    await controller().signUp(email: 'new@example.com', password: 'password1');
    expect(wait(), Duration.zero);

    await controller().signUp(email: 'new@example.com', password: 'password1');
    expect(wait(), ResendWaitController.wait);
  });

  test('sign-up delegates to the service and signs the user in', () async {
    await controller().signUp(email: 'new@example.com', password: 'password1');

    expect(auth.calls, contains('signUp:new@example.com'));
    expect(auth.currentUser?.email, 'new@example.com');
  });

  test('leaving a form before its answer arrives is harmless', () async {
    final ProviderSubscription<AuthFormState> screen = container.listen(
      authFormControllerProvider(AuthForm.passwordReset),
      (_, _) {},
    );
    auth.nextFailure = const NetworkFailure();
    final Completer<void> gate = Completer<void>();
    auth.resetGate = gate;
    final Future<void> sending = container
        .read(authFormControllerProvider(AuthForm.passwordReset).notifier)
        .sendPasswordReset(email: 'driver@example.com');

    screen.close();
    await container.pump();
    gate.complete();
    await sending;

    expect(
      container
          .read(authFormControllerProvider(AuthForm.passwordReset))
          .failure,
      isNull,
    );
  });
}
