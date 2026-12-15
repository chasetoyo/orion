import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The score badge on a session card: the figure in its band's colour on a
/// faint wash of the same, with no outline — a rating, not a control.
class RlScoreChip extends StatelessWidget {
  const RlScoreChip({required this.score, super.key});

  /// 0.0–10.0. Always shown to one decimal place, regardless of how much
  /// precision the source value actually carries.
  final double score;

  /// Teal at 7 and above, amber from 4 up to 7, coral below 4 — fixed
  /// thresholds rather than anything derived from a distribution, so the
  /// same score reads the same colour everywhere it appears.
  static Color tone(AppPalette palette, double score) {
    if (score >= 7) return palette.scoreHigh;
    if (score >= 4) return palette.scoreMid;
    return palette.scoreLow;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color band = tone(palette, score);

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: band.withValues(alpha: 0.16),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Text(
        score.toStringAsFixed(1),
        style: AppTypography.numeric(
          size: 13,
          color: band,
          weight: FontWeight.w600,
        ).copyWith(letterSpacing: 0),
      ),
    );
  }
}
