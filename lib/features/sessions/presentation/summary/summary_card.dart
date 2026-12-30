import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';

/// One card on the summary: a title, an optional short note beside the
/// chevron, and the graph underneath. The whole card opens its drill-down.
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    required this.title,
    required this.child,
    this.note,
    this.route,
    super.key,
  });

  final String title;
  final Widget child;

  /// What the graph compares, when the title alone doesn't say.
  final String? note;

  /// Built on tap. A card without one goes nowhere and shows no chevron.
  final Route<void> Function()? route;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? note = this.note;
    final Route<void> Function()? route = this.route;

    final Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: context.typography.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (note != null)
                  Flexible(
                    child: Text(
                      note,
                      textAlign: TextAlign.end,
                      style: context.typography.bodySmall?.copyWith(
                        fontSize: 13,
                        color: palette.inkMuted,
                      ),
                    ),
                  ),
                if (route != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  RlGlyph(
                    RlGlyphs.chevronRight,
                    size: 18,
                    color: palette.inkMuted,
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
    if (route == null) return card;
    return RlPressable(
      onPressed: () => Navigator.of(context).push(route()),
      scale: 0.99,
      highlightRadius: AppRadii.sheet,
      child: card,
    );
  }
}
