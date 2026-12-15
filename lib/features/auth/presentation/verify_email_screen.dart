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
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/email_verification_controller.dart';
import '../application/sign_out_controller.dart';

/// Stands between an unconfirmed account and the app.
///
/// Reached from sign-up, and from sign-in when the account was never confirmed.
/// It has no "continue anyway" — the only way forward is the link in the email,
/// which [EmailVerificationController] watches for.
///
/// Centred rather than sharing the left-aligned form frame of the other auth
/// screens: there is no form here and nothing to fill in, so the screen is a
/// held moment rather than a page of work.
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

    return RlScaffold(
      showBackdropLines: true,
      body: SafeArea(
        child: RlPageWidth(
          child: Column(
            children: <Widget>[
              Expanded(
                // The block sits centred in whatever room is left, but still
                // scrolls when a notice or a small screen takes that room
                // away.
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints room) {
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: room.maxHeight),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.gutter,
                            vertical: AppSpacing.xl,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              const RlEntrance(child: _MailTile()),
                              const SizedBox(height: AppSpacing.xl),
                              RlEntrance(
                                index: 1,
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      strings.authVerifyTitle,
                                      textAlign: TextAlign.center,
                                      style: context.typography.headlineMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      strings.authVerifySubtitle(
                                        user?.email ?? '',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: context.typography.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xl),
                              const RlEntrance(
                                index: 2,
                                child: _WaitingIndicator(),
                              ),
                              if (state.justResent) ...<Widget>[
                                const SizedBox(height: AppSpacing.xl),
                                RlNotice(
                                  message: strings.authVerifyResentNotice,
                                  tone: RlNoticeTone.success,
                                ),
                              ],
                              if (state.checkedAndStillUnconfirmed) ...<Widget>[
                                const SizedBox(height: AppSpacing.xl),
                                RlNotice(
                                  message: strings.authVerifyNotConfirmedYet,
                                  tone: RlNoticeTone.info,
                                ),
                              ],
                              if (state.failure != null) ...<Widget>[
                                const SizedBox(height: AppSpacing.xl),
                                RlNotice(
                                  message: state.failure!.describe(strings),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  0,
                  AppSpacing.gutter,
                  AppSpacing.lg,
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      strings.authVerifyHint,
                      textAlign: TextAlign.center,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.inkFaint,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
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
                    const SizedBox(height: AppSpacing.sm),
                    RlButton(
                      label: strings.authVerifyUseAnotherAccount,
                      variant: RlButtonVariant.ghost,
                      // Through the controller like every other sign-out: an
                      // unconfirmed account has nothing cached yet, but "sign
                      // out" meaning two different things depending on which
                      // screen you left from is how one of them ends up
                      // forgotten.
                      onPressed: () => ref
                          .read(signOutControllerProvider.notifier)
                          .signOut(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one piece of imagery on the screen: a mail icon on a raised tile.
///
/// Carries a faint accent wash rather than a flat fill so it reads as part of
/// the brand rather than as a stock icon dropped onto a square.
class _MailTile extends StatelessWidget {
  const _MailTile();

  static const double _size = 64;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          palette.accent.withValues(alpha: 0.08),
          palette.surface,
        ),
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Icon(Icons.mail_outline_rounded, size: 30, color: palette.accent),
    );
  }
}

/// "We're listening" — the dots say it is live, the label says what for.
class _WaitingIndicator extends StatelessWidget {
  const _WaitingIndicator();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const RlActivityDots(),
        const SizedBox(width: AppSpacing.md),
        Text(
          context.strings.authVerifyWaiting,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}
