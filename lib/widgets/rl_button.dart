import 'package:material_ui/material_ui.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/session_replay/replay_masks.dart';
import 'rl_motion.dart';
import 'rl_pressable.dart';

enum RlButtonVariant {
  /// Solid accent. One per screen, at most.
  primary,

  /// A quiet neutral fill — the second choice beside a primary.
  secondary,

  /// Text only, for tertiary actions and inline links.
  ghost,

  /// Solid red, for the confirming tap of something that can't be undone.
  danger,

  /// Red type in a faint red outline: offers a destructive action without
  /// shouting it, beside a [secondary] — "Retry" / "Discard".
  dangerQuiet,

  /// Muted text only — the way out that isn't the point of the screen
  /// ("Done" under "View summary").
  quiet,
}

enum RlButtonSize { regular, compact }

/// The app's only button.
///
/// Material's [ElevatedButton] family is not used anywhere. A button here is a
/// pill: fully rounded, flat-filled, scaling on press.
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

  /// A regular button spanning the page.
  static const double height = 54;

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
    final bool compact = size == RlButtonSize.compact;
    // A free-standing button (an empty state's way forward) sits a touch
    // shorter than one spanning the page, so it doesn't read as a slab.
    final double height = compact ? 44 : (expand ? RlButton.height : 52);
    final Color foreground = _foreground(palette);

    return RlPressable(
      onPressed: enabled ? onPressed : null,
      // A button is a commitment, not a browse — it gets the heavier tick.
      feedback: RlPressFeedback.action,
      semanticLabel: label,
      // Working, not unavailable.
      dimWhenDisabled: !isBusy,
      child: AnimatedContainer(
        duration: AppDurations.quick,
        curve: AppCurves.standard,
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: enabled || isBusy
              ? _fill(palette)
              : _fill(palette)?.withValues(alpha: 0.4),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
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
                      // The theme's track is close to [foreground] on a filled
                      // button, which reads as a ring standing still.
                      backgroundColor: foreground.withValues(alpha: 0.25),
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
                        child: ShownInReplay(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.labelLarge?.copyWith(
                              color: enabled || isBusy
                                  ? foreground
                                  : foreground.withValues(alpha: 0.6),
                              fontSize: compact ? 14 : 15,
                              fontWeight: compact
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                            ),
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
    RlButtonVariant.primary => palette.onAccent,
    RlButtonVariant.secondary => palette.ink,
    RlButtonVariant.ghost => palette.accent,
    RlButtonVariant.danger => palette.onTimer,
    RlButtonVariant.dangerQuiet => palette.destructive,
    RlButtonVariant.quiet => palette.inkMuted,
  };

  Color? _fill(AppPalette palette) => switch (variant) {
    RlButtonVariant.primary => palette.accent,
    RlButtonVariant.secondary => palette.quietFill,
    RlButtonVariant.danger => palette.danger,
    RlButtonVariant.ghost ||
    RlButtonVariant.dangerQuiet ||
    RlButtonVariant.quiet => null,
  };

  BoxBorder? _border(AppPalette palette) => switch (variant) {
    RlButtonVariant.dangerQuiet => Border.all(
      color: palette.destructive.withValues(alpha: 0.35),
    ),
    _ => null,
  };
}
