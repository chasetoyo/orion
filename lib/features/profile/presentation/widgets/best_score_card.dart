import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_ring_gauge.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../sessions/presentation/session_summary_screen.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/driver_history.dart';
import '../score_history_screen.dart';
import 'profile_fact_row.dart';
import 'score_sparkline.dart';

/// The highest score and the average, each opening the sessions behind it.
class BestScoreCard extends StatelessWidget {
  const BestScoreCard({
    required this.history,
    required this.best,
    required this.config,
    super.key,
  });

  final DriverHistory history;
  final StoredSession best;

  /// The layout [best] was driven on, where the phone knows it.
  final StoredTrackConfig? config;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlGroup(
      children: <Widget>[
        _BestSession(session: best, config: config),
        ProfileFactRow(
          glyph: RlGlyphs.trend,
          label: strings.profileAverageScore,
          value: '${ScoreScale.shown(history.averageScore!)}',
          chart: ScoreSparkline(
            scores: <double>[
              for (final StoredSession session in history.scored)
                session.summary!.scoreOverall!,
            ],
          ),
          onTap: () => Navigator.of(context).push(ScoreHistoryScreen.route()),
        ),
      ],
    );
  }
}

class _BestSession extends StatelessWidget {
  const _BestSession({required this.session, required this.config});

  static const double _ringSize = 92;

  final StoredSession session;
  final StoredTrackConfig? config;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double score = session.summary!.scoreOverall!;
    final DateTime? started = session.startedAt;

    return RlPressable(
      onPressed: () =>
          Navigator.of(context).push(SessionSummaryScreen.route(session.id)),
      scale: 0.99,
      highlightRadius: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg + AppSpacing.xxs,
        ),
        child: Row(
          children: <Widget>[
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                RlRingGauge(
                  value: score / 10,
                  size: _ringSize,
                  strokeWidth: 8,
                  color: RlScoreChip.tone(palette, score),
                ),
                Text(
                  '${ScoreScale.shown(score)}',
                  style: AppTypography.numeric(
                    size: 30,
                    color: palette.ink,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    session.trackName ?? strings.sessionsUnknownTrack,
                    style: context.typography.titleMedium,
                  ),
                  if (started != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      DateFormatting.sessionDate(
                        started.toLocal(),
                        strings.localeName,
                      ),
                      style: context.typography.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (config != null &&
                !ProfileFactRow.isLargeText(context)) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              TrackLayoutMark(
                config: config,
                size: 60,
                height: 66,
                strokeWidth: 2.4,
                padding: AppSpacing.xs,
                color: palette.inkMuted,
              ),
            ],
            const SizedBox(width: AppSpacing.sm),
            const ProfileChevron(),
          ],
        ),
      ),
    );
  }
}
