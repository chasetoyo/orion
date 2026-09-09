import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/units/lap_time.dart';
import '../core/units/measurement_labels.dart';

/// One lap on the strip.
@immutable
class RlLapStripPoint {
  const RlLapStripPoint({
    required this.lapNumber,
    required this.durationMs,
    this.isClean = true,
    this.isBest = false,
  });

  final int lapNumber;
  final int durationMs;

  /// Whether the lap counted toward the score. An excluded lap is drawn grey
  /// **at its real time**, never hidden: a strip that silently drops three laps
  /// makes the classifier look arbitrary and invites "why does it say 9 laps
  /// when I did 12".
  final bool isClean;

  /// The quickest clean lap. Green, following the summary's lap list — there
  /// the row is the time to beat rather than a delta against one.
  final bool isBest;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RlLapStripPoint &&
          other.lapNumber == lapNumber &&
          other.durationMs == durationMs &&
          other.isClean == isClean &&
          other.isBest == isBest;

  @override
  int get hashCode => Object.hash(lapNumber, durationMs, isClean, isBest);
}

/// A straight line through the strip, in the strip's own units.
///
/// **Supplied, never fitted here.** The only line this widget draws is one the
/// caller was handed by whatever computed the number printed above the chart,
/// so the picture and that number cannot disagree. A regression run in here
/// would be a second implementation free to draw a different story.
///
/// It carries no label of its own. The slope is already stated in words above
/// the chart — "0.51s quicker each lap" — and repeating it on the line was one
/// figure too many on a plot whose whole job is to show the dots.
@immutable
class RlLapStripTrend {
  const RlLapStripTrend({
    required this.slopeMsPerLap,
    required this.interceptMs,
  });

  final double slopeMsPerLap;
  final double interceptMs;

  double msAt(int lapNumber) => interceptMs + slopeMsPerLap * lapNumber;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RlLapStripTrend &&
          other.slopeMsPerLap == slopeMsPerLap &&
          other.interceptMs == interceptMs;

  @override
  int get hashCode => Object.hash(slopeMsPerLap, interceptMs);
}

/// Every lap as a dot: lap number across, lap time up.
///
/// The chart Consistency and Improvement both open on, because it *is* the
/// measurement in both cases — the scatter is the spread the one score came
/// from, and the same scatter under a fitted line is the trend the other came
/// from. A driver reads their own laps in about two seconds, which is more
/// than a bare "7.1" ever achieves.
///
/// **The y axis runs the way a clock does: the quickest lap is at the origin
/// and a slower one sits higher.** A session that got quicker therefore draws
/// as a line falling toward the bottom of the plot, which is the opposite of
/// the "up is better" reflex — the fitted line is dashed and the slope is
/// stated in words above the chart so the direction is never read off the
/// shape alone. `ProgressChart` still puts its quickest lap at the top.
///
/// The axis is framed on the laps themselves rather than zeroed: three
/// ninety-second laps on a zero-based axis are three identical dots.
///
/// **One lap is always selected**, marked by a line down the plot and read out
/// in full above it. A dot on a chart this dense is a position, not a time —
/// the readout is where the driver gets the figure, and dragging across the
/// strip walks it lap by lap. The resting selection is the last lap driven
/// rather than nothing, so the readout never starts blank and then shoves the
/// chart down the screen on first touch.
class RlLapStrip extends StatefulWidget {
  const RlLapStrip({
    required this.points,
    this.medianMs,
    this.bandMs,
    this.bandLabel,
    this.trend,
    this.onTapLap,
    this.lapLabel,
    this.excludedLabel,
    this.xAxisLabel,
    this.yAxisLabel,
    this.height = 180,
    super.key,
  });

  final List<RlLapStripPoint> points;

  /// The centre line, and the ± band shaded around it. Drawn only together:
  /// a band with no line has no centre to be a band around.
  final int? medianMs;
  final int? bandMs;

  /// Names the band above it — "median ±0.42s".
  final String? bandLabel;

  final RlLapStripTrend? trend;

  /// Called with a tapped lap's number. Excluded laps are tappable too — the
  /// reason a lap was excluded is the most useful thing the strip can offer
  /// about it.
  final void Function(int lapNumber)? onTapLap;

  /// Names the selected lap in the readout — "Lap 7". Supplied rather than
  /// built here, like [bandLabel] and [RlLapStripTrend.label], so the strip
  /// carries no copy of its own.
  final String Function(int lapNumber)? lapLabel;

  /// Tags the readout when the selected lap was left out of the score. The
  /// dot already says so in its shape, but the readout is a number and a
  /// number that didn't count has to say so in words.
  final String? excludedLabel;

