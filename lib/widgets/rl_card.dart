import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A bordered, filled box for grouping content that belongs together.
///
/// The one boxed surface in the shared library — everything else in this app
/// is a flat row or sheet on the page background. Reach for it where several
/// related facts read as one unit (a device's identity, a table of its info)
/// rather than as one more row in a list.
class RlCard extends StatelessWidget {
  const RlCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gutter),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: palette.hairline),
        // Dark mode already separates from the canvas by tone alone —
        // `surfaceRaised` is lighter than the page there. In light mode the
        // two sit only a few points apart, so the card reads as washed out
        // without a soft lift to mark where it ends and the page begins.
        boxShadow: palette.isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: palette.ink.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
  }
}
