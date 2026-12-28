import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/biometrics/biometric_credential_store.dart';
import '../../../services/biometrics/biometric_providers.dart';
import 'biometric_sign_in_controller.dart';

/// Submission state shared by the sign-in, sign-up and reset forms.
@immutable
class AuthFormState {
  const AuthFormState({
    this.isSubmitting = false,
    this.failure,
    this.passwordResetSentTo,
  });

  final bool isSubmitting;

  /// Set when the last submission failed. Widgets render it with
  /// `failure.describe(context.strings)` — never by inspecting the type.
  final AppFailure? failure;

  /// Set after a reset email is dispatched, so the screen can confirm inline
  /// rather than navigating away.
  final String? passwordResetSentTo;

  AuthFormState copyWith({
    bool? isSubmitting,
    AppFailure? failure,
    String? passwordResetSentTo,
    bool clearFailure = false,
    bool clearReset = false,
  }) {
    return AuthFormState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failure: clearFailure ? null : failure ?? this.failure,
      passwordResetSentTo: clearReset
          ? null
          : passwordResetSentTo ?? this.passwordResetSentTo,
    );
  }
}

/// Drives the auth forms.
///
/// Deliberately does not navigate on success: `AuthGate` watches the auth
/// stream and swaps the tree when the user appears. One source of truth for
/// "am I signed in", and no route stack to unwind on sign-out.
class AuthFormController extends AutoDisposeNotifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  AuthService get _auth => ref.read(authServiceProvider);

  /// Clears the error as soon as the user edits the form.
  void clearFailure() {
    if (state.failure == null) return;
    state = state.copyWith(clearFailure: true);
  }

  Future<void> signIn({required String email, required String password}) {
    return _submit(() => _auth.signIn(email: email, password: password));
  }

  /// Signs in with the password saved behind the phone's biometrics.
  Future<void> signInWithBiometrics({required String prompt}) async {
    if (state.isSubmitting) return;
    final BiometricSignInController saved = ref.read(
      biometricSignInControllerProvider.notifier,
    );
    await _submit(() async {
      final Result<SavedCredentials?> read = await ref
          .read(biometricCredentialStoreProvider)
          .read(prompt: prompt);
      if (read case Err<SavedCredentials?>(:final AppFailure failure)) {
        return Err<AuthUser>(failure);
      }

      final SavedCredentials? credentials = read.valueOrNull;
      if (credentials != null) {
        final Result<AuthUser> result = await _auth.signIn(
          email: credentials.email,
          password: credentials.password,
        );
        final AppFailure? failure = result.failureOrNull;
        final bool rejected =
            failure is AuthFailure &&
            failure.reason == AuthFailureReason.invalidCredentials;
        if (!rejected) return result;
      }

      // Kept, a password that no longer works would fail on every press and
      // run the account into the provider's rate limit.
      await saved.disable();
      return const Err<AuthUser>(
        BiometricFailure(BiometricFailureReason.credentialsStale),
      );
    });
  }

  Future<void> signUp({required String email, required String password}) {
    return _submit(() async {
      final Result<AuthUser> result = await _auth.signUp(
        email: email,
        password: password,
      );
      if (result.isOk) {
        // Send the confirmation immediately, so the screen the user lands on is
        // already waiting on an email rather than asking them to request one.
        // A failure here is not worth blocking sign-up over — the verification
        // screen owns the retry, with a visible resend button.
        await _auth.sendEmailVerification();
      }
      return result;
    });
  }

  Future<void> sendPasswordReset({required String email}) async {
    state = state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      clearReset: true,
    );
    final VoidResult result = await _auth.sendPasswordReset(email: email);
    state = switch (result) {
      Ok<void>() => AuthFormState(passwordResetSentTo: email.trim()),
      Err<void>(:final AppFailure failure) => AuthFormState(failure: failure),
    };
  }

  Future<void> _submit(Future<Result<AuthUser>> Function() action) async {
    if (state.isSubmitting) return;
    state = state.copyWith(isSubmitting: true, clearFailure: true);
    final Result<AuthUser> result = await action();
    state = switch (result) {
      Ok<AuthUser>() => const AuthFormState(),
      // Dismissing the prompt is an answer, not an error to show.
      Err<AuthUser>(
        failure: BiometricFailure(reason: BiometricFailureReason.canceled),
      ) =>
        const AuthFormState(),
      Err<AuthUser>(:final AppFailure failure) => AuthFormState(
        failure: failure,
      ),
    };
  }
}

final AutoDisposeNotifierProvider<AuthFormController, AuthFormState>
authFormControllerProvider =
    AutoDisposeNotifierProvider<AuthFormController, AuthFormState>(
      AuthFormController.new,
      name: 'authForm',
    );