  /// What the two axes measure. Both optional: a chart in a context that has
  /// already said it is drawing lap times doesn't need to repeat itself.
  final String? xAxisLabel;
  final String? yAxisLabel;

  final double height;

  @override
  State<RlLapStrip> createState() => _RlLapStripState();
}

class _RlLapStripState extends State<RlLapStrip> {
  /// Null until the driver picks one, and then held across rebuilds. Resolved
  /// through [_selected] rather than seeded in `initState`, so a strip whose
  /// laps arrive late — or whose selected lap is no longer in the list — falls
  /// back to the last lap instead of pointing at nothing.
  int? _selectedLap;

  /// How close a tap has to land to count as hitting a dot.
  static const double _touchSlop = 22;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    if (widget.points.isEmpty) return SizedBox(height: widget.height);

    final _StripGeometry geometry = _StripGeometry.of(
      points: widget.points,
      medianMs: widget.medianMs,
      bandMs: widget.bandMs,
      trend: widget.trend,
    );
    final RlLapStripPoint selected = _selected(geometry);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Readout(
          axisLabel: widget.yAxisLabel,
          lapLabel: widget.lapLabel?.call(selected.lapNumber),
          value: LapTime.fromMilliseconds(selected.durationMs).shortLabel,
          note: selected.isClean ? null : widget.excludedLabel,
        ),
        if (widget.bandLabel case final String label)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              label.toUpperCase(),
              style: context.typography.labelSmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Size size = Size(constraints.maxWidth, widget.height);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                // A drag scrubs and a tap picks, both snapping to the nearest
                // lap by x alone: asking a thumb to land within a dot's radius
                // on a chart this dense would make most of the strip
                // unreachable.
                onHorizontalDragStart: (DragStartDetails details) =>
                    _selectAt(details.localPosition, size, geometry, selected),
                onHorizontalDragUpdate: (DragUpdateDetails details) =>
                    _selectAt(details.localPosition, size, geometry, selected),
                onTapDown: (TapDownDetails details) =>
                    _selectAt(details.localPosition, size, geometry, selected),
                onTapUp: widget.onTapLap == null
                    ? null
                    : (TapUpDetails details) {
                        final int? lap = geometry.lapNear(
                          details.localPosition,
                          size,
                          _touchSlop,
                        );
                        if (lap != null) widget.onTapLap!(lap);
                      },
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _LapStripPainter(
                    geometry: geometry,
                    selectedLap: selected.lapNumber,
                    dotColor: palette.chartBar,
                    bestColor: palette.success,
                    excludedColor: palette.inkFaint,
                    bandColor: palette.chartBar.withValues(alpha: 0.20),
                    medianColor: palette.chartBar,
                    trendColor: palette.chartBar,
                    axisColor: palette.hairline,
                    cursorColor: palette.accent,
                    labelStyle: AppTypography.numeric(
                      size: 11,
                      color: palette.inkFaint,
                    ),
                    textDirection: Directionality.of(context),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // Inset to the plot, so the first lap's number sits under the first
        // lap rather than under the time labels in the gutter.
        Padding(
          padding: const EdgeInsets.only(left: _StripGeometry.leftInset),
          child: Row(
            children: <Widget>[
              Text(
                '${geometry.firstLap}',
                style: AppTypography.numeric(size: 11, color: palette.inkFaint),
              ),
              Expanded(
                child: Text(
                  widget.xAxisLabel?.toUpperCase() ?? '',
                  textAlign: TextAlign.center,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ),
              Text(
                '${geometry.lastLap}',
                style: AppTypography.numeric(size: 11, color: palette.inkFaint),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The selected lap, or the last one driven when nothing has been picked.
  RlLapStripPoint _selected(_StripGeometry geometry) {
    RlLapStripPoint last = geometry.points.first;
    for (final RlLapStripPoint point in geometry.points) {
      if (point.lapNumber == _selectedLap) return point;
      if (point.lapNumber > last.lapNumber) last = point;
    }
    return last;
  }

  void _selectAt(
    Offset local,
    Size size,
    _StripGeometry geometry,
    RlLapStripPoint current,
  ) {
    final int lap = geometry.lapNearestX(local.dx, size);
    if (lap == current.lapNumber) return;
    AppHaptics.selection();
    setState(() => _selectedLap = lap);
  }
}

/// The selected lap in words and figures, above the chart it belongs to.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.axisLabel,
    required this.lapLabel,
    required this.value,
    required this.note,
  });

  final String? axisLabel;
  final String? lapLabel;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextStyle? caption = context.typography.labelSmall?.copyWith(
      color: palette.inkFaint,
    );

    return Padding(
      // Enough air under the block's own header that the axis label reads as
      // part of the chart rather than as a second title under the first.
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          // Expanded, not Flexible: a loose fit hands back the width its text
          // didn't use, and a Row packs that slack at the end — which lifts
          // the figure off the right edge it is supposed to be aligned to.
          if (axisLabel case final String label)
            Expanded(
              child: Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                style: caption,
              ),
            )
          else
            const Spacer(),
          if (lapLabel case final String label) ...<Widget>[
            Text(label, style: caption),
            const SizedBox(width: AppSpacing.sm),
          ],
          if (note case final String note) ...<Widget>[
            Text(note.toUpperCase(), style: caption),
            const SizedBox(width: AppSpacing.sm),
          ],
          // Last in the row, so the figure sits against the right edge and
          // stays in one place as the laps either side of it change width.
          Text(
            value,
            style: AppTypography.numeric(size: 15, color: palette.ink),
          ),
        ],
      ),
    );
  }
}

