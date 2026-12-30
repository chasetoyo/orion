import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../shell/presentation/home_shell.dart';
import '../application/account_check.dart';
import '../application/just_verified_controller.dart';
import '../application/sign_out_controller.dart';
import 'email_verified_screen.dart';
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
    final bool justVerified = ref.watch(justVerifiedProvider);

    // Screens on both sides of the gate are reached via Navigator.push and sit
    // on top of it: sign-up and forgot-password before a session, settings and
    // the account screen after one. Changing session doesn't unwind those
    // pushes on its own, which would leave the swap below correct but hidden
    // under whatever was open — a driver signing out from Account settings
    // watched the sheet close and nothing else happen. So this is the one
    // place allowed to pop, back to the gate itself, in either direction.
    ref.listen<AsyncValue<AuthUser?>>(authStateProvider, (
      AsyncValue<AuthUser?>? previous,
      AsyncValue<AuthUser?> next,
    ) {
      // `previous == null` is the first emission, not a change: there was no
      // session to gain or lose before the stream had spoken once.
      if (previous == null) return;
      final bool changedSession =
          (previous.valueOrNull == null) != (next.valueOrNull == null);
      // Offers the login to the password manager. Done here, before the forms
      // go, because they drop what was typed when they are disposed.
      if (changedSession && next.valueOrNull != null) {
        TextInput.finishAutofillContext();
      }
      if (changedSession) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      }

      // Account deletion and a rejected session both end here without passing
      // through sign-out, which does its own clearing and ignores this.
      if (previous.valueOrNull != null && next.valueOrNull == null) {
        unawaited(
          ref.read(signOutControllerProvider.notifier).clearAfterLostSession(),
        );
      }
    });

    return AnimatedSwitcher(
      duration: AppDurations.standard,
      child: authState.when(
        // Never seen: the splash sits over the whole app until this resolves.
        loading: () => const SizedBox.expand(key: ValueKey<String>('loading')),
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
          _ when justVerified => const EmailVerifiedScreen(
            key: ValueKey<String>('verified'),
          ),
          // The shell starts syncing as soon as it builds, so it waits.
          _ when ref.watch(accountCheckProvider).valueOrNull != true =>
            // At launch the splash covers this; after signing in nothing does.
            const _Checking(key: ValueKey<String>('checking')),
          _ => const HomeShell(key: ValueKey<String>('home')),
        },
      ),
    );
  }
}

class _Checking extends StatelessWidget {
  const _Checking({super.key});

  @override
  Widget build(BuildContext context) =>
      const RlScaffold(body: Center(child: CircularProgressIndicator()));
}
