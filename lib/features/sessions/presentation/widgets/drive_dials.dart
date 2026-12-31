import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/drive_line.dart';
import '../../application/lap_analysis.dart';

/// One reading, with the compared lap's beside it.
typedef DialValue = ({String value, String? other, String unit});

/// The dials over the road: speed in the middle, with revs and the G meter
/// smaller on either side.
///
/// One number to a dial, and one more, small and in its own colour, for a
/// compared lap. Scales with figures on them were too much to read at speed.
class DriveDials extends StatelessWidget {
  const DriveDials({
    required this.speed,
    required this.size,
    required this.comparing,
    this.revs,
    this.load,
    super.key,
  });

  final Widget speed;

  /// Null leaves a dial out, and the two that are left are one size.
  final Widget? revs;
  final Widget? load;

  /// How tall the row is, and how wide the speed dial is between two others.
  final double size;

  /// Whether there is a second figure under a side dial to leave room for.
  final bool comparing;

  @override
  Widget build(BuildContext context) {
    final bool all = revs != null && load != null;
    final double side =
        size / (1 + SideDial.captionRoom(comparing: all || comparing));
    return SizedBox(
      height: size,
      child: Row(
        mainAxisAlignment: all
            ? MainAxisAlignment.center
            : MainAxisAlignment.spaceEvenly,
        // Two circles are level with each other. Three are centred on the big one.
        crossAxisAlignment: all
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        spacing: all ? AppSpacing.sm : 0,
        children: <Widget>[
          if (revs case final Widget revs) Flexible(child: _sized(side, revs)),
          SizedBox.square(
            dimension: all || (revs ?? load) == null ? size : side,
            child: speed,
          ),
          if (load case final Widget load) Flexible(child: _sized(side, load)),
        ],
      ),
    );
  }

  static Widget _sized(double width, Widget dial) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: width),
    child: dial,
  );
}

/// Speed as a figure inside an arc of it.
class SpeedDial extends StatelessWidget {
  const SpeedDial({
    required this.reading,
    required this.share,
    required this.steps,
    super.key,
  });

  final DialValue reading;

  /// How far round the arc is, 0 to 1.
  final double share;

  /// How many of [topFor]'s steps the arc is marked in.
  final int steps;

