import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/driver_history.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_lap_strip.dart';
import '../../../history/application/history_providers.dart';
import '../../../history/presentation/progress_screen.dart';
import '../../../history/presentation/widgets/progress_chart.dart';
import '../../application/score_drilldown.dart';
import '../../application/sessions_providers.dart';
import '../widgets/score_drilldown_view.dart';
import 'drilldown_common.dart';

/// Whether the driver got quicker across the session, with the fitted line
/// drawn over their own laps.
///
/// **The one score a slow beginner can max out, and that is why it exists.**
/// Every other sub-score rewards a driver for already being good; a first-time
/// track-day driver who takes two seconds off their lap over an afternoon has
/// done exactly the thing the app is for. This screen leads with that rather
/// than with a caveat.
class ImprovementDrilldown extends ConsumerWidget {
  const ImprovementDrilldown({
    required this.sessionId,
    required this.summary,
    this.trackConfigId,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  /// Null when the session was never matched to a layout, in which case there
  /// is no history to place it in and the third block is left off.
  final String? trackConfigId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    if (DrilldownEmptyState.covers(ScoreDrilldown.improvement, summary)) {
      return DrilldownEmptyState(
        drilldown: ScoreDrilldown.improvement,
        summary: summary,
      );
    }

    final double score = summary.scoreImprovement!;
    final List<StoredLap> laps =
        ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
        const <StoredLap>[];
    final List<StoredLap> clean = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.quality.isClean && lap.durationMs != null) lap,
    ]..sort((StoredLap a, StoredLap b) => a.lapNumber.compareTo(b.lapNumber));

    return ScoreDrilldownView(
      drilldown: ScoreDrilldown.improvement,
      headline: DrilldownFormat.score(score),
      subtitle: _subtitle(strings),
      blocks: <Widget>[
        if (summary.improvementTrend == null)
          DrilldownComponentMissing(message: strings.improvementTrendMissing),
        _TrendStrip(laps: laps, summary: summary),
        if (clean.length >= 2) _StartToEnd(clean: clean),
        if (trackConfigId case final String configId)
          _AcrossSessions(trackConfigId: configId),
      ],
    );
  }

  /// The slope and the total gain, both in units a driver thinks in.
  ///
  /// **The two run in opposite directions and are never formatted by one
  /// helper.** A negative slope means quicker laps; a positive gain percentage
  /// means a quicker session. Rendering either as a bare signed number would
  /// leave the reader to work out which convention they were looking at.
  String? _subtitle(AppStrings strings) {
    final double? slope = summary.improvementSlopeMsPerLap;
    final double? gain = summary.improvementGainPct;
    final List<String> parts = <String>[
      if (slope case final double slope) _slopeSentence(slope, strings),
      if (gain case final double gain) _gainSentence(gain, strings),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _slopeSentence(double slopeMsPerLap, AppStrings strings) {
    // Under ten milliseconds a lap is a flat session, not a trend: over a
    // ten-lap run that is a tenth of a second, which no driver drove on
    // purpose.
    if (slopeMsPerLap.abs() < 10) return strings.improvementFlat;
    final String delta = DrilldownFormat.seconds(slopeMsPerLap.round());
    return slopeMsPerLap < 0
        ? strings.improvementPerLapFaster(delta)
        : strings.improvementPerLapSlower(delta);
  }

  static String _gainSentence(double gainPct, AppStrings strings) {
    final String percent = gainPct.abs().toStringAsFixed(1);
    return gainPct >= 0
        ? strings.improvementGainFaster(percent)
        : strings.improvementGainSlower(percent);
  }
}

/// The same dot strip Consistency draws, with the server's fitted line on it.
class _TrendStrip extends StatelessWidget {
  const _TrendStrip({required this.laps, required this.summary});

  final List<StoredLap> laps;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<StoredLap> closed = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.durationMs != null) lap,
    ];
    if (closed.isEmpty) return const SizedBox.shrink();

    StoredLap? best;
    for (final StoredLap lap in closed) {
      if (!lap.quality.isClean) continue;
      if (best == null || lap.durationMs! < best.durationMs!) best = lap;
    }

    return DrilldownBlock(
      header: strings.improvementTrendSection,
      child: RlLapStrip(
        lapLabel: strings.sessionSummaryLapNumber,
        excludedLabel: strings.chartLapExcluded,
        xAxisLabel: strings.chartAxisLap,
        yAxisLabel: strings.chartAxisLapTime,
        points: <RlLapStripPoint>[
          for (final StoredLap lap in closed)
            RlLapStripPoint(
              lapNumber: lap.lapNumber,
              durationMs: lap.durationMs!,
              isClean: lap.quality.isClean,
              isBest: lap.id == best?.id,
            ),
        ],
        // Straight from the two fields the score was computed from. **Nothing
        // here fits a regression**: a client-side fit is a second
        // implementation, free to disagree with the number printed above the
        // line it draws.
        trend: switch (summary.improvementTrend) {
          final ({double slopeMsPerLap, double interceptMs}) trend =>
            RlLapStripTrend(
              slopeMsPerLap: trend.slopeMsPerLap,
              interceptMs: trend.interceptMs,
              label: trend.slopeMsPerLap.abs() < 10
                  ? null
                  : strings.improvementTrendLabel(
                      DrilldownFormat.signedSeconds(
                        trend.slopeMsPerLap.round(),
                      ),
                    ),
            ),
          null => null,
        },
      ),
    );
  }
}

