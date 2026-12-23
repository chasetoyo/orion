import 'package:material_ui/material_ui.dart';

import '../core/localization/strings_context.dart';
import '../core/scoring/score_band.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The score badge on a session card: the figure in its band's colour on a
/// faint wash of the same, with no outline — a rating, not a control.
class RlScoreChip extends StatelessWidget {
  const RlScoreChip({
    required this.score,
    this.lowConfidence = false,
    super.key,
  });

  /// 0.0–10.0 as the server sends it, shown as a whole number out of 100.
  /// Null is a session that has no score: a grey chip with a dash.
  final double? score;

  /// Drops the band colour: the figure is there, but too thin to read as good
  /// or bad. Said aloud to a screen reader, which can't see the dimming.
  /// Ignored when there is no [score].
  final bool lowConfidence;

  /// The brand accent, and coral only for a score that needs work. The same
  /// [ScoreBand] decides the word and the colour, so they never disagree.
  static Color tone(AppPalette palette, double score) =>
      ScoreScale.bandOf(score) == ScoreBand.needsWork
      ? palette.scoreLow
      : palette.accent;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? score = this.score;
    final bool dimmed = score != null && lowConfidence;
    final Color band = score == null || dimmed
        ? palette.inkMuted
        : tone(palette, score);

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: band.withValues(alpha: 0.16),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Text(
        score == null ? '—' : '${ScoreScale.shown(score)}',
        semanticsLabel: score == null
            ? context.strings.scoreUnavailable
            : dimmed
            ? '${ScoreScale.shown(score)}, ${context.strings.scoreLowConfidence}'
            : null,
        style: AppTypography.numeric(
          size: 13,
          color: band,
          weight: FontWeight.w600,
        ).copyWith(letterSpacing: 0),
      ),
    );
  }
}
