import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../shell/presentation/home_shell.dart';
import '../../splash/splash_screen.dart';
import 'sign_in_screen.dart';
import 'verify_email_screen.dart';

/// Chooses the root of the tree from the auth stream.
///
/// The only place that decides signed-in vs signed-out. Screens never navigate
/// on sign-in or sign-out — they change the auth state and this rebuilds. Some
/// screens (sign-up, forgot-password) are still reached by a plain
/// [Navigator.push], so this is also the only place allowed to pop back to
/// itself when that push needs unwinding — see the listener below.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AuthUser?> authState = ref.watch(authStateProvider);

    // Sign-up and forgot-password are reached via Navigator.push, so they sit
    // on top of this gate. Gaining a session doesn't unwind that push on its
    // own, which would leave the swap below correct but invisible — so this
    // is the one place allowed to pop, back to the gate itself.
    ref.listen<AsyncValue<AuthUser?>>(authStateProvider, (
      AsyncValue<AuthUser?>? previous,
      AsyncValue<AuthUser?> next,
    ) {
      final bool gainedSession =
          previous?.valueOrNull == null && next.valueOrNull != null;
      if (gainedSession) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      }
    });

    return AnimatedSwitcher(
      duration: AppDurations.standard,
      child: authState.when(
        loading: () => const SplashScreen(key: ValueKey<String>('splash')),
        // A stream error means the identity provider itself is unreachable.
        // Falling back to sign-in gives the user something to act on; the
        // failure surfaces again, described, when they submit.
        error: (Object _, StackTrace _) =>
            const SignInScreen(key: ValueKey<String>('auth')),
        data: (AuthUser? user) => switch (user) {
          null => const SignInScreen(key: ValueKey<String>('auth')),
          // An account that was never confirmed gets no further, whether it
          // arrived here from sign-up or from signing in later.
          AuthUser(isEmailVerified: false) => const VerifyEmailScreen(
            key: ValueKey<String>('verify'),
          ),
          _ => const HomeShell(key: ValueKey<String>('home')),
        },
      ),
    );
  }
}
