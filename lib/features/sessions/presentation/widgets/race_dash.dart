import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/drive_line.dart';
import '../../application/lap_analysis.dart';
import 'figure_ink.dart';

/// One reading, and the compared lap's at the same moment.
///
/// [widest] is the longest [value] this lap reaches. The figures are sized for
/// it, so they don't change size as a car passes 100.
typedef DashReading = ({
  String value,
  String? other,
  String unit,
  String widest,
});

/// The panel under the road: revs across the top, then speed, the revs as a
/// figure and the G meter.
///
/// A compared lap has its own figure under each, in its own colour. There is no
/// difference between the two: a driver reads speeds, not sums.
class RaceDash extends StatelessWidget {
  const RaceDash({required this.speed, this.revs, this.load, super.key});

  static const Key speedKey = Key('drive-speed');
  static const Key revsKey = Key('drive-revs');

  final DashReading speed;

  /// Null where the car recorded none, which leaves the bars out too.
  final ({DashReading reading, RevBars bars})? revs;
  final GMeter? load;

  /// How tall the panel is in a road [road] tall. Shorter on a short phone, and
  /// without the bars, so the road keeps the larger share.
  static double heightIn(double road, {required bool revs}) =>
      (road * 0.32).clamp(108, 164) * (revs ? 1 : 1 - _barsShare);

  static const double _barsShare = 0.24;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: <Widget>[
          if (revs case (reading: _, :final RevBars bars))
            SizedBox(height: box.maxHeight * _barsShare, child: bars),
          Expanded(
            child: Row(
              spacing: AppSpacing.sm,
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: _Figure(
                    key: speedKey,
                    label: strings.driveSpeedDial,
                    reading: speed,
                    size: 0.7,
                    comparedSize: 0.58,
                    otherSize: 0.3,
                  ),
                ),
                if (revs case (:final DashReading reading, bars: _))
                  Expanded(
                    flex: 2,
                    child: _Figure(
                      key: revsKey,
                      label: strings.driveRevDial,
                      reading: reading,
                      size: 0.32,
                      comparedSize: 0.26,
                      otherSize: 0.26,
                    ),
                  ),
                if (load case final GMeter load)
                  AspectRatio(aspectRatio: 1, child: load),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A figure, with its unit under it, or beside it where the compared lap's
/// figure is underneath.
///
/// Sized by the panel rather than the phone's text size, like the face of a
/// gauge. All sizes are shares of its height.
class _Figure extends StatefulWidget {
  const _Figure({
    required this.label,
    required this.reading,
    required this.size,
    required this.comparedSize,
    required this.otherSize,
    super.key,
  });

  final String label;
  final DashReading reading;
  final double size;
  final double comparedSize;
  final double otherSize;

  @override
  State<_Figure> createState() => _FigureState();
}

class _FigureState extends State<_Figure> {
  late TextStyle _bold;
  late TextStyle _unit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppPalette palette = context.palette;
    _bold = AppTypography.numericIn(
      context,
      size: _Line.size,
      color: palette.ink,
    ).copyWith(fontWeight: FontWeight.w800, height: 1, letterSpacing: -1);
    _unit = DefaultTextStyle.of(context).style
        .merge(context.typography.bodySmall)
        .copyWith(
          color: palette.inkMuted,
          fontSize: _Line.size,
          fontWeight: FontWeight.w600,
          height: 1,
        );
    for (final TextStyle style in <TextStyle>[_bold, _unit]) {
      if (!FigureInk.knows(style)) unawaited(_measure(style));
    }
  }

  Future<void> _measure(TextStyle style) async {
    await FigureInk.measure(style);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final DashReading reading = widget.reading;
    final String? other = reading.other;
    final double share = other == null ? widget.size : widget.comparedSize;
    final TextStyle otherStyle = _bold.copyWith(
      color: context.palette.compareLap,
    );
    TextSpan line(String value) => TextSpan(
      text: value,
      style: _bold,
      children: <InlineSpan>[
        if (other != null)
          TextSpan(
            text: ' ${reading.unit}',
            style: _unit.copyWith(fontSize: _Line.size * 0.14 / share),
          ),
      ],
    );
    return Semantics(
      container: true,
      label: widget.label,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double h = box.maxHeight;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // By baselines, so that speed and revs line up at their two sizes.
              _Line(
                height: h * (other == null ? 0.51 : 0.42),
                fontSize: _fit(line(reading.widest), share * h, box.maxWidth),
                inset: FigureInk.before(reading.value, _bold),
                text: line(reading.value),
              ),
              if (other == null)
                _Line(
                  height: h * 0.2,
                  fontSize: 0.15 * h,
                  inset: FigureInk.before(reading.unit, _unit),
                  text: TextSpan(text: reading.unit, style: _unit),
                )
              else
                _Line(
                  height: h * 0.32,
                  fontSize: _fit(
                    TextSpan(text: other, style: otherStyle),
                    widget.otherSize * h,
                    box.maxWidth,
                  ),
                  inset: FigureInk.before(other, _bold),
                  text: TextSpan(text: other, style: otherStyle),
                ),
            ],
          );
        },
      ),
    );
  }

  /// [fontSize], or the largest that fits [text] in [width].
  static double _fit(TextSpan text, double fontSize, double width) {
    final TextPainter painter = TextPainter(
      text: text,
      textDirection: TextDirection.ltr,
    )..layout();
    final double needed = painter.width / _Line.size;
    painter.dispose();
    return math.min(fontSize, width / needed);
  }
}

