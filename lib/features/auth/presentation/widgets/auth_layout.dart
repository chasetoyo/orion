import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_logo.dart';
import '../../../../widgets/rl_motion.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scaffold.dart';

/// Marks an email field as the account name of a saved login.
///
/// The username hint comes first because iOS reads only the first one, and
/// pairs a username with a password when it fills or saves a login.
const List<String> emailAutofillHints = <String>[
  AutofillHints.username,
  AutofillHints.email,
];

/// Shared frame for the three auth screens: mark, heading, subheading, form.
///
/// Keeps the vertical rhythm identical across sign-in, sign-up and reset so
/// moving between them doesn't shift the page.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    required this.title,
    required this.subtitle,
    required this.children,
    this.footer,
    this.onBack,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  /// Pinned below the form, above the safe area.
  final Widget? footer;

  /// Shows a back affordance when non-null.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return RlScaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // A screen you can leave leads with the way out, on the
                    // title's own row; the one you land on leads with the
                    // product, which wants room around it.
                    if (onBack != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          RlIconButton(
                            icon: const RlGlyph(RlGlyphs.chevronLeft),
                            semanticLabel: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            onPressed: onBack,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: _Title(title)),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ] else ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      const RlEntrance(child: RlLogoMark(size: 40)),
                      const SizedBox(height: AppSpacing.xl + AppSpacing.md),
                      _Title(title),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text(
                      subtitle,
                      style: context.typography.bodyLarge?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    // One group, so a password manager sees the email and
                    // password as one login. Leaving the form saves nothing:
                    // `AuthGate` asks for the save once the login has worked.
                    AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: children,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  0,
                  AppSpacing.xl,
                  AppSpacing.lg,
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// Scrolls [field] into view once the frame that shows its error has built.
///
/// Validation runs with the keyboard still up, which on a short screen leaves
/// room for little more than the field itself. An error that renders below it
/// is then clipped by the pinned footer, so the form fails without saying why.
/// The error is part of the field's own box, so revealing the field reveals it.
void revealFieldError(GlobalKey field) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final BuildContext? context = field.currentContext;
    if (context == null || !context.mounted) return;
    Scrollable.ensureVisible(
      context,
      duration: AppDurations.standard,
      curve: AppCurves.standard,
    );
  });
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: context.typography.headlineLarge?.copyWith(fontSize: 32),
    );
  }
}

class AuthSwitchPrompt extends StatelessWidget {
  const AuthSwitchPrompt({
    required this.prompt,
    required this.actionLabel,
    required this.onTap,
    super.key,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Wraps rather than overflows: at a large text size the prompt and its
    // action no longer fit on one line.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          prompt,
          style: context.typography.bodyMedium?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        RlPressable(
          onPressed: onTap,
          highlightRadius: AppRadii.sm,
          semanticLabel: actionLabel,
          child: Text(
            actionLabel,
            style: context.typography.bodyMedium?.copyWith(
              color: context.palette.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
