import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/score_display.dart';
import '../../application/sessions_providers.dart';
import '../score_drilldown_screen.dart';
import '../score_drilldowns/drilldown_parts.dart';
import '../session_scores_screen.dart';
import 'score_detail.dart';

/// The driver score as the summary's focal card: a large ring, the verdict,
/// and the four sub-scores underneath, each a way in to its own drilldown.
///
/// It wins attention through the ring and the card, not through type size —
/// the best lap above it stays the largest number on the page.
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
              child: Row(
                children: <Widget>[
                  ScoreRing(
                    value: overall,
                    dimension: 104,
                    stroke: 9,
                    numeralSize: 32,
                    color: palette.scoreHigh,
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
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
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                strings.summaryDriverScore,
                                style: context.typography.bodyMedium?.copyWith(
                                  color: palette.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                scoreHeadline(strings, summary),
                                style: context.typography.titleMedium?.copyWith(
                                  fontSize: 21,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              if (previous case final double before)
                                ScoreSinceLastVisit(delta: overall - before),
                            ],
                          ),
                  ),
                ],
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
        v == null ? unavailable : v.toStringAsFixed(1),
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
                          v == null ? '—' : v.toStringAsFixed(1),
                          style: AppTypography.numeric(
                            size: 16,
                            color: palette.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DrilldownBar(
                      value: v,
                      thickness: 4,
                      color: palette.scoreHigh,
                    ),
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
