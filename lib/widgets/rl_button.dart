import 'package:flutter/material.dart';

import '../core/theme/app_gradients.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_motion.dart';
import 'rl_pressable.dart';

enum RlButtonVariant {
  /// Gradient fill. One per screen, at most.
  primary,

  /// Hairline outline on the canvas.
  secondary,

  /// Text only, for tertiary actions and inline links.
  ghost,

  /// Outlined, tinted for destructive confirmation inside a sheet.
  danger,
}

enum RlButtonSize { regular, compact }

/// The app's only button.
///
/// Material's [ElevatedButton] family is not used anywhere — the squared
/// corners, gradient fill and scale-on-press are what keep screens from reading
/// as a default Flutter app.
class RlButton extends StatelessWidget {
  const RlButton({
    required this.label,
    required this.onPressed,
    this.variant = RlButtonVariant.primary,
    this.size = RlButtonSize.regular,
    this.icon,
    this.isBusy = false,
    this.expand = true,
    super.key,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  final RlButtonVariant variant;
  final RlButtonSize size;
  final IconData? icon;

  /// Swaps the label for a spinner and blocks interaction.
  final bool isBusy;

  /// Stretch to the available width. Off for inline actions.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool enabled = onPressed != null && !isBusy;
    final double height = size == RlButtonSize.regular ? 54 : 40;
    final Color foreground = _foreground(palette);

    return RlPressable(
      onPressed: enabled ? onPressed : null,
      // A button is a commitment, not a browse — it gets the heavier tick.
      feedback: RlPressFeedback.action,
      darkenOnPress: true,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: AppDurations.quick,
        curve: AppCurves.standard,
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: size == RlButtonSize.regular
              ? AppSpacing.xl
              : AppSpacing.lg,
        ),
        decoration: BoxDecoration(
          gradient: variant == RlButtonVariant.primary
              ? AppGradients.accent(palette)
              : null,
          color: _fill(palette),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
          border: _border(palette),
        ),
        child: Center(
          widthFactor: expand ? null : 1,
          // Cross-fade rather than swap: a submit button that blinks between
          // its label and a spinner reads as a glitch, especially on the fast
          // requests where the busy state is only up for a few frames.
          child: RlSwap(
            alignment: Alignment.center,
            child: isBusy
                ? SizedBox.square(
                    key: const ValueKey<String>('busy'),
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: foreground,
                    ),
                  )
                : Row(
                    key: const ValueKey<String>('label'),
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (icon != null) ...<Widget>[
                        Icon(icon, size: 18, color: foreground),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      // A long label — a translation, or two buttons sharing a
                      // narrow row — shortens rather than overflowing the
                      // control it is inside.
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.labelLarge?.copyWith(
                            color: foreground,
                            fontSize: size == RlButtonSize.regular ? 15 : 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Color _foreground(AppPalette palette) => switch (variant) {
    RlButtonVariant.primary =>
      palette.isDark ? AppColors.asphalt900 : AppColors.white,
    RlButtonVariant.secondary => palette.ink,
    RlButtonVariant.ghost => palette.accent,
    RlButtonVariant.danger => palette.danger,
  };

  Color? _fill(AppPalette palette) => switch (variant) {
    RlButtonVariant.primary || RlButtonVariant.ghost => null,
    RlButtonVariant.secondary => palette.surfaceRaised,
    RlButtonVariant.danger => palette.danger.withValues(alpha: 0.08),
  };

  BoxBorder? _border(AppPalette palette) => switch (variant) {
    RlButtonVariant.primary || RlButtonVariant.ghost => null,
    RlButtonVariant.secondary => Border.all(color: palette.hairline),
    RlButtonVariant.danger => Border.all(
      color: palette.danger.withValues(alpha: 0.35),
    ),
  };
}
