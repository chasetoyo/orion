import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_card.dart';

/// *"You had a 1:52.3 in you today — you drove 1:54.1."*
///
/// The single most motivating number the backend can produce, and the reason
/// it leads the summary. Only built when [StoredSessionSummary.theoreticalBest]
/// is non-null: most seeded layouts carry no segment geometry, and a
/// theoretical best invented from the best lap would just restate it in a
/// larger font.
class TheoreticalBestCard extends StatelessWidget {
  const TheoreticalBestCard({required this.summary, super.key});

  final StoredSessionSummary summary;

  /// Whether there is anything honest to draw. The gap is required as well as
  /// the two lap times — a theoretical best without a best lap to set it
  /// against is a number with nothing to say.
  static bool canRender(StoredSessionSummary summary) =>
      summary.theoreticalBest != null && summary.bestLap != null;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final LapTime theoretical = summary.theoreticalBest!;
    final LapTime actual = summary.bestLap!;
    final LapTime gap = summary.timeLeftOnTable!;

    return RlCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.summaryTheoreticalTitle(theoretical.shortLabel),
            style: context.typography.titleMedium?.copyWith(color: palette.ink),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            strings.summaryTheoreticalBody(
              actual.shortLabel,
              // A plain magnitude, not a signed delta: the sentence around it
              // already says which way the gap runs.
              (gap.milliseconds / 1000).toStringAsFixed(2),
            ),
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: strings.summaryTheoreticalLabel,
                  value: theoretical.shortLabel,
                  tone: palette.best,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: strings.summaryActualLabel,
                  value: actual.shortLabel,
                  tone: palette.ink,
                ),
              ),
            ],
          ),
          // Execution isolates "can you go quick" from "can you string it
          // together" — two drivers can be the same distance off their
          // theoretical for entirely different reasons, and only this one
          // separates them.
          if (summary.theoreticalBestMs case final int theoreticalMs)
            if (summary.bestLapMs case final int bestMs)
              if (bestMs > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Text(
                  strings.summaryExecution(
                    '${(theoreticalMs / bestMs * 100).round()}',
                  ),
                  style: context.typography.labelMedium?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.tone});

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(value, style: AppTypography.numeric(size: 22, color: tone)),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          label,
          style: context.typography.labelMedium?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}
