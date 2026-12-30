import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_notice.dart';
import '../application/email_verification_controller.dart';
import '../application/resend_wait.dart';
import '../application/sign_out_controller.dart';
import 'widgets/auth_layout.dart';

/// Stands between an unconfirmed account and the app.
///
/// Reached from sign-up, and from sign-in when the account was never confirmed.
/// It has no "continue anyway" — the only way forward is the link in the email,
/// which [EmailVerificationController] watches for.
///
/// Shares the auth screens' frame, so arriving here from sign-up reads as the
/// next page of the same form rather than a different kind of screen.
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
      isBusy: state.isChecking,
      title: strings.authVerifyTitle,
      subtitle: strings.authVerifySubtitle(user?.email ?? ''),
      emphasis: user?.email,
      footer: Column(
        children: <Widget>[
          RlButton(
            label: strings.authVerifyCheckAction,
            isBusy: state.isChecking,
            onPressed: controller.checkNow,
          ),
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.authVerifyUseAnotherAccount,
            variant: RlButtonVariant.ghost,
            size: RlButtonSize.compact,
            expand: false,
            // Through the controller like every other sign-out: an unverified
            // account has nothing cached yet, but "sign out" meaning two
            // different things depending on which screen you left from is how
            // one of them ends up forgotten.
            onPressed: state.isChecking
                ? null
                : () => ref.read(signOutControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      children: <Widget>[
        const _WaitingCard(),
        if (state.checkedAndStillUnconfirmed) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(
            message: strings.authVerifyNotVerifiedYet,
            tone: RlNoticeTone.info,
          ),
        ],
        if (state.failure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(message: state.failure!.describe(strings)),
        ],
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: _ResendHint(user?.email ?? '', enabled: !state.isChecking),
        ),
      ],
    );
  }
}

/// What to do when nothing arrived: a link, or how long until there is one.
class _ResendHint extends ConsumerWidget {
  const _ResendHint(this.email, {required this.enabled});

  final String email;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final Duration wait = ref.watch(
      resendWaitProvider(SentEmail(EmailKind.verification, email)),
    );
    if (wait > Duration.zero) {
      return Text(
        strings.authVerifyResendWait(wait.inSeconds),
        style: context.typography.bodyMedium,
      );
    }
    return AuthSwitchPrompt(
      prompt: strings.authVerifyResendPrompt,
      actionLabel: strings.authVerifyResendAction,
      alignment: WrapAlignment.start,
      onTap: enabled
          ? ref.read(emailVerificationControllerProvider.notifier).resend
          : null,
    );
  }
}

/// "We're listening": the dots say it is live, the label says what for.
class _WaitingCard extends StatelessWidget {
  const _WaitingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Row(
        children: <Widget>[
          const RlActivityDots(),
          const SizedBox(width: AppSpacing.md),
          Text(
            context.strings.authVerifyWaiting,
            style: context.typography.bodyMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
