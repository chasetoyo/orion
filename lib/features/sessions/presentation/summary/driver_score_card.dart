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
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_message.dart';
import 'summary_card.dart';
import 'summary_loading.dart';
import 'summary_routes.dart';

/// The overall score, its headline, and the four scores it is made of in the
/// order they weigh.
class DriverScoreCard extends ConsumerWidget {
  const DriverScoreCard({
    required this.sessionId,
    required this.summary,
    this.awaitingSummary = false,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  /// Only the list's figures are here: the overall score, without the four it
  /// is made of. Those are left blank, not dashed, because a dash says there
  /// is no score.
  final bool awaitingSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? headline = ScoreMessage.headline(
      strings,
      summary,
      isFirstVisit: ref.watch(isFirstVisitProvider(sessionId)),
    );
    final double? overall = summary.scoreOverall;
    final bool dimmed = summary.isLowConfidence;

    return SummaryCard(
      title: strings.summaryDriverScore,
      route: () => SummaryRoutes.driverScore(sessionId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (overall == null)
            Text(
              ScoreDisplay.explainOrDefault(
                SessionScore.overall,
                summary.scoreReasons,
                strings,
              ),
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            )
          else
            Row(
              children: <Widget>[
                Text(
                  '${ScoreScale.shown(overall)}',
                  style: AppTypography.numeric(
                    size: 52,
                    color: dimmed ? palette.inkMuted : palette.ink,
                    weight: FontWeight.w800,
                  ).copyWith(letterSpacing: -2),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FadeInLate(
                        child: awaitingSummary
                            ? null
                            : Text(
                                headline ?? '',
                                style: context.typography.titleMedium?.copyWith(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  height: 1.25,
                                ),
                              ),
                      ),
                      if (dimmed) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          strings.scoreLowConfidence,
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
          const SizedBox(height: AppSpacing.sm),
          for (final SessionScore score in _shown)
            _ScoreBar(
              label: ScoreDisplay.label(score, strings),
              value: summary.score(score),
              dimmed: dimmed,
              awaited: awaitingSummary,
            ),
        ],
      ),
    );
  }

  /// A track with no sectors can never have an Execution score, so its row
  /// would be a dash on every visit.
  Iterable<SessionScore> get _shown => SessionScore.subScores.where(
    (SessionScore score) =>
        summary.score(score) != null ||
        summary.scoreReasons.reasonFor(score) != ScoreReason.noSegments,
  );
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({
    required this.label,
    required this.value,
    required this.dimmed,
    required this.awaited,
  });

  static const double _labelWidth = 88;
  static const double _figureWidth = 30;

  final String label;
  final double? value;
  final bool dimmed;
  final bool awaited;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double? v = value;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xs + AppSpacing.xxs / 2,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: scaler.scale(_labelWidth),
            child: Text(
              label,
              style: context.typography.bodyMedium?.copyWith(
                fontSize: 14,
                color: palette.inkMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _Bar(value: v, dimmed: dimmed),
          ),
          SizedBox(
            width: scaler.scale(_figureWidth) + AppSpacing.xs,
            child: Text(
              switch (v) {
                final double v => '${ScoreScale.shown(v)}',
                null => awaited ? '' : '—',
              },
              textAlign: TextAlign.end,
              style: AppTypography.numeric(
                size: 15,
                color: v == null || dimmed ? palette.inkMuted : palette.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.dimmed});

  static const double _thickness = 5;

  final double? value;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    const BorderRadius corners = BorderRadius.all(
      Radius.circular(_thickness / 2),
    );
    return Container(
      height: _thickness,
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(color: palette.hairline, borderRadius: corners),
      child: v == null
          ? null
          : FractionallySizedBox(
              widthFactor: (v / 10).clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dimmed
                      ? palette.inkMuted
                      : RlScoreChip.tone(palette, v),
                  borderRadius: corners,
                ),
              ),
            ),
    );
  }
}
