import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/auth/auth_user.dart';

/// The forms [AuthFormController] drives, each with a state of its own.
enum AuthForm { signIn, signUp, passwordReset }

/// Submission state of one auth form.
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
/// One per [AuthForm], because sign-in stays mounted under the screens it
/// opens: a shared state would show one form's error on another.
///
/// Deliberately does not navigate on success: `AuthGate` watches the auth
/// stream and swaps the tree when the user appears. One source of truth for
/// "am I signed in", and no route stack to unwind on sign-out.
class AuthFormController
    extends AutoDisposeFamilyNotifier<AuthFormState, AuthForm> {
  @override
  AuthFormState build(AuthForm arg) => const AuthFormState();

  AuthService get _auth => ref.read(authServiceProvider);

  /// Clears the error as soon as the user edits the form.
  void clearFailure() {
    if (state.failure == null) return;
    state = state.copyWith(clearFailure: true);
  }

  Future<void> signIn({required String email, required String password}) {
    return _submit(() => _auth.signIn(email: email, password: password));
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
      Err<AuthUser>(:final AppFailure failure) => AuthFormState(
        failure: failure,
      ),
    };
  }
}

final AutoDisposeNotifierProviderFamily<
  AuthFormController,
  AuthFormState,
  AuthForm
>
authFormControllerProvider =
    AutoDisposeNotifierProviderFamily<
      AuthFormController,
      AuthFormState,
      AuthForm
    >(AuthFormController.new, name: 'authForm');