/// The strip's two ranges, resolved once so the painter and the hit test agree
/// on where every dot is.
@immutable
class _StripGeometry {
  const _StripGeometry({
    required this.points,
    required this.firstLap,
    required this.lastLap,
    required this.minMs,
    required this.maxMs,
    required this.medianMs,
    required this.bandMs,
    required this.trend,
  });

  factory _StripGeometry.of({
    required List<RlLapStripPoint> points,
    required int? medianMs,
    required int? bandMs,
    required RlLapStripTrend? trend,
  }) {
    int firstLap = points.first.lapNumber;
    int lastLap = points.first.lapNumber;
    for (final RlLapStripPoint point in points) {
      if (point.lapNumber < firstLap) firstLap = point.lapNumber;
      if (point.lapNumber > lastLap) lastLap = point.lapNumber;
    }

    // **The time axis is framed on the clean laps alone.** Almost every
    // session opens with an out-lap fifteen seconds off the pace, and letting
    // it set the range squeezes every clean lap into one indistinguishable
    // line at the top — the same mistake as a zero-based axis, arriving by a
    // different door, on the one chart in the set whose whole job is to show
    // a spread of a few tenths.
    //
    // Excluded laps are still drawn, still at their own height where they fall
    // inside the frame, and pinned to the edge with a caret where they do not.
    // Nothing is hidden and nothing is placed at a time it was not driven.
    final List<RlLapStripPoint> framing = <RlLapStripPoint>[
      for (final RlLapStripPoint point in points)
        if (point.isClean) point,
    ];
    final List<RlLapStripPoint> scale = framing.isEmpty ? points : framing;

    int minMs = scale.first.durationMs;
    int maxMs = scale.first.durationMs;
    for (final RlLapStripPoint point in scale) {
      if (point.durationMs < minMs) minMs = point.durationMs;
      if (point.durationMs > maxMs) maxMs = point.durationMs;
    }

    // The band and the trend line have to fit inside the axis too, or the
    // shading a score is being explained by runs off the top of its own chart.
    if (medianMs != null && bandMs != null) {
      minMs = minMs < medianMs - bandMs ? minMs : medianMs - bandMs;
      maxMs = maxMs > medianMs + bandMs ? maxMs : medianMs + bandMs;
    }
    if (trend != null) {
      for (final int lap in <int>[firstLap, lastLap]) {
        final double at = trend.msAt(lap);
        if (at < minMs) minMs = at.floor();
        if (at > maxMs) maxMs = at.ceil();
      }
    }

    // A session whose laps all landed on the same millisecond would otherwise
    // divide by a zero span. Widened rather than special-cased, so the dots
    // land on a line through the middle instead of at an undefined height.
    if (maxMs == minMs) {
      minMs -= 500;
      maxMs += 500;
    }

    return _StripGeometry(
      points: points,
      firstLap: firstLap,
      lastLap: lastLap,
      minMs: minMs,
      maxMs: maxMs,
      medianMs: medianMs,
      bandMs: bandMs,
      trend: trend,
    );
  }

  final List<RlLapStripPoint> points;
  final int firstLap;
  final int lastLap;
  final int minMs;
  final int maxMs;
  final int? medianMs;
  final int? bandMs;
  final RlLapStripTrend? trend;

  /// Room for the time labels down the left, and for a dot's radius at every
  /// edge so nothing is clipped in half.
  ///
  /// Wide enough for a full `1:28.41` at the smallest supported width: the
  /// labels are painted right-aligned against this edge, so an inset sized for
  /// a sector time would clip the leading digit off every lap over a minute.
  static const double leftInset = 56;
  static const double _edgeInset = 10;