/// First three laps against last three: the sentence a driver repeats in the
/// paddock.
///
/// Computed here rather than fetched, and that is not a re-derivation of the
/// score — the slope above it is the server's, and this is a different, blunter
/// statement that happens to be easier to read than any slope.
class _StartToEnd extends StatelessWidget {
  const _StartToEnd({required this.clean});

  final List<StoredLap> clean;

  static const int _window = 3;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // Half the run each way when there are fewer than six clean laps, so the
    // two windows never overlap and quote one lap on both sides of an
    // improvement it cannot have made against itself.
    final int window = clean.length < _window * 2 ? clean.length ~/ 2 : _window;
    if (window == 0) return const SizedBox.shrink();

    final LapTime opening = _mean(clean.take(window));
    final LapTime closing = _mean(clean.skip(clean.length - window));

    return DrilldownBlock(
      header: strings.improvementStartToEndSection,
      child: RlCard(
        child: Row(
          children: <Widget>[
            Expanded(
              child: _Reading(
                label: strings.improvementOpeningLaps,
                value: opening.shortLabel,
                tone: palette.inkMuted,
              ),
            ),
            Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: palette.inkFaint,
            ),
            Expanded(
              child: _Reading(
                label: strings.improvementClosingLaps,
                value: closing.shortLabel,
                tone: closing.milliseconds <= opening.milliseconds
                    ? palette.success
                    : palette.danger,
                align: CrossAxisAlignment.end,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static LapTime _mean(Iterable<StoredLap> laps) {
    int total = 0;
    int count = 0;
    for (final StoredLap lap in laps) {
      total += lap.durationMs!;
      count++;
    }
    return LapTime.fromMilliseconds(count == 0 ? 0 : total ~/ count);
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.label,
    required this.value,
    required this.tone,
    this.align = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final Color tone;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: align,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(value, style: AppTypography.numeric(size: 22, color: tone)),
      ],
    );
  }
}

/// This session's place in the driver's history at the same layout.
///
/// A within-session 5.0 sitting on top of a six-session downward trend is a
/// completely different story from a 5.0 in isolation, and this is the block
/// where the app earns its retention — a single-session file browser
/// structurally cannot draw it.
class _AcrossSessions extends ConsumerWidget {
  const _AcrossSessions({required this.trackConfigId});

  final String trackConfigId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    // Every vehicle: omitting the parameter and sending it empty are different
    // queries, and this screen has no vehicle to narrow to.
    final ApiProgress? progress = ref
        .watch(
          progressProvider((trackConfigId: trackConfigId, vehicleId: null)),
        )
        .valueOrNull;

    if (progress == null || progress.isEmpty) return const SizedBox.shrink();

    return DrilldownBlock(
      header: strings.improvementAcrossSessions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // What the chart is, before the chart. The header names the block;
          // it does not say that a point is a session or which end is now,
          // and a driver who has to work that out from the shape reads it
          // wrong.
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              strings.improvementAcrossSessionsCaption,
              style: context.typography.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
          // One session is a data point, not a direction — the dot is drawn
          // and no trend is claimed over it.
          if (!progress.hasTrend)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                strings.improvementFirstVisit,
                style: context.typography.bodyMedium?.copyWith(
                  color: context.palette.inkMuted,
                ),
              ),
            ),
          ProgressChart(progress: progress, height: 140),
          DrilldownLink(
            label: strings.improvementAcrossSessions,
            onTap: () => Navigator.of(context).push(
              ProgressScreen.route(
                trackConfigId: trackConfigId,
                vehicleId: null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
