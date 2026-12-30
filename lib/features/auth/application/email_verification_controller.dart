import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/auth/auth_user.dart';
import 'resend_wait.dart';

@immutable
class EmailVerificationState {
  const EmailVerificationState({
    this.isChecking = false,
    this.failure,
    this.checkedAndStillUnconfirmed = false,
  });

  /// True only for a check the user asked for. Background polls stay silent —
  /// a spinner that blinks every few seconds is worse than no spinner.
  final bool isChecking;

  final AppFailure? failure;

  /// Set when a *manual* check came back still unconfirmed, so the screen can
  /// say so rather than appearing to do nothing.
  final bool checkedAndStillUnconfirmed;

  EmailVerificationState copyWith({
    bool? isChecking,
    AppFailure? failure,
    bool? checkedAndStillUnconfirmed,
    bool clearFailure = false,
  }) {
    return EmailVerificationState(
      isChecking: isChecking ?? this.isChecking,
      failure: clearFailure ? null : failure ?? this.failure,
      checkedAndStillUnconfirmed:
          checkedAndStillUnconfirmed ?? this.checkedAndStillUnconfirmed,
    );
  }

  // Value equality matters here: the controller writes state on every poll, and
  // without it every idle one would rebuild the screen and schedule a frame.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmailVerificationState &&
          other.isChecking == isChecking &&
          other.failure == failure &&
          other.checkedAndStillUnconfirmed == checkedAndStillUnconfirmed;

  @override
  int get hashCode =>
      Object.hash(isChecking, failure, checkedAndStillUnconfirmed);
}

/// Watches for the signed-in user's email to be confirmed.
///
/// There is no push notification for this: identity providers do not tell a
/// device that a link in an email was clicked. So the app asks — on a timer
/// while the screen is open, and immediately when the app comes back to the
/// foreground, which is the moment that actually matters because the user has
/// just left for their mail app and returned.
///
/// The controller never navigates. [AuthService.refreshUser] emits on the auth
/// stream, `AuthGate` sees a confirmed [AuthUser], and the tree swaps — the
/// same single source of truth that governs sign-in and sign-out.
class EmailVerificationController
    extends AutoDisposeNotifier<EmailVerificationState>
    with WidgetsBindingObserver {
  /// How often to ask the provider while the screen is open. Firebase throttles
  /// aggressive polling, and the lifecycle hook covers the common case, so this
  /// is a backstop rather than the primary mechanism.
  static const Duration pollInterval = Duration(seconds: 5);

  Timer? _timer;
  bool _disposed = false;

  AuthService get _auth => ref.read(authServiceProvider);

  @override
  EmailVerificationState build() {
    final WidgetsBinding binding = WidgetsBinding.instance..addObserver(this);
    _timer = Timer.periodic(
      pollInterval,
      (_) => unawaited(_check(userInitiated: false)),
    );

    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      binding.removeObserver(this);
    });

    return const EmailVerificationState();
  }

  @override
  // Renamed from the base class's `state`, which would shadow the notifier's
  // own `state` field inside this method.
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    // The user tapped the link in another app and came back. Check now rather
    // than waiting out the poll interval.
    if (lifecycleState == AppLifecycleState.resumed) {
      unawaited(_check(userInitiated: false));
    }
  }

  /// Sends the email again, unless the last one went out under a minute ago.
  Future<void> resend() async {
    final SentEmail email = SentEmail(
      EmailKind.verification,
      _auth.currentUser?.email ?? '',
    );
    if (ref.read(resendWaitProvider(email)) > Duration.zero) return;
    final VoidCallback sendFailed = ref
        .read(resendWaitProvider(email).notifier)
        .start();
    _set(state.copyWith(checkedAndStillUnconfirmed: false, clearFailure: true));

    final VoidResult result = await _auth.sendEmailVerification();
    if (result case Err<void>(:final AppFailure failure)) {
      sendFailed();
      _set(state.copyWith(failure: failure));
    }
  }

  /// The "Verify email" button.
  Future<void> checkNow() => _check(userInitiated: true);

  Future<void> _check({required bool userInitiated}) async {
    if (_disposed || state.isChecking) return;
    if (userInitiated) {
      _set(
        state.copyWith(
          isChecking: true,
          clearFailure: true,
          checkedAndStillUnconfirmed: false,
        ),
      );
    }

    final Result<AuthUser?> result = await _auth.refreshUser();
    // A poll that was already waiting when the button was pressed has no say in
    // that press: its answer would stop the spinner early.
    if (_disposed || (!userInitiated && state.isChecking)) return;

    // On success there is nothing to do with the value: refreshUser emitted on
    // the auth stream, and the gate is watching it. Only the "still not
    // confirmed" case needs saying, and only when the user asked.
    _set(switch (result) {
      Ok<AuthUser?>(:final AuthUser? value) => state.copyWith(
        isChecking: false,
        checkedAndStillUnconfirmed:
            userInitiated && !(value?.isEmailVerified ?? false),
      ),
      Err<AuthUser?>(:final AppFailure failure) => state.copyWith(
        isChecking: false,
        failure: userInitiated ? failure : null,
      ),
    });
  }

  /// Riverpod throws if state is written after disposal, and the timer and
  /// lifecycle callbacks can both land in that window.
  ///
  /// The equality check keeps an unchanged tick from waking the screen.
  void _set(EmailVerificationState next) {
    if (_disposed || next == state) return;
    state = next;
  }
}

final AutoDisposeNotifierProvider<
  EmailVerificationController,
  EmailVerificationState
>
emailVerificationControllerProvider =
    AutoDisposeNotifierProvider<
      EmailVerificationController,
      EmailVerificationState
    >(EmailVerificationController.new, name: 'emailVerification');
