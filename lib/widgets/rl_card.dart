import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// How a card separates itself from the page.
enum RlCardVariant {
  /// The default: lifted off the canvas, and holding one group of facts.
  raised,

  /// A wide, softly-cornered panel that other raised surfaces sit *inside* —
  /// a live readout, a ruled list of switches. Takes the lower `surface` tone
  /// and no shadow, so the tiles nested in it are the things that read as
  /// lifted rather than the panel itself.
  panel,
}

/// A filled, rounded box for grouping content that belongs together.
///
/// No border and no shadow: the surface tone alone lifts it off the canvas,
/// in both themes.
///
/// The one boxed surface in the shared library — everything else in this app
/// is a flat row or sheet on the page background. Reach for it where several
/// related facts read as one unit (a device's identity, a table of its info)
/// rather than as one more row in a list.
class RlCard extends StatelessWidget {
  const RlCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gutter),
    this.variant = RlCardVariant.raised,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final RlCardVariant variant;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool panel = variant == RlCardVariant.panel;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.all(
          Radius.circular(panel ? AppRadii.xl + 4 : AppRadii.xl + 2),
        ),
      ),
      child: child,
    );
  }
}
