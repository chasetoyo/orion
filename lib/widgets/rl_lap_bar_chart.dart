import 'package:flutter/material.dart';

import '../core/localization/strings_context.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/units/lap_time.dart';
import '../core/units/measurement_labels.dart';
import '../l10n/generated/app_strings.dart';
import 'rl_pressable.dart';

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
  /// lap's, on the scale or in the bar. [RlLapBarChart] excludes it when
  /// choosing the fastest/slowest that set the scale (the same population
  /// `LapAnalysis.bestAndWorstLap` uses) and draws it as a bare number and
  /// time, no bar and no delta.
  final bool isOutLap;
}

/// Lap times as a splits table: number, time, a bar, then the delta against
/// the best lap — the layout a splits table already uses, with a bar standing
/// in for the usual pace column.
///
/// **A bar's length is its lap time divided by the slowest lap on the
/// chart** — a real proportion, not a value stretched to fill some other
/// range. A lap 10% slower than the worst lap on the chart draws a bar 10%
/// shorter, full stop; there is no axis to read off, the bars are the
/// comparison.
///
/// **The bar itself carries no colour** — it says how long a lap took, and a
/// wall of green-and-red bars would say something about it too, which is one
/// signal more than a bar's length can honestly carry. The colour convention
/// (green the lap to beat, red the one that cost the most time, dimmed for a
/// lap the classifier didn't call clean) lives on the time and its delta
/// instead.
///
/// **The out lap carries no bar.** It is a partial distance, not a raced lap
/// on the same footing as the rest, so a bar for it would be a comparison
/// that doesn't hold. It keeps its place in the table so the columns still
/// line up.
///
/// **The chart is one target, not a column of them.** A row is a bar and a
/// time, with nothing about it that says it can be pressed — a driver who
/// never tried would never learn the rows led anywhere. [onTap] puts a single
/// disclosure mark at the top right and makes the whole chart open the same
/// place, which is a promise the layout can actually keep.
class RlLapBarChart extends StatelessWidget {
  const RlLapBarChart({required this.bars, this.onTap, super.key});

  final List<RlLapBar> bars;

  /// Opens the fuller lap analysis. Null leaves the chart inert, and drops the
  /// disclosure mark with it.
  final VoidCallback? onTap;

  static const double _barHeight = 22;
  static const double _barRadius = 4;
  static const double _numberWidth = 40;
  static const double _timeWidth = 64;
  static const double _deltaWidth = 56;

  /// The gutter the disclosure mark sits in, reserved on every row so the
  /// delta column stays under its own heading rather than shifting left of it.
  static const double _disclosureWidth = 20;

