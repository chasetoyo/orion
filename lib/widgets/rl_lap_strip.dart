import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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

  /// Whether the lap counted toward the score. An excluded lap is drawn hollow
  /// and dashed **at its real time**, never hidden: a strip that silently drops
  /// three laps makes the classifier look arbitrary and invites "why does it
  /// say 9 laps when I did 12".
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
@immutable
class RlLapStripTrend {
  const RlLapStripTrend({
    required this.slopeMsPerLap,
    required this.interceptMs,
    this.label,
  });

  final double slopeMsPerLap;
  final double interceptMs;

  /// Drawn beside the line — "0.51s quicker each lap", in the caller's words.
  final String? label;

  double msAt(int lapNumber) => interceptMs + slopeMsPerLap * lapNumber;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RlLapStripTrend &&
          other.slopeMsPerLap == slopeMsPerLap &&
          other.interceptMs == interceptMs &&
          other.label == label;

  @override
  int get hashCode => Object.hash(slopeMsPerLap, interceptMs, label);
}

/// Every lap as a dot: lap number across, lap time up.
///
/// The chart Consistency and Improvement both open on, because it *is* the
/// measurement in both cases — the scatter is the spread the one score came
/// from, and the same scatter under a fitted line is the trend the other came
/// from. A driver reads their own laps in about two seconds, which is more
/// than a bare "7.1" ever achieves.
///
/// **The y axis is inverted: a quicker lap sits higher.** A lap time is a
/// smaller number when it is better, so plotting it straight would draw a
/// session of steady improvement as a decline. `ProgressChart` inverts for the
/// same reason, and the two appear on one screen — the trend through today's
/// laps above the trend across every session — where opposite conventions
/// would be worse than either.
///
/// The axis is framed on the laps themselves rather than zeroed: three
/// ninety-second laps on a zero-based axis are three identical dots.
class RlLapStrip extends StatelessWidget {
  const RlLapStrip({
    required this.points,
    this.medianMs,
    this.bandMs,
    this.bandLabel,
    this.trend,
    this.onTapLap,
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

  final double height;

  /// How close a tap has to land to count as hitting a dot.
  static const double _touchSlop = 22;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    if (points.isEmpty) return SizedBox(height: height);

    final _StripGeometry geometry = _StripGeometry.of(
      points: points,
      medianMs: medianMs,
      bandMs: bandMs,
      trend: trend,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (bandLabel case final String label)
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
          height: height,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Size size = Size(constraints.maxWidth, height);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: onTapLap == null
                    ? null
                    : (TapUpDetails details) {
                        final int? lap = geometry.lapNear(
                          details.localPosition,
                          size,
                          _touchSlop,
                        );
                        if (lap != null) onTapLap!(lap);
                      },
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _LapStripPainter(
                    geometry: geometry,
                    dotColor: palette.chartBar,
                    bestColor: palette.success,
                    excludedColor: palette.inkFaint,
                    bandColor: palette.chartBar.withValues(alpha: 0.20),
                    medianColor: palette.chartBar,
                    trendColor: palette.success,
                    axisColor: palette.hairline,
                    labelStyle: AppTypography.numeric(
                      size: 11,
                      color: palette.inkFaint,
                    ),
                    trendLabelStyle: context.typography.labelMedium!.copyWith(
                      color: palette.ink,
                    ),
                    textDirection: Directionality.of(context),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              '${geometry.firstLap}',
              style: AppTypography.numeric(size: 11, color: palette.inkFaint),
            ),
            Text(
              '${geometry.lastLap}',
              style: AppTypography.numeric(size: 11, color: palette.inkFaint),
            ),
          ],
        ),
      ],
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
  static const double _leftInset = 56;
  static const double _edgeInset = 10;

  double dx(num lapNumber, Size size) {
    final double span = (lastLap - firstLap).toDouble();
    final double usable = size.width - _leftInset - _edgeInset;
    if (span <= 0) return _leftInset + usable / 2;
    return _leftInset + ((lapNumber - firstLap) / span) * usable;
  }

  /// Clamped to the plot area, so a lap outside the frame lands on the edge
  /// nearest it rather than off the canvas. See [isOffScale], which is what
  /// keeps that from reading as a time the lap actually ran.
  double dy(num ms, Size size) {
    final double span = (maxMs - minMs).toDouble();
    final double usable = size.height - _edgeInset * 2;
    final double fraction = ((ms - minMs) / span).clamp(0.0, 1.0);
    return _edgeInset + fraction * usable;
  }

