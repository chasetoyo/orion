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
import '../../../../widgets/rl_ring_gauge.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_message.dart';
import '../score_drilldown_screen.dart';

/// The driver score as the summary's focal card: the overall in a ring, the
/// verdict beside it, and the four sub-scores underneath, each a way in to its
/// own drilldown. Numbers only, no band words: the bar and its colour already
/// say how good a score is. The ring itself goes nowhere: there is no page
/// with more to say about it than the card does.
class ScoreSummaryCard extends ConsumerWidget {
  const ScoreSummaryCard({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  /// The card's content inset, kept by each part rather than the card.
  static const double inset = AppSpacing.lg + AppSpacing.xxs;

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;

    // Clipped so a pressed row's wash keeps to the card's corners.
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      child: ColoredBox(
        color: palette.surface,
        // No side padding on the card itself: the rows' hairlines run edge to
        // edge, and each part pads its own content.
        child: Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.lg + AppSpacing.xxs,
            bottom: AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: overall == null
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(
                          ScoreSummaryCard.inset,
                          0,
                          ScoreSummaryCard.inset,
                          AppSpacing.lg,
                        ),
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
                        headline:
                            ScoreMessage.headline(
                              strings,
                              summary,
                              isFirstVisit: ref.watch(
                                isFirstVisitProvider(sessionId),
                              ),
                            ) ??
                            '',
                        lowConfidence: summary.isLowConfidence,
                      ),
              ),
              // Improvement no longer feeds the overall (scoring v4), so it
              // follows the weighted four as the trend.
              for (final SessionScore score in <SessionScore>[
                ...SessionScore.subScores,
                SessionScore.improvement,
              ])
                _SubScoreRow(
                  label: ScoreDisplay.label(score, strings),
                  value: summary.score(score),
                  lowConfidence: summary.isLowConfidence,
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
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.overall,
    required this.headline,
    required this.lowConfidence,
  });

  final double overall;
  final String headline;
  final bool lowConfidence;

  static const double _ringSize = 104;
  static const double _ringStroke = 9;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ScoreSummaryCard.inset,
        AppSpacing.xs,
        ScoreSummaryCard.inset,
        AppSpacing.lg + AppSpacing.xxs,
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
                  color: lowConfidence
                      ? palette.inkMuted
                      : RlScoreChip.tone(palette, overall),
                ),
                Text(
                  '${ScoreScale.shown(overall)}',
                  style: AppTypography.numeric(
                    size: 34,
                    color: lowConfidence ? palette.inkMuted : palette.ink,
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
                  headline,
                  style: context.typography.titleMedium?.copyWith(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    height: 1.15,
                  ),
                ),
                if (lowConfidence) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    context.strings.scoreLowConfidence,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ],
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
    required this.lowConfidence,
    required this.unavailable,
    required this.onTap,
  });

  final String label;
  final double? value;
  final bool lowConfidence;
  final String unavailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;

    return RlPressable(
      onPressed: onTap,
      highlight: palette.pressWash,
      highlightRadius: 0,
      semanticLabel: context.strings.scoreDrilldownOpen(
        label,
        v == null ? unavailable : '${ScoreScale.shown(v)}',
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: palette.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md,
            horizontal: ScoreSummaryCard.inset,
          ),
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
                            style: context.typography.titleMedium?.copyWith(
                              fontSize: 17,
                            ),
                          ),
                        ),
                        Text(
                          v == null ? '—' : '${ScoreScale.shown(v)}',
                          style: AppTypography.numeric(
                            size: 17,
                            color: lowConfidence
                                ? palette.inkMuted
                                : palette.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ScoreBar(value: v, thickness: 4, dimmed: lowConfidence),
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

/// A 0–10 figure as a filled bar, toned the way the score chip tones it.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({
    required this.value,
    required this.thickness,
    this.dimmed = false,
  });

  final double? value;
  final double thickness;

  /// Fills in grey instead of the score's tone.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    const BorderRadius corners = BorderRadius.all(
      Radius.circular(AppRadii.xs),
    );
    return ClipRRect(
      borderRadius: corners,
      child: SizedBox(
        height: thickness,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: palette.hairline)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: v == null
                        ? palette.hairline
                        : dimmed
                        ? palette.inkMuted
                        : RlScoreChip.tone(palette, v),
                    borderRadius: corners,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
