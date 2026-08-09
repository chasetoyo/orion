import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_notice.dart';
import '../application/email_verification_controller.dart';
import '../application/sign_out_controller.dart';
import 'widgets/auth_layout.dart';

/// Stands between an unconfirmed account and the app.
///
/// Reached from sign-up, and from sign-in when the account was never confirmed.
/// It has no "continue anyway" — the only way forward is the link in the email,
/// which [EmailVerificationController] watches for.
class VerifyEmailScreen extends ConsumerWidget {
  const VerifyEmailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AuthUser? user = ref.watch(currentUserProvider);
    final EmailVerificationState state = ref.watch(
      emailVerificationControllerProvider,
    );
    final EmailVerificationController controller = ref.read(
      emailVerificationControllerProvider.notifier,
    );

    return AuthLayout(
      title: strings.authVerifyTitle,
      subtitle: strings.authVerifySubtitle(user?.email ?? ''),
      footer: RlButton(
        label: strings.authVerifyUseAnotherAccount,
        variant: RlButtonVariant.ghost,
        // Through the controller like every other sign-out: an unconfirmed
        // account has nothing cached yet, but "sign out" meaning two different
        // things depending on which screen you left from is how one of them
        // ends up forgotten.
        onPressed: () => ref.read(signOutControllerProvider.notifier).signOut(),
      ),
      children: <Widget>[
        const _WaitingIndicator(),
        const SizedBox(height: AppSpacing.xl),
        Text(strings.authVerifyHint, style: context.typography.bodyMedium),
        if (state.justResent) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(
            message: strings.authVerifyResentNotice,
            tone: RlNoticeTone.success,
          ),
        ],
        if (state.checkedAndStillUnconfirmed) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(
            message: strings.authVerifyNotConfirmedYet,
            tone: RlNoticeTone.info,
          ),
        ],
        if (state.failure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(message: state.failure!.describe(strings)),
        ],
        const SizedBox(height: AppSpacing.xl),
        RlButton(
          label: strings.authVerifyCheckAction,
          isBusy: state.isChecking,
          onPressed: controller.checkNow,
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: state.resendCooldown == Duration.zero
              ? strings.authVerifyResendAction
              : strings.authVerifyResendCooldown(
                  state.resendCooldown.inSeconds,
                ),
          variant: RlButtonVariant.secondary,
          isBusy: state.isSending,
          onPressed: state.canResend ? controller.resend : null,
        ),
      ],
    );
  }
}

/// A quiet "we're listening" line.
///
/// Static on purpose. A spinner would claim the app is busy when the work is
/// entirely in the user's inbox, and an indefinite animation on a screen
/// someone may sit on for minutes repaints for no reason.
class _WaitingIndicator extends StatelessWidget {
  const _WaitingIndicator();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: palette.accent,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          context.strings.authVerifyWaiting,
          style: context.typography.labelMedium?.copyWith(
            color: palette.accent,
          ),
        ),
      ],
    );
  }
}
