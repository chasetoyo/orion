import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/driver_history.dart';
import '../../../../services/database/stored_session.dart';
import '../../../history/application/history_providers.dart';
import '../../application/score_notes.dart';
import '../widgets/score_dot_chart.dart';
import 'drilldown_parts.dart';

/// Best lap session over session at this layout, against the reference Pace
/// is measured from, then the three laps that matter side by side.
class PaceDrilldown extends ConsumerWidget {
  const PaceDrilldown({
    required this.session,
    required this.summary,
    super.key,
  });

  final StoredSession session;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? configId = session.trackConfigId;
    // Every vehicle: absent and empty are different queries, and this screen
    // has no car to narrow to.
    final ApiProgress? progress = configId == null
        ? null
        : ref
              .watch(
                progressProvider((trackConfigId: configId, vehicleId: null)),
              )
              .valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (progress != null && !progress.isEmpty)
          _History(
            progress: progress,
            sessionId: session.id,
            referenceMs: summary.paceReferenceMs,
          ),
        _BestLaps(summary: summary, personalBestMs: progress?.personalBestMs),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History({
    required this.progress,
    required this.sessionId,
    required this.referenceMs,
  });

  final ApiProgress progress;
  final String sessionId;
  final int? referenceMs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<ApiProgressPoint> points = <ApiProgressPoint>[...progress.points]
      ..sort(_byDate);
    final int? best = progress.personalBestMs;
    final int here = points.indexWhere(
      (ApiProgressPoint p) => p.sessionId == sessionId,
    );

    String label(ApiProgressPoint p) => switch (p.sessionDate) {
      final DateTime date => DateFormatting.dayMonth(
        date.toLocal(),
        strings.localeName,
      ),
      null => '',
    };

    return DrilldownSection(
      title: strings.scorePaceChart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ScoreDotChart(
            header: strings.scorePaceChartHeader,
            initialIndex: here < 0 ? null : here,
            points: <ScoreDotPoint>[
              for (final ApiProgressPoint p in points)
                ScoreDotPoint(
                  milliseconds: p.bestLapMs,
                  // The all-time best is the time to beat, not a delta
                  // against one, so it is green like the summary's best lap.
                  color: p.bestLapMs == best ? palette.success : palette.ink,
                  label: label(p),
                ),
            ],
            referenceMs: referenceMs?.toDouble(),
            referenceLabel: switch (referenceMs) {
              final int ms => strings.scorePaceReferenceLine(
                LapTime.fromMilliseconds(ms).shortLabel,
              ),
              null => null,
            },
            startLabel: label(points.first),
            endLabel: points.length > 1 ? label(points.last) : '',
            legend: <ScoreDotLegend>[
              (color: palette.ink, label: strings.scoreLegendSession),
              (color: palette.success, label: strings.scoreLegendAllTimeBest),
            ],
            footnote: strings.scorePaceChartFootnote,
          ),
          if (points.length < 2) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              strings.scorePaceFirstVisit,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static int _byDate(ApiProgressPoint a, ApiProgressPoint b) {
    final DateTime? x = a.sessionDate;
    final DateTime? y = b.sessionDate;
    if (x == null || y == null) return 0;
    return x.compareTo(y);
  }
}

/// This session's best, the driver's all-time best and the reference, each
/// signed against the all-time best — the lap every one of them is chasing.
class _BestLaps extends StatelessWidget {
  const _BestLaps({required this.summary, required this.personalBestMs});

  final StoredSessionSummary summary;
  final int? personalBestMs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final int? best = summary.bestLapMs;
    final int? reference = summary.paceReferenceMs;
    final int? allTime = personalBestMs;

    String? against(int ms) => allTime == null || ms == allTime
        ? null
        : strings.scoreSignedSeconds(ScoreNotes.signedSeconds(ms - allTime));

    String time(int ms) => LapTime.fromMilliseconds(ms).shortLabel;

    final List<Widget> rows = <Widget>[
      if (best != null)
        DrilldownFigureRow(
          label: strings.scorePaceThisSession,
          aside: against(best),
          value: time(best),
        ),
      if (allTime != null)
        DrilldownFigureRow(
          label: strings.scorePaceAllTimeBest,
          value: time(allTime),
        ),
      if (reference != null && reference != allTime)
        DrilldownFigureRow(
          label: strings.scorePaceTrackReference,
          aside: against(reference),
          value: time(reference),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    return DrilldownSection(
      title: strings.scorePaceBestLaps,
      child: Column(children: rows),
    );
  }
}
