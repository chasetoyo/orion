import 'package:flutter/material.dart';

import '../core/localization/strings_context.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/units/lap_time.dart';
import '../core/units/measurement_labels.dart';

/// One row: a lap's number, its time, and how it should read against the
/// rest.
@immutable
class RlLapBar {
  const RlLapBar({
    required this.lapNumber,
    required this.label,
    this.duration,
    this.isBest = false,
    this.isWorst = false,
    this.isClean = true,
    this.isOutLap = false,
  });

  final int lapNumber;

  /// What sits in the number column — usually the lap number, `OUT` for lap
  /// zero.
  final String label;

  /// Null draws no bar at all, for a lap still running when the session
  /// ended.
  final LapTime? duration;
  final bool isBest;
  final bool isWorst;
  final bool isClean;

  /// An out lap covers whatever distance sat between pit exit and the start
  /// line, not a full circuit — its time has no business next to a racing
  /// lap's. It still draws a bar, but [RlLapBarChart] excludes it when
  /// choosing the fastest/slowest that set the scale, the same population
  /// `LapAnalysis.bestAndWorstLap` uses.
  final bool isOutLap;
}

/// Lap times as a splits list: number and time on the left, a bar reading
/// rightward on the right — the layout every runner already knows from a
/// splits table, turned sideways so a lap is a row instead of a column.
///
/// **A bar's length is the lap itself, not a lap out of some maximum.** The
/// fastest lap draws full width; every other bar is shorter in direct
/// proportion to how much slower it was. There is no axis to read off — the
/// bars are the comparison.
///
/// **Colour is the same convention as the rest of the summary:** green is the
/// lap to beat, red is the one that cost the most time, and a lap the
/// classifier didn't call clean is dimmed rather than either.
class RlLapBarChart extends StatelessWidget {
  const RlLapBarChart({
    required this.bars,
    this.optimalLap,
    this.onTapLap,
    super.key,
  });

  final List<RlLapBar> bars;

  /// A driver's fastest theoretical lap, shown as one more row in accent —
  /// not a lap that was driven, so it never wins best or loses worst.
  final LapTime? optimalLap;

  final ValueChanged<int>? onTapLap;

  static const double _barHeight = 22;
  static const double _numberWidth = 28;
  static const double _timeWidth = 64;

  @override
  Widget build(BuildContext context) {
    // The scale is set by racing laps only — an out lap's time describes
    // whatever distance sat between pit exit and the start line, not a full
    // circuit, and letting it into the range would crowd every real lap into
    // a sliver at one end. It still draws its own bar, just clamped against a
    // scale it had no say in setting. Falls back to every bar if a session
    // somehow has nothing but out laps, so the chart still draws something.
    List<LapTime> durationsOf(bool Function(RlLapBar) include) => <LapTime>[
      for (final RlLapBar bar in bars)
        if (bar.duration != null && include(bar)) bar.duration!,
    ];
    List<LapTime> durations = durationsOf((RlLapBar bar) => !bar.isOutLap);
    if (durations.isEmpty) durations = durationsOf((_) => true);
    if (durations.isEmpty) return const SizedBox.shrink();

    int fastest = durations.first.milliseconds;
    int slowest = durations.first.milliseconds;
    for (final LapTime d in durations.skip(1)) {
      if (d.milliseconds < fastest) fastest = d.milliseconds;
      if (d.milliseconds > slowest) slowest = d.milliseconds;
    }
    if (optimalLap != null && optimalLap!.milliseconds < fastest) {
      fastest = optimalLap!.milliseconds;
    }
    final int span = (slowest - fastest).clamp(1, 1 << 30);

    return Column(
      children: <Widget>[
        for (final RlLapBar bar in bars) ...<Widget>[
          _LapBarRow(
            label: bar.label,
            duration: bar.duration,
            fraction: bar.duration == null
                ? 0
                : _fractionOf(bar.duration!.milliseconds, fastest, span),
            tone: _toneOf(context.palette, bar),
            onTap: onTapLap == null ? null : () => onTapLap!(bar.lapNumber),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (optimalLap != null)
          _LapBarRow(
            label: context.strings.sessionSummaryOptimalLap,
            labelWidth: null,
            duration: optimalLap,
            fraction: _fractionOf(optimalLap!.milliseconds, fastest, span),
            tone: context.palette.accent,
            italic: true,
          ),
      ],
    );
  }

  /// Full width for the fastest lap on the chart, shrinking linearly with
  /// every extra second — floored so the slowest lap is still a visible bar
  /// rather than a sliver.
  static double _fractionOf(int ms, int fastest, int span) {
    const double floor = 0.12;
    final double raw = 1 - (ms - fastest) / span;
    return floor + raw.clamp(0.0, 1.0) * (1 - floor);
  }

  static Color _toneOf(AppPalette palette, RlLapBar bar) {
    if (bar.isBest) return palette.success;
    if (bar.isWorst) return palette.danger;
    if (!bar.isClean) return palette.inkFaint;
    return palette.ink;
  }
}

class _LapBarRow extends StatelessWidget {
  const _LapBarRow({
    required this.label,
    required this.duration,
    required this.fraction,
    required this.tone,
    this.labelWidth = RlLapBarChart._numberWidth,
    this.italic = false,
    this.onTap,
  });

  final String label;
  final double? labelWidth;
  final LapTime? duration;
  final double fraction;
  final Color tone;
  final bool italic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextStyle? numberStyle = context.typography.bodyMedium?.copyWith(
      color: tone,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    );

    final Widget content = Row(
      children: <Widget>[
        SizedBox(
          width: labelWidth,
          child: Text(label, style: numberStyle),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: RlLapBarChart._timeWidth,
          child: Text(
            duration?.label ?? '—',
            style: AppTypography.numeric(size: 15, color: tone),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              child: Container(
                height: RlLapBarChart._barHeight,
                decoration: BoxDecoration(
                  color: tone,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(RlLapBarChart._barHeight / 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    if (onTap == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}
