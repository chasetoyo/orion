import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_logo.dart';
import '../../../../widgets/rl_motion.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scaffold.dart';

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
      showBackdropLines: true,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // A screen you can leave leads with the way out, sitting
                    // as close to the top as the safe area allows; the one you
                    // land on leads with the product, which wants room around
                    // it.
                    if (onBack != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      _BackLink(onTap: onBack!),
                    ] else ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      Center(
                        child: RlEntrance(
                          child: RlWordmark(
                            label: context.strings.appName,
                            markSize: 40,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxxl),
                    Text(title, style: context.typography.headlineLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Text(subtitle, style: context.typography.bodyMedium),
                    const SizedBox(height: AppSpacing.xxl),
                    ...children,
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  0,
                  AppSpacing.gutter,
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

class _BackLink extends StatelessWidget {
  const _BackLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        // Apple's 44pt minimum, with the arrow itself flush to the page
        // gutter so it lines up with the headline below rather than sitting
        // centred in an invisible square.
        child: SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 22,
              color: context.palette.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// "No account yet? Create one" — a sentence with one tappable clause.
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(prompt, style: context.typography.bodySmall),
        const SizedBox(width: AppSpacing.xs),
        RlPressable(
          onPressed: onTap,
          highlightRadius: AppRadii.sm,
          semanticLabel: actionLabel,
          child: Text(
            actionLabel,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