  double dx(num lapNumber, Size size) {
    final double span = (lastLap - firstLap).toDouble();
    final double usable = size.width - leftInset - _edgeInset;
    if (span <= 0) return leftInset + usable / 2;
    return leftInset + ((lapNumber - firstLap) / span) * usable;
  }

  /// The quickest time in the frame is the origin, at the foot of the axis.
  ///
  /// Clamped to the plot area, so a lap outside the frame lands on the edge
  /// nearest it rather than off the canvas. See [isOffScale], which is what
  /// keeps that from reading as a time the lap actually ran.
  double dy(num ms, Size size) {
    final double span = (maxMs - minMs).toDouble();
    final double usable = size.height - _edgeInset * 2;
    final double fraction = ((ms - minMs) / span).clamp(0.0, 1.0);
    return size.height - _edgeInset - fraction * usable;
  }

  /// Whether this lap fell outside the frame and is being drawn on its edge.
  /// Only ever true of an excluded lap — the frame is built around the clean
  /// ones.
  bool isOffScale(RlLapStripPoint point) =>
      point.durationMs < minMs || point.durationMs > maxMs;

  Offset offsetOf(RlLapStripPoint point, Size size) =>
      Offset(dx(point.lapNumber, size), dy(point.durationMs, size));

  /// The lap nearest [x] horizontally, whatever its height. What a scrub
  /// snaps to: a driver dragging along the strip is picking a position on the
  /// lap axis, and making them track the dot's height as well would make the
  /// slowest laps in a session the hardest ones to read.
  int lapNearestX(double x, Size size) {
    int nearest = points.first.lapNumber;
    double best = double.infinity;
    for (final RlLapStripPoint point in points) {
      final double distance = (dx(point.lapNumber, size) - x).abs();
      if (distance < best) {
        best = distance;
        nearest = point.lapNumber;
      }
    }
    return nearest;
  }

  /// The lap whose dot is nearest [local], or null when the tap missed
  /// everything by more than [slop].
  int? lapNear(Offset local, Size size, double slop) {
    int? nearest;
    double best = slop;
    for (final RlLapStripPoint point in points) {
      final double distance = (offsetOf(point, size) - local).distance;
      if (distance <= best) {
        best = distance;
        nearest = point.lapNumber;
      }
    }
    return nearest;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _StripGeometry &&
          other.firstLap == firstLap &&
          other.lastLap == lastLap &&
          other.minMs == minMs &&
          other.maxMs == maxMs &&
          other.medianMs == medianMs &&
          other.bandMs == bandMs &&
          other.trend == trend &&
          listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(
    firstLap,
    lastLap,
    minMs,
    maxMs,
    medianMs,
    bandMs,
    trend,
    Object.hashAll(points),
  );
}

class _LapStripPainter extends CustomPainter {
  const _LapStripPainter({
    required this.geometry,
    required this.selectedLap,
    required this.dotColor,
    required this.bestColor,
    required this.excludedColor,
    required this.bandColor,
    required this.medianColor,
    required this.trendColor,
    required this.axisColor,
    required this.cursorColor,
    required this.labelStyle,
    required this.textDirection,
  });

  final _StripGeometry geometry;
  final int selectedLap;
  final Color dotColor;
  final Color bestColor;
  final Color excludedColor;
  final Color bandColor;
  final Color medianColor;
  final Color trendColor;
  final Color axisColor;
  final Color cursorColor;
  final TextStyle labelStyle;
  final TextDirection textDirection;

  static const double _dotRadius = 5;
  static const double _dash = 6;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final int? median = geometry.medianMs;
    final int? band = geometry.bandMs;

    if (median != null && band != null) {
      canvas
        ..drawRect(
          // The slower edge of the band is the top one: the axis has its
          // quickest time at the origin.
          Rect.fromLTRB(
            _StripGeometry.leftInset,
            geometry.dy(median + band, size),
            size.width,
            geometry.dy(median - band, size),
          ),
          Paint()..color = bandColor,
        )
        ..drawLine(
          Offset(_StripGeometry.leftInset, geometry.dy(median, size)),
          Offset(size.width, geometry.dy(median, size)),
          Paint()
            ..color = medianColor
            ..strokeWidth = 1,
        );
    }

    // The cursor goes under everything it points at: a line over the dot it
    // selects would hide the one lap the driver is reading.
    final double cursorX = geometry.dx(selectedLap, size);
    canvas.drawLine(
      Offset(cursorX, 0),
      Offset(cursorX, size.height),
      Paint()
        ..color = cursorColor.withValues(alpha: 0.55)
        ..strokeWidth = 1.5,
    );

