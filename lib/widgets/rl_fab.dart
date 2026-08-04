import 'package:flutter/material.dart';

import '../core/theme/app_gradients.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// The one primary action on a list screen, parked in the bottom-right corner.
///
/// Not Material's [FloatingActionButton]: that arrives with its own elevation
/// model, its own splash and a shape that belongs to a different design system.
/// This is the app's gradient fill in a circle, on the same press primitive as
/// every other control.
///
/// Circular rather than the squared corners the rest of the app uses, and
/// deliberately so — the only round thing on the screen is the only thing
/// floating above it, which is what tells a thumb it is not part of the list.
///
/// Position it with [RlFabLayer] rather than by hand, so the inset from the
/// screen edge and the clearance above a tab bar are decided in one place.
class RlFab extends StatelessWidget {
  const RlFab({
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    super.key,
  });

  final IconData icon;

  /// Null disables it — the button dims rather than disappearing, so the
  /// corner does not change shape between one build and the next.
  final VoidCallback? onPressed;

  final String semanticLabel;

  /// Comfortably past the 44pt minimum: this is a one-handed target reached
  /// with a thumb, often in gloves at a track.
  static const double diameter = 56;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool enabled = onPressed != null;

    return RlPressable(
      onPressed: onPressed,
      scale: 0.92,
      feedback: RlPressFeedback.action,
      semanticLabel: semanticLabel,
      highlightRadius: AppRadii.pill,
      child: AnimatedOpacity(
        duration: AppDurations.quick,
        curve: AppCurves.standard,
        opacity: enabled ? 1 : 0.4,
        child: Container(
          width: diameter,
          height: diameter,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: AppGradients.accent(palette),
            shape: BoxShape.circle,
            // A single soft shadow in the accent's own hue rather than black.
            // Neutral drop shadows on a near-white canvas read as grubby; this
            // lifts the button off the page without introducing a second
            // colour.
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.accent.withValues(
                  alpha: palette.isDark ? 0.32 : 0.28,
                ),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(icon, size: 24, color: palette.onAccent),
        ),
      ),
    );
  }
}

/// Floats [fab] over [child] in the bottom-right corner.
///
/// Every screen that uses one is a scrolling list, so the button has to sit in
/// a [Stack] above the scroll view rather than in the layout — and every one of
/// them needs the same inset. Doing it here means a second FAB screen cannot
/// land two points off from the first.
class RlFabLayer extends StatelessWidget {
  const RlFabLayer({required this.child, required this.fab, super.key});

  final Widget child;
  final Widget fab;

  /// Distance from the screen's right and bottom edges. Wider than the page
  /// gutter on purpose: a control that floats needs to read as clear of the
  /// content underneath it, not aligned to it.
  static const double inset = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        child,
        // Inside the safe area so the button clears a home indicator; the
        // scaffold's bottom bar, where there is one, has already been taken
        // out of this box before the body is laid out.
        Positioned(
          right: inset,
          bottom: inset,
          child: SafeArea(top: false, left: false, right: false, child: fab),
        ),
      ],
    );
  }
}
