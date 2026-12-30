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

/// Shared frame for the auth screens: mark, heading, subheading, form.
///
/// Keeps the vertical rhythm identical across all of them, with or without a
/// back button, so moving between them doesn't shift the page.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    required this.title,
    required this.subtitle,
    required this.children,
    this.emphasis,
    this.footer,
    this.onBack,
    this.isBusy = false,
    super.key,
  });

  final String title;
  final String subtitle;

  /// The part of [subtitle] to set in bold: the address an email went to.
  final String? emphasis;
  final List<Widget> children;

  /// Pinned below the form, above the safe area.
  final Widget? footer;

  /// Shows a back affordance when non-null.
  final VoidCallback? onBack;

  /// Holds the driver here while an answer is on its way: nothing takes a tap,
  /// and the system's back does nothing.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: !isBusy,
      child: AbsorbPointer(
        absorbing: isBusy,
        child: RlScaffold(
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: RlIconButton.extent,
                          child: onBack == null
                              ? null
                              : _BackButton(isBusy ? null : onBack),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xl,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const SizedBox(height: AppSpacing.sm),
                              const Center(
                                child: RlEntrance(child: RlLogoMark(size: 56)),
                              ),
                              const SizedBox(height: AppSpacing.page),
                              _Title(title),
                              const SizedBox(height: AppSpacing.sm),
                              _Subtitle(subtitle, emphasis: emphasis),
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

class _BackButton extends StatelessWidget {
  const _BackButton(this.onPressed);

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Where `RlAppBar` puts it on every other screen, not the form's margin.
      padding: const EdgeInsets.only(left: AppSpacing.md),
      child: Align(
        alignment: Alignment.centerLeft,
        child: RlIconButton(
          icon: const RlGlyph(RlGlyphs.chevronLeft),
          semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

class _Subtitle extends StatelessWidget {
  const _Subtitle(this.text, {this.emphasis});

  final String text;
  final String? emphasis;

  @override
  Widget build(BuildContext context) {
    final String bold = emphasis ?? '';
    final int start = bold.isEmpty ? -1 : text.indexOf(bold);
    return Text.rich(
      start < 0
          ? TextSpan(text: text)
          : TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text.substring(0, start)),
                TextSpan(
                  text: bold,
                  style: TextStyle(
                    color: context.palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(text: text.substring(start + bold.length)),
              ],
            ),
      textAlign: TextAlign.center,
      style: context.typography.bodyLarge?.copyWith(
        color: context.palette.inkMuted,
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: context.typography.headlineLarge?.copyWith(fontSize: 32),
    );
  }
}

/// A line of text that ends in a link.
class AuthSwitchPrompt extends StatelessWidget {
  const AuthSwitchPrompt({
    required this.prompt,
    required this.actionLabel,
    required this.onTap,
    this.alignment = WrapAlignment.center,
    super.key,
  });

  final String prompt;
  final String actionLabel;

  /// Null disables the link.
  final VoidCallback? onTap;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    // Wraps rather than overflows: at a large text size the prompt and its
    // action no longer fit on one line.
    return Wrap(
      alignment: alignment,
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
