import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/sessions_providers.dart';
import '../score_drilldown_screen.dart';
import '../score_drilldowns/drilldown_parts.dart';
import '../session_scores_screen.dart';
import 'score_detail.dart';

/// The driver score as the summary's focal card: a thin oversized figure with
/// its band word, the verdict, and the four sub-scores underneath, each a way
/// in to its own drilldown.
///
/// The figure is light-weight and the card is the surface, so it leads the page
/// without outshouting the best lap's bold time above it.
class ScoreSummaryCard extends ConsumerWidget {
  const ScoreSummaryCard({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;
    final double? previous = ref.watch(previousOverallProvider(sessionId));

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
            RlPressable(
              onPressed: () => Navigator.of(
                context,
              ).push(SessionScoresScreen.route(sessionId)),
              semanticLabel: strings.summaryDriverScore,
              scale: 0.99,
              child: SizedBox(
                width: double.infinity,
                child: overall == null
                    ? Text(
                        ScoreDisplay.explainOrDefault(
                          SessionScore.overall,
                          summary.scoreReasons,
                          strings,
                        ),
                        style: context.typography.bodyMedium?.copyWith(
                          color: palette.inkMuted,
                        ),
                      )
                    : _Hero(
                        overall: overall,
                        headline: scoreHeadline(strings, summary),
                        previous: previous,
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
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
  const _Hero({
    required this.overall,
    required this.headline,
    required this.previous,
  });

  final double overall;
  final String headline;
  final double? previous;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ScoreBand band = ScoreScale.bandOf(overall);
    final Color tone = RlScoreChip.tone(palette, overall);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              '${ScoreScale.shown(overall)}',
              style: AppTypography.numeric(
                size: 76,
                color: palette.ink,
                weight: FontWeight.w300,
              ).copyWith(letterSpacing: -2, height: 1),
            ),
            const SizedBox(width: AppSpacing.lg),
            Text(
              band.label(strings).toUpperCase(),
              style: context.typography.labelMedium?.copyWith(
                color: tone,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          strings.summaryDriverScore,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          headline,
          style: context.typography.titleMedium?.copyWith(
            fontSize: 22,
            letterSpacing: -0.4,
          ),
        ),
        if (previous case final double before)
          ScoreSinceLastVisit(delta: overall - before),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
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
                            size: 16,
                            color: palette.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                        if (v != null) ...<Widget>[
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            ScoreScale.bandOf(v).label(context.strings),
                            style: context.typography.labelMedium?.copyWith(
                              color: ScoreScale.bandOf(v) == ScoreBand.needsWork
                                  ? palette.scoreLow
                                  : palette.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DrilldownBar(value: v, thickness: 4),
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
