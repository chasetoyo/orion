import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// The star beside a best figure.
///
/// Draws nothing in the standard colours, where the hue already says it.
class RlBestMark extends StatelessWidget {
  const RlBestMark({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    if (!palette.colorSafe) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Icon(Icons.star_rounded, size: 14, color: palette.best),
    );
  }
}
