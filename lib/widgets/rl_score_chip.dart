import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The rectangular score badge on a session card and the summary screen.
///
/// Rectangular rather than the pill shape `RlChip` uses — a deliberate visual
/// break, so a score reads as a rating rather than a selectable filter.
class RlScoreChip extends StatelessWidget {
  const RlScoreChip({required this.score, super.key});

  /// 0.0–10.0. Always shown to one decimal place, regardless of how much
  /// precision the source value actually carries.
  final double score;

  /// Green at 8 and above, amber from 5 up to 8, red below 5 — fixed
  /// thresholds rather than anything derived from a distribution, so the
  /// same score reads the same colour everywhere it appears.
  ///
  /// Public because "everywhere" now includes a bar, a gauge and a drilldown's
  /// headline, and four private copies of three thresholds is three chances
  /// for one of them to drift.
  static Color toneFor(AppPalette palette, double score) {
    if (score >= 8) return palette.scoreHigh;
    if (score >= 5) return palette.scoreMid;
    return palette.scoreLow;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tone = toneFor(palette, score);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
        border: Border.all(color: tone),
      ),
      child: Text(
        score.toStringAsFixed(1),
        style: AppTypography.numeric(size: 15, color: tone),
      ),
    );
  }
}