  @override
  Widget build(BuildContext context) {
    // The scale is set by racing laps only — an out lap's time describes
    // whatever distance sat between pit exit and the start line, not a full
    // circuit, and letting it into the range would crowd every real lap into
    // a sliver at one end. Falls back to every bar if a session somehow has
    // nothing but out laps, so the chart still draws something.
    List<LapTime> durationsOf(bool Function(RlLapBar) include) => <LapTime>[
      for (final RlLapBar bar in bars)
        if (bar.duration != null && include(bar)) bar.duration!,
    ];
    List<LapTime> durations = durationsOf((RlLapBar bar) => !bar.isOutLap);
    if (durations.isEmpty) durations = durationsOf((_) => true);
    if (durations.isEmpty) return const SizedBox.shrink();

    int slowest = durations.first.milliseconds;
    LapTime? best;
    for (final RlLapBar bar in bars) {
      if (bar.isBest) best = bar.duration;
    }
    for (final LapTime d in durations.skip(1)) {
      if (d.milliseconds > slowest) slowest = d.milliseconds;
    }

    final AppStrings strings = context.strings;
    final Widget content = Column(
      children: <Widget>[
        _ColumnHeaders(strings: strings, showsDisclosure: onTap != null),
        const SizedBox(height: AppSpacing.xs),
        for (final RlLapBar bar in bars) ...<Widget>[
          _LapBarRow(
            label: bar.label,
            duration: bar.duration,
            fraction: !bar.isOutLap && bar.duration != null
                ? bar.duration!.milliseconds / slowest
                : null,
            delta: bar.isOutLap || bar.isBest
                ? null
                : _deltaOf(bar.duration, best),
            timeTone: _toneOf(context.palette, bar),
            reservesDisclosure: onTap != null,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );

    if (onTap == null) return content;
    // A wash behind the rows rather than a scrim over them: the scrim is
    // clipped to a rounded rect, and this chart's headings sit hard against
    // its own corners with no padding of their own to lose.
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      darkenOnPress: false,
      highlight: context.palette.ink.withValues(alpha: 0.05),
      highlightRadius: AppRadii.md,
      semanticLabel: strings.sessionSummaryLapsSection,
      child: content,
    );
  }

  static String? _deltaOf(LapTime? value, LapTime? reference) =>
      value == null || reference == null ? null : value.deltaLabel(reference);

  static Color _toneOf(AppPalette palette, RlLapBar bar) {
    if (bar.isBest) return palette.success;
    if (bar.isWorst) return palette.danger;
    if (!bar.isClean) return palette.inkFaint;
    return palette.ink;
  }
}

class _ColumnHeaders extends StatelessWidget {
  const _ColumnHeaders({required this.strings, required this.showsDisclosure});

  final AppStrings strings;
  final bool showsDisclosure;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = context.typography.labelSmall?.copyWith(
      color: context.palette.inkFaint,
    );

    return Row(
      children: <Widget>[
        SizedBox(
          width: RlLapBarChart._numberWidth,
          child: Text(
            strings.sessionSummaryLapColumnLap.toUpperCase(),
            style: style,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: RlLapBarChart._timeWidth,
          child: Text(
            strings.sessionSummaryLapColumnTime.toUpperCase(),
            style: style,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        const Expanded(child: SizedBox.shrink()),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: RlLapBarChart._deltaWidth,
          child: Text(
            strings.sessionSummaryLapColumnDelta.toUpperCase(),
            textAlign: TextAlign.right,
            style: style,
          ),
        ),
        if (showsDisclosure)
          SizedBox(
            width: RlLapBarChart._disclosureWidth,
            child: Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: context.palette.inkFaint,
              ),
            ),
          ),
      ],
    );
  }
}

class _LapBarRow extends StatelessWidget {
  const _LapBarRow({
    required this.label,
    required this.duration,
    required this.fraction,
    required this.delta,
    required this.timeTone,
    required this.reservesDisclosure,
  });

  final String label;
  final LapTime? duration;

  /// Null draws no bar — the out lap.
  final double? fraction;
  final String? delta;

  /// Colours the time and its delta only. Green, red, or dimmed says what
  /// happened; the bar itself only says how long, so it stays one colour.
  final Color timeTone;

  /// Keeps the header's disclosure gutter clear on this row too.
  final bool reservesDisclosure;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Row(
      children: <Widget>[
        SizedBox(
          width: RlLapBarChart._numberWidth,
          child: Text(
            label,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: context.typography.bodyMedium?.copyWith(color: palette.ink),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: RlLapBarChart._timeWidth,
          child: Text(
            duration?.shortLabel ?? '—',
            style: AppTypography.numeric(size: 15, color: timeTone),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: fraction == null
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraction!.clamp(0.0, 1.0),
                    child: Container(
                      height: RlLapBarChart._barHeight,
                      decoration: BoxDecoration(
                        color: palette.chartBar,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(RlLapBarChart._barRadius),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: RlLapBarChart._deltaWidth,
          child: Text(
            delta ?? '',
            textAlign: TextAlign.right,
            style: context.typography.labelMedium?.copyWith(
              color: timeTone == palette.danger || timeTone == palette.accent
                  ? timeTone
                  : palette.inkFaint,
            ),
          ),
        ),
        if (reservesDisclosure)
          const SizedBox(width: RlLapBarChart._disclosureWidth),
      ],
    );
  }
}
