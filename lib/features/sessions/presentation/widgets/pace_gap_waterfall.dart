import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';

/// One lap time on the shared axis.
@immutable
class PaceGapBar {
  const PaceGapBar({
    required this.label,
    required this.milliseconds,
    required this.tone,
    this.deltaLabel,
  });

  final String label;
  final int milliseconds;

  /// The bar's fill. Set by the caller rather than derived from length: these
  /// three bars mean different things — a benchmark, today's driving, and a
  /// lap assembled from segments — and the colour is what says which.
  final Color tone;

  /// The signed gap against the benchmark, drawn inside the bar. Null on the
  /// benchmark itself, which is the thing everything else is signed against.
  final String? deltaLabel;
}

/// Three lap times on one axis: the benchmark, today's best, and the lap the
/// segments say was already there.
///
/// **The axis is zeroed near the fastest bar, not at zero.** Three
/// ninety-second laps drawn from zero are three identical bars, and the whole
/// point of this chart is the couple of seconds between them.
///
/// The read separates two very different sessions at a glance: a best-today bar
/// longer than the benchmark is "I am slower than I was in May", where a
/// theoretical best well under today's is "I have a fast lap in me and haven't
/// strung it together" — and the second of those is the most motivating number
/// the summary carries, because it is recoverable this afternoon.
class PaceGapWaterfall extends StatelessWidget {
  const PaceGapWaterfall({required this.bars, this.footnote, super.key});

  final List<PaceGapBar> bars;

  /// The line under the chart — the gap between today's best and the
  /// theoretical one, when there is a theoretical one.
  final String? footnote;

  /// How much of the axis the spread between the bars is given.
  ///
  /// The *quickest* bar still fills three-quarters of the width, so the chart
  /// reads as three lap times rather than as a ranking of three unrelated
  /// quantities, and the quarter that is left is where the differences live.
  static const double _floorFraction = 0.75;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return const SizedBox.shrink();

    int fastest = bars.first.milliseconds;
    int slowest = bars.first.milliseconds;
    for (final PaceGapBar bar in bars) {
      if (bar.milliseconds < fastest) fastest = bar.milliseconds;
      if (bar.milliseconds > slowest) slowest = bar.milliseconds;
    }
    final int span = slowest - fastest;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final PaceGapBar bar in bars)
          _Bar(
            bar: bar,
            // **Longer is slower.** The bar is the lap time, so the slowest of
            // the three runs the full width and the quickest stops short of
            // it; drawing the quickest longest would make a personal best look
            // like the thing to beat.
            //
            // Every bar identical when they all match: a spread of zero has no
            // scale to draw against, and stretching one would invent a
            // difference.
            fraction: span == 0
                ? 1
                : _floorFraction +
                      (1 - _floorFraction) *
                          ((bar.milliseconds - fastest) / span),
          ),
        if (footnote case final String footnote) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            footnote,
            textAlign: TextAlign.end,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkFaint,
            ),
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.bar, required this.fraction});

  final PaceGapBar bar;
  final double fraction;

  static const double _height = 46;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            bar.label.toUpperCase(),
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: fraction.clamp(0.0, 1.0),
            child: Container(
              height: _height,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: bar.tone,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.sm),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    LapTime.fromMilliseconds(bar.milliseconds).shortLabel,
                    style: AppTypography.numeric(
                      size: 17,
                      color: palette.onTimer,
                    ),
                  ),
                  const Spacer(),
                  if (bar.deltaLabel case final String delta)
                    Text(
                      delta,
                      style: AppTypography.numeric(
                        size: 15,
                        color: palette.onTimer,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
