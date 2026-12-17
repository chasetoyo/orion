import 'dart:math' as math;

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
import '../../application/score_facts.dart';
import '../../application/sessions_providers.dart';
import '../score_drilldown_screen.dart';
import '../score_drilldowns/drilldown_parts.dart';

/// The driver score as the summary's focal card: a large figure with its band
/// beside the title, the verdict, and the four sub-scores underneath, each a way
/// in to its own drilldown. The figure itself goes nowhere: there is no page
/// with more to say about it than the card does.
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
            SizedBox(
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
          children: <Widget>[
            Expanded(
              child: Text(
                strings.summaryDriverScore,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ),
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
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${ScoreScale.shown(overall)}',
          style: AppTypography.numeric(
            size: 88,
            color: palette.ink,
            weight: FontWeight.w300,
          ).copyWith(letterSpacing: -3, height: 1),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          headline,
          style: context.typography.titleMedium?.copyWith(
            fontSize: 20,
            letterSpacing: -0.3,
          ),
        ),
        if (previous case final double before)
          ScoreSinceLastVisit(delta: overall - before),
        const SizedBox(height: AppSpacing.lg),
      ],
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

/// "↗ 0.6 since your last visit": which way the overall moved, and by how
/// much, against the previous scored session at this layout.
class ScoreSinceLastVisit extends StatelessWidget {
  const ScoreSinceLastVisit({required this.delta, super.key});

  final double delta;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool up = delta >= 0;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          // The straight arrow turned a quarter, so the direction reads as a
          // trend rather than a sort order.
          Transform.rotate(
            angle: up ? math.pi / 4 : -math.pi / 4,
            child: RlGlyph(
              up ? RlGlyphs.arrowUp : RlGlyphs.arrowDown,
              size: 14,
              color: up ? palette.success : palette.danger,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              context.strings.scoreSinceLastVisit(
                '${ScoreScale.shown(delta.abs())}',
              ),
              style: context.typography.bodyMedium?.copyWith(
                fontSize: 14,
                color: palette.inkMuted,
              ),
            ),
          ),
        ],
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