    // The two ends of the visible range, labelled where they actually sit.
    _text(
      canvas,
      LapTime.fromMilliseconds(geometry.minMs).shortLabel,
      Offset(
        _StripGeometry.leftInset - AppSpacing.sm,
        geometry.dy(geometry.minMs, size),
      ),
      labelStyle,
      alignRight: true,
    );
    _text(
      canvas,
      LapTime.fromMilliseconds(geometry.maxMs).shortLabel,
      Offset(
        _StripGeometry.leftInset - AppSpacing.sm,
        geometry.dy(geometry.maxMs, size),
      ),
      labelStyle,
      alignRight: true,
    );

    if (geometry.trend case final RlLapStripTrend trend) {
      final Offset from = Offset(
        geometry.dx(geometry.firstLap, size),
        geometry.dy(trend.msAt(geometry.firstLap), size),
      );
      final Offset to = Offset(
        geometry.dx(geometry.lastLap, size),
        geometry.dy(trend.msAt(geometry.lastLap), size),
      );
      // Dashed, because it is the only mark on the plot that is not a lap the
      // driver drove. It shares the dots' colour rather than taking a verdict
      // hue of its own — a green line would call a slower session's own trend
      // an improvement.
      _dashedLine(
        canvas,
        from,
        to,
        Paint()
          ..color = trendColor
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    for (final RlLapStripPoint point in geometry.points) {
      final Offset at = geometry.offsetOf(point, size);
      if (point.lapNumber == selectedLap) {
        canvas.drawCircle(
          at,
          _dotRadius + 4,
          Paint()
            ..color = cursorColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      if (!point.isClean) {
        // Grey rather than absent, and at its true height, so a driver can see
        // the lap the score left out and where it fell. Colour is the whole
        // distinction: an out-lap is a lap, not a broken one, and drawing it
        // as a hollow ring made it look like missing data.
        canvas.drawCircle(at, _dotRadius, Paint()..color = excludedColor);
        // Unless it fell outside the frame, where the dot sits on the edge and
        // a caret says the real time is further out. Better than silently
        // dropping the lap, and better than a dot pinned to the edge with no
        // mark, which would claim a time it did not run.
        if (geometry.isOffScale(point)) {
          _caret(
            canvas,
            at,
            excludedColor,
            pointingDown: point.durationMs < geometry.minMs,
          );
        }
        continue;
      }
      canvas.drawCircle(
        at,
        _dotRadius,
        Paint()..color = point.isBest ? bestColor : dotColor,
      );
    }

    canvas.drawLine(
      Offset(_StripGeometry.leftInset, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = axisColor
        ..strokeWidth = 1,
    );
  }

  /// A dashed segment, stepped along in even runs of [_dash] on and [_gap]
  /// off. Whatever is left at the far end is drawn short rather than skipped,
  /// so the line reaches the last lap instead of stopping just before it.
  void _dashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    final double length = (to - from).distance;
    if (length <= 0) return;
    final Offset step = (to - from) / length;
    for (double at = 0; at < length; at += _dash + _gap) {
      final double end = at + _dash < length ? at + _dash : length;
      canvas.drawLine(from + step * at, from + step * end, paint);
    }
  }

  /// A small chevron just outside the ring, saying the lap's real time is
  /// further out than the axis goes.
  void _caret(
    Canvas canvas,
    Offset centre,
    Color color, {
    required bool pointingDown,
  }) {
    const double reach = 5;
    final double tipY = centre.dy + (pointingDown ? reach + 5 : -reach - 5);
    canvas.drawPath(
      Path()
        ..moveTo(centre.dx - reach, tipY + (pointingDown ? -reach : reach))
        ..lineTo(centre.dx, tipY)
        ..lineTo(centre.dx + reach, tipY + (pointingDown ? -reach : reach)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    bool alignRight = false,
    double? maxX,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
    )..layout();
    double left = alignRight
        ? at.dx - painter.width
        : at.dx - painter.width / 2;
    // Kept inside the canvas rather than centred on a point near its edge: a
    // long label at a large text scale would otherwise lose its leading
    // characters, which on a lap time is the part that carries the minute.
    if (maxX != null && left + painter.width > maxX) {
      left = maxX - painter.width;
    }
    if (left < 0) left = 0;
    painter.paint(canvas, Offset(left, at.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_LapStripPainter old) =>
      old.geometry != geometry ||
      old.selectedLap != selectedLap ||
      old.dotColor != dotColor ||
      old.trendColor != trendColor;
}