  /// The end of an arc for a car that reached [peak]: the next whole [step]
  /// past it, so that the arc is never quite full.
  static int topFor(double peak, int step) =>
      (math.max(0, peak) ~/ step + 1) * step;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      label: context.strings.driveSpeedDial,
      child: _Ground(
        child: CustomPaint(
          painter: _TickedArcPainter(
            share: share,
            steps: steps,
            palette: palette,
          ),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.62,
              heightFactor: 0.62,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      reading.value,
                      style: AppTypography.numeric(
                        size: 50,
                        color: palette.ink,
                      ).copyWith(height: 1.05),
                    ),
                    Text(
                      reading.unit,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                    if (reading.other case final String other)
                      Text(
                        other,
                        style: AppTypography.numeric(
                          size: 22,
                          color: palette.compareLap,
                        ).copyWith(height: 1.2),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The revs as a car's own tachometer has them, a needle on a marked ring.
///
/// There is no red end on it, because nothing recorded says where this
/// engine's is.
class RevDial extends StatelessWidget {
  const RevDial({
    required this.reading,
    required this.share,
    required this.steps,
    super.key,
  });

  final DialValue reading;

  /// How far round the needle is, 0 to 1.
  final double share;

  /// How many thousands the ring is marked in.
  final int steps;

  @override
  Widget build(BuildContext context) => SideDial(
    semanticLabel: context.strings.driveRevDial,
    reading: reading,
    painter: _TickedArcPainter(
      share: share,
      steps: steps,
      needle: true,
      palette: context.palette,
    ),
  );
}

/// The load on the car, forward at the top as on the grip plot: where it is
/// now, and the last few seconds.
class GMeter extends StatelessWidget {
  const GMeter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    required this.reading,
    super.key,
  });

  final DriveLap lap;
  final double seconds;

  /// The G at the outer ring.
  final double fullG;
  final DialValue reading;

  @override
  Widget build(BuildContext context) => SideDial(
    semanticLabel: context.strings.driveGMeter,
    reading: reading,
    painter: _GPainter(
      lap: lap,
      seconds: seconds,
      fullG: fullG,
      palette: context.palette,
    ),
  );
}

/// A drawn circle with its figure under it, clear of what moves inside.
class SideDial extends StatelessWidget {
  const SideDial({
    required this.semanticLabel,
    required this.painter,
    required this.reading,
    super.key,
  });

  final String semanticLabel;
  final CustomPainter painter;
  final DialValue reading;

  /// The room for the figures under the circle, as a share of its width.
  static double captionRoom({required bool comparing}) =>
      comparing ? _valueRoom + _otherRoom : _valueRoom;

  static const double _valueRoom = 0.22;
  static const double _otherRoom = 0.17;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double width = math.min(
            box.maxWidth,
            box.maxHeight / (1 + captionRoom(comparing: reading.other != null)),
          );
          Widget line(double room, Widget text) => SizedBox(
            width: width,
            height: width * room,
            child: FittedBox(child: text),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox.square(
                dimension: width,
                child: _Ground(child: CustomPaint(painter: painter)),
              ),
              line(
                _valueRoom,
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(text: reading.value),
                      TextSpan(
                        text: ' ${reading.unit}',
                        style: context.typography.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  style: AppTypography.numeric(size: 18, color: palette.ink),
                ),
              ),
              if (reading.other case final String other)
                line(
                  _otherRoom,
                  Text(
                    other,
                    style: AppTypography.numeric(
                      size: 18,
                      color: palette.compareLap,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The road's own ground behind a dial, so its lines stop short of it.
class _Ground extends StatelessWidget {
  const _Ground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.surface,
      shape: BoxShape.circle,
    ),
    child: child,
  );
}

/// A closed ring like the G meter's, filled round to a reading and marked at
/// each step and halfway.
class _TickedArcPainter extends CustomPainter {
  const _TickedArcPainter({
    required this.share,
    required this.steps,
    required this.palette,
    this.needle = false,
  });

  final double share;
  final int steps;
  final bool needle;
  final AppPalette palette;

  static const double _from = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - AppSpacing.xs;
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    Offset at(double share, double reach) =>
        centre + Offset.fromDirection(_from + _sweep * share, radius * reach);

    canvas.drawCircle(centre, radius, stroke(palette.dataRest, 3));
    for (int i = 0; i <= steps * 2; i++) {
      final bool whole = i.isEven;
      final double mark = i / (steps * 2);
      canvas.drawLine(
        at(mark, 0.89),
        at(mark, whole ? 0.8 : 0.85),
        stroke(whole ? palette.inkMuted : palette.inkFaint, whole ? 2 : 1),
      );
    }
    // A dot rather than nothing at zero, so the arc has a start.
    final double shown = share.clamp(0.001, 1);
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      _from,
      _sweep * shown,
      false,
      stroke(palette.ink, needle ? 4 : 5),
    );
    if (needle) {
      canvas
        ..drawLine(centre, at(shown, 0.72), stroke(palette.ink, 2.5))
        ..drawCircle(centre, 4, Paint()..color = palette.ink);
    }
  }

  @override
  bool shouldRepaint(_TickedArcPainter old) =>
      old.share != share ||
      old.steps != steps ||
      old.needle != needle ||
      old.palette != palette;
}

class _GPainter extends CustomPainter {
  const _GPainter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    required this.palette,
  });

  final DriveLap lap;
  final double seconds;
  final double fullG;
  final AppPalette palette;

  static const double _trailS = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.shortestSide / 2 - AppSpacing.xs;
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
      ..drawCircle(centre, radius, stroke(palette.dataRest, 3))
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
    canvas
      ..drawPath(
        Path()..addPolygon(<Offset>[
          for (
            int i = LapAnalysis.bracketFor(times, seconds - _trailS).$1;
            i < times.length && times[i] <= seconds;
            i++
          )
            if (times[i] > seconds - _trailS) at(loads[i]),
          at(now),
        ], false),
        stroke(palette.inkMuted, 2),
      )
      ..drawCircle(at(now), 8, Paint()..color = palette.surface)
      ..drawCircle(at(now), 6, Paint()..color = palette.ink);
  }

  @override
  bool shouldRepaint(_GPainter old) =>
      old.seconds != seconds ||
      old.lap != lap ||
      old.fullG != fullG ||
      old.palette != palette;
}