  /// Whether this lap fell outside the frame and is being drawn on its edge.
  /// Only ever true of an excluded lap — the frame is built around the clean
  /// ones.
  bool isOffScale(RlLapStripPoint point) =>
      point.durationMs < minMs || point.durationMs > maxMs;

  Offset offsetOf(RlLapStripPoint point, Size size) =>
      Offset(dx(point.lapNumber, size), dy(point.durationMs, size));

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
    required this.dotColor,
    required this.bestColor,
    required this.excludedColor,
    required this.bandColor,
    required this.medianColor,
    required this.trendColor,
    required this.axisColor,
    required this.labelStyle,
    required this.trendLabelStyle,
    required this.textDirection,
  });

  final _StripGeometry geometry;
  final Color dotColor;
  final Color bestColor;
  final Color excludedColor;
  final Color bandColor;
  final Color medianColor;
  final Color trendColor;
  final Color axisColor;
  final TextStyle labelStyle;
  final TextStyle trendLabelStyle;
  final TextDirection textDirection;

  static const double _dotRadius = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final int? median = geometry.medianMs;
    final int? band = geometry.bandMs;

    if (median != null && band != null) {
      canvas
        ..drawRect(
          Rect.fromLTRB(
            _StripGeometry._leftInset,
            geometry.dy(median - band, size),
            size.width,
            geometry.dy(median + band, size),
          ),
          Paint()..color = bandColor,
        )
        ..drawLine(
          Offset(_StripGeometry._leftInset, geometry.dy(median, size)),
          Offset(size.width, geometry.dy(median, size)),
          Paint()
            ..color = medianColor
            ..strokeWidth = 1,
        );
    }

    // The two ends of the visible range, labelled where they actually sit.
    _text(
      canvas,
      LapTime.fromMilliseconds(geometry.minMs).shortLabel,
      Offset(
        _StripGeometry._leftInset - AppSpacing.sm,
        geometry.dy(geometry.minMs, size),
      ),
      labelStyle,
      alignRight: true,
    );
    _text(
      canvas,
      LapTime.fromMilliseconds(geometry.maxMs).shortLabel,
      Offset(
        _StripGeometry._leftInset - AppSpacing.sm,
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
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = trendColor
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      if (trend.label case final String label) {
        // Placed on the side the line is climbing toward, which is the side
        // with no laps on it: a session that got quicker has nothing above its
        // trend at the right-hand end, and one that got slower has nothing
        // below. Anchored short of the end so the text has room before the
        // edge.
        final bool quicker = trend.slopeMsPerLap < 0;
        _text(
          canvas,
          label,
          Offset.lerp(from, to, 0.72)! + Offset(0, quicker ? -20 : 20),
          trendLabelStyle,
          maxX: size.width,
        );
      }
    }

    for (final RlLapStripPoint point in geometry.points) {
      final Offset at = geometry.offsetOf(point, size);
      if (!point.isClean) {
        // Hollow and dashed rather than absent, and at its true height, so a
        // driver can see the lap the score left out and where it fell.
        _dashedRing(canvas, at, excludedColor);
        // Unless it fell outside the frame, where the ring sits on the edge
        // and a caret says the real time is further out. Better than silently
        // dropping the lap, and better than a ring pinned to the edge with no
        // mark, which would claim a time it did not run.
        if (geometry.isOffScale(point)) {
          _caret(
            canvas,
            at,
            excludedColor,
            pointingDown: point.durationMs > geometry.maxMs,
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
      Offset(_StripGeometry._leftInset, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = axisColor
        ..strokeWidth = 1,
    );
  }

  /// Eight dashes around the ring — enough to read as broken at dot scale
  /// without turning into a grey blob.
  void _dashedRing(Canvas canvas, Offset centre, Color color) {
    final Rect box = Rect.fromCircle(center: centre, radius: _dotRadius - 1);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const double sweep = 6.2831853 / 8;
    for (int i = 0; i < 8; i += 2) {
      canvas.drawArc(box, sweep * i, sweep, false, paint);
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
      old.dotColor != dotColor ||
      old.trendColor != trendColor;
}
