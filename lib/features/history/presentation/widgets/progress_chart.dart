import 'package:flutter/material.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/driver_history.dart';

/// Best lap per session, oldest to newest.
///
/// **The y axis runs the way a clock does, the same convention `RlLapStrip`
/// uses**: the quickest session sits at the origin and a slower one sits
/// higher, so an improving driver's line falls toward the bottom of the plot
/// rather than rising. Matching `RlLapStrip` means the two charts on the
/// Improvement screen read the same way instead of arguing with each other.
///
/// Points are evenly spaced by session rather than by date. Sessions arrive in
/// clusters — three in one weekend, then nothing for two months — and a true
/// time axis would squash a track day into a single tick and hand the empty
/// months most of the width. The cost is that x position means "which session",
/// not "when", so the dates are labelled at both ends of the axis and again in
/// the readout rather than left to be inferred from the spacing.
///
/// **One session is always selected**, marked by a line down the plot and read
/// out above it. The chart is otherwise a shape with no figures on it, which is
/// exactly the complaint a driver has about it; dragging across it walks the
/// selection session by session. It rests on the newest session so the readout
/// opens on the driver's current pace.
class ProgressChart extends StatefulWidget {
  const ProgressChart({required this.progress, this.height = 180, super.key});

  final ApiProgress progress;

  /// The plot's own height. The readout above it and the axis labels below it
  /// are laid out on top of this, so a caller sizing a box around the whole
  /// widget wants a little more than this number.
  final double height;

  @override
  State<ProgressChart> createState() => _ProgressChartState();
}

class _ProgressChartState extends State<ProgressChart> {
  /// Null until the driver picks one. Resolved on every build rather than
  /// seeded, so a shorter history arriving under it can't leave the selection
  /// pointing past the end of the list.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<ApiProgressPoint> points = widget.progress.points;

    if (points.isEmpty) return SizedBox(height: widget.height);

    final int index = _resolved(points);
    final ApiProgressPoint point = points[index];
    final TextStyle? caption = context.typography.labelSmall?.copyWith(
      color: palette.inkFaint,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              // Expanded, not Flexible: a loose fit hands back the width its
              // text didn't use, and a Row packs that slack at the end —
              // which lifts the figure off the right edge.
              Expanded(
                child: Text(
                  strings.chartAxisBestLap.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: caption,
                ),
              ),
              if (_date(point, strings) case final String date) ...<Widget>[
                Text(date, style: caption),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(
                LapTime.fromMilliseconds(point.bestLapMs).label,
                style: AppTypography.numeric(size: 15, color: palette.ink),
              ),
            ],
          ),
        ),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Size size = Size(constraints.maxWidth, widget.height);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (DragStartDetails d) =>
                    _selectAt(d.localPosition, size, points, index),
                onHorizontalDragUpdate: (DragUpdateDetails d) =>
                    _selectAt(d.localPosition, size, points, index),
                onTapDown: (TapDownDetails d) =>
                    _selectAt(d.localPosition, size, points, index),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _ProgressPainter(
                    points: points,
                    bestMs: widget.progress.personalBestMs,
                    selected: index,
                    lineColor: palette.accent,
                    pointColor: palette.accent,
                    bestColor: palette.best,
                    gridColor: palette.hairline,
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
        // Inset to the plot, so the oldest session's date sits under the
        // oldest session rather than under the lap times in the gutter.
        Padding(
          padding: const EdgeInsets.only(left: _ProgressPainter.leftInset),
          child: Row(
            children: <Widget>[
              Text(_date(points.first, strings) ?? '', style: caption),
              Expanded(
                child: Text(
                  strings.chartAxisSession.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: caption,
                ),
              ),
              if (points.length > 1)
                Text(_date(points.last, strings) ?? '', style: caption),
            ],
          ),
        ),
      ],
    );
  }

  int _resolved(List<ApiProgressPoint> points) {
    final int? chosen = _selected;
    if (chosen == null || chosen >= points.length) return points.length - 1;
    return chosen;
  }

  void _selectAt(
    Offset local,
    Size size,
    List<ApiProgressPoint> points,
    int current,
  ) {
    final int index = _ProgressPainter.nearest(local.dx, size, points.length);
    if (index == current) return;
    AppHaptics.selection();
    setState(() => _selected = index);
  }

  /// A session with no recorded date is labelled by nothing rather than by a
  /// dash: the lap time beside it is the reading, and a placeholder date would
  /// only give the eye something to distrust.
  static String? _date(ApiProgressPoint point, AppStrings strings) =>
      switch (point.sessionDate) {
        final DateTime date => DateFormatting.shortDate(
          date.toLocal(),
          strings.localeName,
        ),
        null => null,
      };
}