/// A line of text standing on the foot of a box [height] tall, with its ink
/// starting at the left edge.
///
/// Laid out at one [size] and scaled to [fontSize]. A font's height is rounded
/// to whole points at each size, which put two sizes on one line a point apart.
class _Line extends StatelessWidget {
  const _Line({
    required this.height,
    required this.fontSize,
    required this.inset,
    required this.text,
  });

  static const double size = FigureInk.size;

  final double height;
  final double fontSize;

  /// The blank before the first character, as a share of [fontSize].
  final double inset;
  final TextSpan text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    // Text is taller than its digits, and is cut off if it is held to the box.
    child: OverflowBox(
      alignment: Alignment.topLeft,
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      child: Transform(
        transform: Matrix4.identity()
          ..translateByDouble(-inset * fontSize, height, 0, 1)
          ..scaleByDouble(fontSize / size, fontSize / size, 1, 1),
        child: Baseline(
          baseline: 0,
          baselineType: TextBaseline.alphabetic,
          child: Text.rich(
            text,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
          ),
        ),
      ),
    ),
  );
}

/// Revs as a row of bars that rise towards the most either lap reached, lit as
/// far as they are now.
///
/// None are red, because nothing recorded says where this engine's limit is.
class RevBars extends StatelessWidget {
  const RevBars({required this.at, required this.top, this.other, super.key});

  final double at;

  /// The compared lap's, marked by one bar in its colour.
  final double? other;
  final double top;

  static const int count = 37;

  /// How many bars are lit at [revs].
  static int litAt(double revs, double top) =>
      top <= 0 ? 0 : (revs / top * count).round().clamp(0, count);

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RevPainter(
      lit: litAt(at, top),
      other: switch (other) {
        final double other => litAt(other, top),
        null => null,
      },
      palette: context.palette,
    ),
  );
}

class _RevPainter extends CustomPainter {
  const _RevPainter({
    required this.lit,
    required this.other,
    required this.palette,
  });

  final int lit;
  final int? other;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const int count = RevBars.count;
    // Bars seven wide to gaps of three.
    final double pitch = size.width / (count - 0.3);
    final int? mark = switch (other) {
      final int other => math.max(0, other - 1),
      null => null,
    };
    for (int i = 0; i < count; i++) {
      final double rise = math.pow(i / (count - 1), 1.7).toDouble();
      // The mark is full height, or it would look like a hole in the row.
      final double height = i == mark
          ? size.height
          : size.height * (0.24 + 0.76 * rise);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * pitch, size.height - height, pitch * 0.7, height),
          const Radius.circular(1.5),
        ),
        Paint()
          ..color = i == mark
              ? palette.compareLap
              : i < lit
              ? palette.ink
              : palette.dataRest,
      );
    }
  }

  @override
  bool shouldRepaint(_RevPainter old) =>
      old.lit != lit || old.other != other || old.palette != palette;
}

/// The load on the car, forward at the top as on the grip plot: where it is
/// now, and the last few seconds. A compared lap is a second dot.
class GMeter extends StatelessWidget {
  const GMeter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    this.other,
    super.key,
  });

  final DriveLap lap;
  final double seconds;

  /// The compared lap's load at this moment.
  final Offset? other;

  /// The G at the outer ring.
  final double fullG;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: context.strings.driveGMeter,
    child: CustomPaint(
      painter: _GPainter(
        lap: lap,
        seconds: seconds,
        other: other,
        fullG: fullG,
        palette: context.palette,
      ),
    ),
  );
}

class _GPainter extends CustomPainter {
  const _GPainter({
    required this.lap,
    required this.seconds,
    required this.other,
    required this.fullG,
    required this.palette,
  });

  final DriveLap lap;
  final double seconds;
  final Offset? other;
  final double fullG;
  final AppPalette palette;

  static const double _trailS = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final double rim = size.shortestSide * 0.036;
    final double radius = (size.shortestSide - rim) / 2;
    final Offset centre = size.center(Offset.zero);
    Offset at(Offset g) => centre + Offset(g.dx, -g.dy) * (radius / fullG);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final Paint hair = stroke(palette.dataRest, 1);
    canvas
      ..drawCircle(centre, radius, stroke(palette.dataRest, rim))
      ..drawCircle(centre, radius / 2, stroke(palette.dataRest, 1.5))
      ..drawLine(
        centre.translate(-radius, 0),
        centre.translate(radius, 0),
        hair,
      )
      ..drawLine(
        centre.translate(0, -radius),
        centre.translate(0, radius),
        hair,
      );

    final List<Offset>? loads = lap.loads;
    final Offset? now = lap.loadAt(seconds);
    if (loads == null || now == null) return;
    final List<double> times = lap.elapsedS;
    void dot(Offset g, double radius, Color color) => canvas
      ..drawCircle(at(g), radius + 2, Paint()..color = palette.surface)
      ..drawCircle(at(g), radius, Paint()..color = color);

    canvas.drawPath(
      Path()..addPolygon(<Offset>[
        for (
          int i = LapAnalysis.bracketFor(times, seconds - _trailS).$1;
          i < times.length && times[i] <= seconds;
          i++
        )
          if (times[i] > seconds - _trailS) at(loads[i]),
        at(now),
      ], false),
      stroke(palette.inkMuted, 2.5),
    );
    if (other case final Offset other) dot(other, 5.5, palette.compareLap);
    // The colour of its car, once there are two to tell apart.
    dot(now, 6.5, other == null ? palette.ink : palette.accent);
  }

  @override
  bool shouldRepaint(_GPainter old) =>
      old.seconds != seconds ||
      old.lap != lap ||
      old.other != other ||
      old.fullG != fullG ||
      old.palette != palette;
}
