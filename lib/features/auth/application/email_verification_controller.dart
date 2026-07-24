import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/auth/auth_user.dart';

@immutable
class EmailVerificationState {
  const EmailVerificationState({
    this.isSending = false,
    this.isChecking = false,
    this.failure,
    this.resendCooldown = Duration.zero,
    this.justResent = false,
    this.checkedAndStillUnconfirmed = false,
  });

  final bool isSending;

  /// True only for a check the user asked for. Background polls stay silent —
  /// a spinner that blinks every few seconds is worse than no spinner.
  final bool isChecking;

  final AppFailure? failure;

  /// Time left before the resend button re-enables.
  final Duration resendCooldown;

  /// Set after a successful resend, to confirm the action happened.
  final bool justResent;

  /// Set when a *manual* check came back still unconfirmed, so the screen can
  /// say so rather than appearing to do nothing.
  final bool checkedAndStillUnconfirmed;

  bool get canResend => !isSending && resendCooldown == Duration.zero;

  EmailVerificationState copyWith({
    bool? isSending,
    bool? isChecking,
    AppFailure? failure,
    Duration? resendCooldown,
    bool? justResent,
    bool? checkedAndStillUnconfirmed,
    bool clearFailure = false,
  }) {
    return EmailVerificationState(
      isSending: isSending ?? this.isSending,
      isChecking: isChecking ?? this.isChecking,
      failure: clearFailure ? null : failure ?? this.failure,
      resendCooldown: resendCooldown ?? this.resendCooldown,
      justResent: justResent ?? this.justResent,
      checkedAndStillUnconfirmed:
          checkedAndStillUnconfirmed ?? this.checkedAndStillUnconfirmed,
    );
  }

  // Value equality matters here: the controller writes state once a second, and
  // without it every idle tick would rebuild the screen and schedule a frame.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmailVerificationState &&
          other.isSending == isSending &&
          other.isChecking == isChecking &&
          other.failure == failure &&
          other.resendCooldown == resendCooldown &&
          other.justResent == justResent &&
          other.checkedAndStillUnconfirmed == checkedAndStillUnconfirmed;

  @override
  int get hashCode => Object.hash(
    isSending,
    isChecking,
    failure,
    resendCooldown,
    justResent,
    checkedAndStillUnconfirmed,
  );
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
class EmailVerificationController extends AutoDisposeNotifier<EmailVerificationState>
    with WidgetsBindingObserver {
  /// How often to ask the provider while the screen is open. Firebase throttles
  /// aggressive polling, and the lifecycle hook covers the common case, so this
  /// is a backstop rather than the primary mechanism.
  static const Duration pollInterval = Duration(seconds: 5);

  /// Providers rate-limit verification emails; a visible countdown is friendlier
  /// than a `too-many-requests` error.
  static const Duration resendCooldown = Duration(minutes: 1);

  static const Duration _tick = Duration(seconds: 1);

  Timer? _timer;
  int _ticks = 0;
  bool _disposed = false;

  AuthService get _auth => ref.read(authServiceProvider);

  @override
  EmailVerificationState build() {
    final WidgetsBinding binding = WidgetsBinding.instance..addObserver(this);
    _timer = Timer.periodic(_tick, _onTick);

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

  /// Dispatches the confirmation email and starts the resend cooldown.
  Future<void> resend() async {
    if (!state.canResend) return;
    _set(
      state.copyWith(
        isSending: true,
        justResent: false,
        checkedAndStillUnconfirmed: false,
        clearFailure: true,
      ),
    );

    final VoidResult result = await _auth.sendEmailVerification();
    _set(
      switch (result) {
        Ok<void>() => state.copyWith(
          isSending: false,
          justResent: true,
          resendCooldown: resendCooldown,
        ),
        Err<void>(:final AppFailure failure) => state.copyWith(
          isSending: false,
          failure: failure,
        ),
      },
    );
  }

  /// The "I've confirmed it" button.
  Future<void> checkNow() => _check(userInitiated: true);

  void _onTick(Timer _) {
    if (_disposed) return;

    if (state.resendCooldown > Duration.zero) {
      final Duration remaining = state.resendCooldown - _tick;
      _set(
        state.copyWith(
          resendCooldown: remaining.isNegative ? Duration.zero : remaining,
        ),
      );
    }

    _ticks++;
    if (_ticks % (pollInterval.inSeconds ~/ _tick.inSeconds) == 0) {
      unawaited(_check(userInitiated: false));
    }
  }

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
    if (_disposed) return;

    // On success there is nothing to do with the value: refreshUser emitted on
    // the auth stream, and the gate is watching it. Only the "still not
    // confirmed" case needs saying, and only when the user asked.
    _set(
      switch (result) {
        Ok<AuthUser?>(:final AuthUser? value) => state.copyWith(
          isChecking: false,
          checkedAndStillUnconfirmed:
              userInitiated && !(value?.isEmailVerified ?? false),
        ),
        Err<AuthUser?>(:final AppFailure failure) => state.copyWith(
          isChecking: false,
          failure: userInitiated ? failure : null,
        ),
      },
    );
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
