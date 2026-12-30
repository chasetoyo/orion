import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_button.dart';
import 'rl_glyph.dart';
import 'rl_tab_bar.dart';

/// An empty state as the body of a sliver on a tab.
///
/// The fill runs to the bottom of the screen, under the floating tab bar, so
/// without clearing the bar the state centres low. The bar's height comes off
/// the bottom here, so it centres in the space the driver can actually see.
class RlSliverEmptyState extends StatelessWidget {
  const RlSliverEmptyState({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: RlTabBar.reservedHeight(context)),
        child: child,
      ),
    );
  }
}

/// An empty state centred on the whole screen, whatever sits above it.
///
/// Centring in the space left under a header reads as low. Reserving the same
/// height below as is taken above puts it in the middle of the phone, at the
/// same height on every screen. For bodies that reach the bottom edge.
class RlSliverScreenCenter extends StatelessWidget {
  const RlSliverScreenCenter({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.sizeOf(context).height;

    return SliverLayoutBuilder(
      builder: (BuildContext context, SliverConstraints constraints) {
        final double above =
            screenHeight -
            constraints.viewportMainAxisExtent +
            constraints.precedingScrollExtent;

        return SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: above),
            child: child,
          ),
        );
      },
    );
  }
}

/// What a screen shows before it has any data, or when it can't get any.
///
/// A mark in a soft disc, a heading and one sentence, then at most one way
/// forward — no illustration, no oversized emoji.
class RlEmptyState extends StatelessWidget {
  const RlEmptyState({
    required this.title,
    required this.message,
    this.icon,
    this.glyph,
    this.actionLabel,
    this.onAction,
    this.isActionBusy = false,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.reserveTitle,
    this.reserveMessage,
    super.key,
  });

  final String title;
  final String message;
  final IconData? icon;

  /// A drawn mark; preferred over [icon].
  final RlGlyphs? glyph;
  final String? actionLabel;

  /// Null with an [actionLabel] set hides the button but keeps its space, so
  /// the state doesn't jump when the action becomes available.
  final VoidCallback? onAction;

  /// Swaps the action's label for a spinner while it runs.
  final bool isActionBusy;

  /// A second way out, for the empty states that genuinely have two.
  ///
  /// Rendered as a ghost beneath the first, never beside it: two buttons of
  /// equal weight in the middle of an empty screen is a question, and an empty
  /// state should be an answer with a footnote.
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// The copy this state will swap to in place. Room is kept for whichever
  /// wraps to more lines, so the swap doesn't move anything.
  final String? reserveTitle;
  final String? reserveMessage;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasMark = glyph != null || icon != null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl + AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (hasMark) ...<Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: palette.surface,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: glyph != null
                    ? RlGlyph(glyph!, size: 26, color: palette.accent)
                    : Icon(icon, size: 26, color: palette.accent),
              ),
              const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
            ],
            _ReservedText(
              title,
              reserve: reserveTitle,
              style: context.typography.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            _ReservedText(
              message,
              reserve: reserveMessage,
              style: context.typography.bodyMedium,
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              Visibility(
                visible: onAction != null,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: RlButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  isBusy: isActionBusy,
                  expand: false,
                ),
              ),
            ],
            if (secondaryActionLabel != null &&
                onSecondaryAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              RlButton(
                label: secondaryActionLabel!,
                onPressed: onSecondaryAction,
                variant: RlButtonVariant.quiet,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Centred text that is as tall as the taller of itself and [reserve].
class _ReservedText extends StatelessWidget {
  const _ReservedText(this.text, {required this.reserve, required this.style});

  final String text;
  final String? reserve;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final Widget visible = Text(
      text,
      textAlign: TextAlign.center,
      style: style,
    );
    if (reserve == null) return visible;

    return Stack(
      alignment: Alignment.topCenter,
      children: <Widget>[
        Visibility(
          visible: false,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Text(reserve!, textAlign: TextAlign.center, style: style),
        ),
        visible,
      ],
    );
  }
}
