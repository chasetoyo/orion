import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_ring_gauge.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_facts.dart';
import '../score_drilldown_screen.dart';
import '../score_drilldowns/drilldown_parts.dart';

/// The driver score as the summary's focal card: the overall in a ring, the
/// verdict beside it, and the four sub-scores underneath, each a way in to its
/// own drilldown. Numbers only, no band words: the bar and its colour already
/// say how good a score is. The ring itself goes nowhere: there is no page
/// with more to say about it than the card does.
class ScoreSummaryCard extends StatelessWidget {
  const ScoreSummaryCard({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg + AppSpacing.xxs,
          AppSpacing.lg + AppSpacing.xxs,
          AppSpacing.lg + AppSpacing.xxs,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              child: overall == null
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Text(
                        ScoreDisplay.explainOrDefault(
                          SessionScore.overall,
                          summary.scoreReasons,
                          strings,
                        ),
                        style: context.typography.bodyMedium?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    )
                  : _Hero(
                      overall: overall,
                      headline: scoreHeadline(strings, summary),
                    ),
            ),
            for (final SessionScore score in SessionScore.subScores)
              _SubScoreRow(
                label: ScoreDisplay.label(score, strings),
                value: summary.score(score),
                unavailable: ScoreDisplay.explainOrDefault(
                  score,
                  summary.scoreReasons,
                  strings,
                ),
                onTap: () => Navigator.of(
                  context,
                ).push(ScoreDrilldownScreen.route(sessionId, score)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.overall, required this.headline});

  final double overall;
  final String headline;

  static const double _ringSize = 104;
  static const double _ringStroke = 9;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.xs,
        bottom: AppSpacing.lg + AppSpacing.xxs,
      ),
      child: Row(
        children: <Widget>[
          SizedBox.square(
            dimension: _ringSize,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                RlRingGauge(
                  value: overall / 10,
                  size: _ringSize,
                  strokeWidth: _ringStroke,
                  color: RlScoreChip.tone(palette, overall),
                ),
                Text(
                  '${ScoreScale.shown(overall)}',
                  style: AppTypography.numeric(
                    size: 34,
                    color: palette.ink,
                    weight: FontWeight.w800,
                  ).copyWith(height: 1),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg + AppSpacing.xxs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.summaryDriverScore,
                  style: context.typography.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: palette.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  headline,
                  style: context.typography.titleMedium?.copyWith(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The one-line verdict on a session's score, e.g. "Quick, not consistent":
/// its strongest trait against its weakest.
String scoreHeadline(AppStrings strings, StoredSessionSummary summary) {
  final ({SessionScore strongest, SessionScore weakest})? contrast =
      scoreContrast(summary);
  if (contrast == null) return strings.scoreHeadlineEven;

  String trait(SessionScore score) => switch (score) {
    SessionScore.pace => strings.scoreTraitPace,
    SessionScore.consistency => strings.scoreTraitConsistency,
    SessionScore.control => strings.scoreTraitControl,
    SessionScore.improvement => strings.scoreTraitImprovement,
    SessionScore.overall => '',
  };

  final String strong = trait(contrast.strongest);
  return strings.scoreHeadline(
    strong.isEmpty
        ? strong
        : '${strong[0].toUpperCase()}${strong.substring(1)}',
    trait(contrast.weakest),
  );
}

class _SubScoreRow extends StatelessWidget {
  const _SubScoreRow({
    required this.label,
    required this.value,
    required this.unavailable,
    required this.onTap,
  });

  final String label;
  final double? value;
  final String unavailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;

    return RlPressable(
      onPressed: onTap,
      highlight: palette.pressWash,
      highlightRadius: AppRadii.md,
      semanticLabel: context.strings.scoreDrilldownOpen(
        label,
        v == null ? unavailable : '${ScoreScale.shown(v)}',
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: palette.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            label,
                            style: DrilldownText.rowLabel(context),
                          ),
                        ),
                        Text(
                          v == null ? '—' : '${ScoreScale.shown(v)}',
                          style: AppTypography.numeric(
                            size: 17,
                            color: palette.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DrilldownBar(value: v, thickness: 4),
                    if (v == null) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        unavailable,
                        style: context.typography.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