class _ProgressPainter extends CustomPainter {
  const _ProgressPainter({
    required this.points,
    required this.bestMs,
    required this.selected,
    required this.lineColor,
    required this.pointColor,
    required this.bestColor,
    required this.gridColor,
    required this.cursorColor,
    required this.labelStyle,
    required this.textDirection,
  });

  final List<ApiProgressPoint> points;
  final int? bestMs;
  final int selected;
  final Color lineColor;
  final Color pointColor;
  final Color bestColor;
  final Color gridColor;
  final Color cursorColor;
  final TextStyle labelStyle;
  final TextDirection textDirection;

  /// Room for the lap-time labels down the left, then [_labelGap] of air
  /// before the plot starts, so the first session's dot and its selection ring
  /// don't crowd the axis they are measured against. Wide enough for a full
  /// `1:28.41` at the smallest supported width, and the same gutter the lap
  /// strip uses so the two charts on the Improvement screen line up.
  static const double leftInset = 64;
  static const double _labelGap = AppSpacing.lg;
  static const double _edgeInset = AppSpacing.md;

  /// Which session sits nearest [x]. Shared with the gesture handler so the
  /// cursor lands where the thumb did.
  static int nearest(double x, Size size, int count) {
    if (count <= 1) return 0;
    final double usable = size.width - leftInset - _edgeInset;
    if (usable <= 0) return 0;
    final double fraction = ((x - leftInset) / usable).clamp(0.0, 1.0);
    return (fraction * (count - 1)).round();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    int slowest = points.first.bestLapMs;
    int quickest = points.first.bestLapMs;
    for (final ApiProgressPoint point in points) {
      if (point.bestLapMs > slowest) slowest = point.bestLapMs;
      if (point.bestLapMs < quickest) quickest = point.bestLapMs;
    }
    // A single session, or several identical times, would otherwise divide by
    // zero. A flat line down the middle is the honest picture of "no change".
    final double span = (slowest - quickest).toDouble();

    final double left = leftInset;
    final double right = size.width - _edgeInset;
    final double top = _edgeInset;
    final double bottom = size.height - _edgeInset;
    final double width = right - left;
    final double height = bottom - top;
    if (width <= 0 || height <= 0) return;

    double xAt(int index) => points.length == 1
        ? left + width / 2
        : left + index / (points.length - 1) * width;
    // The quickest session is the origin, at the foot of the axis — the same
    // convention `RlLapStrip` draws lap times with.
    double yAt(int ms) =>
        span <= 0 ? top + height / 2 : bottom - (ms - quickest) / span * height;

    canvas
      ..drawLine(
        Offset(left, bottom),
        Offset(right, bottom),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      )
      ..drawLine(
        Offset(left, top),
        Offset(right, top),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      );

    // The two ends of the visible range, labelled where they actually sit —
    // without them the y axis is a shape with no units on it, and a two-tenth
    // gain looks identical to a five-second one.
    if (span <= 0) {
      _text(canvas, quickest, Offset(left - _labelGap, yAt(quickest)));
    } else {
      _text(canvas, quickest, Offset(left - _labelGap, bottom));
      _text(canvas, slowest, Offset(left - _labelGap, top));
    }

    final double cursorX = xAt(selected);
    canvas.drawLine(
      Offset(cursorX, top),
      Offset(cursorX, bottom),
      Paint()
        ..color = cursorColor.withValues(alpha: 0.55)
        ..strokeWidth = 1.5,
    );

    final Path line = Path()..moveTo(xAt(0), yAt(points.first.bestLapMs));
    for (int i = 1; i < points.length; i++) {
      line.lineTo(xAt(i), yAt(points[i].bestLapMs));
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (int i = 0; i < points.length; i++) {
      final bool isBest = points[i].bestLapMs == bestMs;
      final Offset at = Offset(xAt(i), yAt(points[i].bestLapMs));
      if (i == selected) {
        canvas.drawCircle(
          at,
          8,
          Paint()
            ..color = cursorColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(
        at,
        isBest ? 5 : 3.5,
        Paint()..color = isBest ? bestColor : pointColor,
      );
    }
  }

  /// A lap time against the right edge of the gutter, centred on its own row.
  void _text(Canvas canvas, int milliseconds, Offset at) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: LapTime.fromMilliseconds(milliseconds).shortLabel,
        style: labelStyle,
      ),
      textDirection: textDirection,
    )..layout();
    final double x = at.dx - painter.width;
    painter.paint(canvas, Offset(x < 0 ? 0 : x, at.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.points != points ||
      old.bestMs != bestMs ||
      old.selected != selected ||
      old.lineColor != lineColor;
}
