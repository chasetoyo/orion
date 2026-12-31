import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/session_replay/replay_masks.dart';
import 'rl_glyph.dart';
import 'rl_pressable.dart';

/// A card that leads to another page: an accent glyph on a raised tile, a
/// title with its one-line subtitle, and a chevron.
///
/// One card per destination, with a gap between, rather than rows sharing a
/// surface. Use it where a handful of large targets index a section; a long
/// list of small ones is still [RlListRow] inside an [RlGroup].
class RlNavCard extends StatelessWidget {
  const RlNavCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.glyph,
    this.icon,
    this.value,
    this.status,
    super.key,
  }) : assert(
         (glyph == null) != (icon == null),
         'Give a card a glyph or an icon, not both',
       );

  /// The card's mark: one of the app's own, or a Material [icon] where the
  /// destination is already known by one.
  final RlGlyphs? glyph;
  final IconData? icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Right-aligned secondary text, e.g. a live reading.
  final String? value;

  /// A small mark before the chevron, e.g. a link dot.
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onTap,
      highlightRadius: AppRadii.xl + 2,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadii.xl + 2),
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: palette.surfaceRaised,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.lg + 2),
                ),
              ),
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 24, color: palette.accent)
                    : RlGlyph(glyph!, size: 24, color: palette.accent),
              ),
            ),
            const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ShownInReplay(
                    child: Text(
                      title,
                      style: context.typography.titleMedium?.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (value != null) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ),
            ],
            if (status != null) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              status!,
            ],
            const SizedBox(width: AppSpacing.md),
            RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}
