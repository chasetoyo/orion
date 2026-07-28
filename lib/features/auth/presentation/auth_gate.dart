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
/// on sign-in or sign-out — they change the auth state and this rebuilds, so
/// there is no route stack to unwind and no way to land on a stale screen.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AuthUser?> authState = ref.watch(authStateProvider);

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
