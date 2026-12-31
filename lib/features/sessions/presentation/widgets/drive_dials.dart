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
/// compared lap.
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
          if (revs case final Widget revs)
            Flexible(
              child: _sized(
                side,
                // Level with the G meter, which has its figures under it.
                all
                    ? AspectRatio(
                        aspectRatio:
                            1 /
                            (1 + SideDial.captionRoom(comparing: comparing)),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: revs,
                        ),
                      )
                    : revs,
              ),
            ),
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

/// A reading inside an arc of it, three quarters of a circle round. Speed and
/// revs are both drawn as one.
///
/// There is no red end on the revs, because nothing recorded says where this
/// engine's is.
class ArcDial extends StatelessWidget {
  const ArcDial({
    required this.semanticLabel,
    required this.reading,
    required this.at,
    required this.scale,
    super.key,
  });

  final String semanticLabel;
  final DialValue reading;

  /// Where the arc has got to on its [scale].
  final double at;
  final GaugeScale scale;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: AspectRatio(
        aspectRatio: 1,
        child: _Ground(
          child: CustomPaint(
            painter: _GaugePainter(
              at: at,
              scale: scale,
              palette: palette,
              style: context.typography.bodySmall!,
            ),
            // Each line is fitted by itself, so that revs, being long, don't
            // shrink the rest with them.
            child: Align(
              // Two laps' figures sit lower, clear of the top of the arc and into
              // the open foot of it.
              alignment: Alignment(0, reading.other == null ? 0 : 0.5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _Line(
                    height: 0.29,
                    child: Text(
                      reading.value,
                      style: _bold(palette.ink, 40).copyWith(height: 1),
                    ),
                  ),
                  _Line(
                    height: 0.14,
                    child: Text(
                      reading.unit,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (reading.other case final String other)
                    _Line(
                      height: 0.16,
                      child: Text(
                        other,
                        style: _bold(
                          palette.compareLap,
                          20,
                        ).copyWith(height: 1),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _bold(Color color, double size) => AppTypography.numeric(
  size: size,
  color: color,
).copyWith(fontWeight: FontWeight.w800);

/// A line of text in a dial, as tall as [height] of it and clear of the arc.
class _Line extends StatelessWidget {
  const _Line({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Flexible(
    child: LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => SizedBox(
        width: box.maxWidth * 0.64,
        height: box.maxWidth * height,
        child: FittedBox(child: child),
      ),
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
                  style: _bold(palette.ink, 18),
                ),
              ),
              if (reading.other case final String other)
                line(
                  _otherRoom,
                  Text(other, style: _bold(palette.compareLap, 18)),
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

/// What a gauge runs to, and the figures around it.
class GaugeScale {
  const GaugeScale._(this.top, this.step, this.counting);

  /// For a car that reached [peak], in whole numbers of [unit]. It ends past
  /// the peak, so that the gauge is never quite full.
  ///
  /// Always in thirds. Four figures round three quarters of a circle fall in
  /// the corners of its box, where they take no room from the arc.
  factory GaugeScale.past(double peak, {required int unit, int counting = 1}) {
    final int step = (math.max(0, peak) ~/ (unit * _parts) + 1) * unit;
    return GaugeScale._(step * _parts, step, counting);
  }

  static const int _parts = 3;

  final int top;
  final int step;

  /// What the figures count in, 1000 on a tachometer.
  final int counting;

  List<String> get figures => <String>[
    for (int v = 0; v <= top; v += step) '${v ~/ counting}',
  ];

  @override
  bool operator ==(Object other) =>
      other is GaugeScale &&
      other.top == top &&
      other.step == step &&
      other.counting == counting;

  @override
  int get hashCode => Object.hash(top, step, counting);
}

/// Where a gauge's arc and figures go in a box: the widest arc that leaves its
/// figures room outside it.
class GaugeLayout {
  factory GaugeLayout(Size box, List<Size> figures) {
    final double stroke = box.shortestSide * weight;
    final double gap = stroke / 2 + AppSpacing.xxs;
    final Offset half = box.center(Offset.zero);
    double radius = (box.shortestSide - stroke) / 2;
    final List<Offset> ways = <Offset>[
      for (int i = 0; i < figures.length; i++)
        Offset.fromDirection(from + sweep * i / (figures.length - 1)),
    ];
    // How far a figure's middle is from the arc, for its corner to clear it.
    double off(int i) => figures[i].bottomRight(Offset.zero).distance / 2 + gap;
    double reach(double half, double size, double way) =>
        way.abs() < 0.01 ? double.infinity : (half - size / 2) / way.abs();
    for (int i = 0; i < figures.length; i++) {
      radius = math.min(
        radius,
        math.min(
              reach(half.dx, figures[i].width, ways[i].dx),
              reach(half.dy, figures[i].height, ways[i].dy),
            ) -
            off(i),
      );
    }
    return GaugeLayout._(half, radius, stroke, <Rect>[
      for (int i = 0; i < figures.length; i++)
        Rect.fromCenter(
          center: half + ways[i] * (radius + off(i)),
          width: figures[i].width,
          height: figures[i].height,
        ),
    ]);
  }

  const GaugeLayout._(this.centre, this.radius, this.stroke, this.figures);

  /// Three quarters of a circle, open at the foot.
  static const double from = math.pi * 0.75;
  static const double sweep = math.pi * 1.5;

  /// How thick the arc is, as a share of the box.
  static const double weight = 0.052;

  final Offset centre;
  final double radius;
  final double stroke;
  final List<Rect> figures;
}

/// Three quarters of a ring, filled round to a reading, with its scale around
/// the outside.
class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.at,
    required this.scale,
    required this.palette,
    required this.style,
  });

  final double at;
  final GaugeScale scale;
  final AppPalette palette;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final TextStyle figure = style.copyWith(
      color: palette.inkMuted,
      fontSize: (size.shortestSide * 0.08).clamp(10, 12),
      fontWeight: FontWeight.w700,
      height: 1,
      letterSpacing: 0,
    );
    final List<TextPainter> texts = <TextPainter>[
      for (final String text in scale.figures)
        TextPainter(
          text: TextSpan(text: text, style: figure),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final GaugeLayout layout = GaugeLayout(size, <Size>[
      for (final TextPainter text in texts) text.size,
    ]);
    for (int i = 0; i < texts.length; i++) {
      texts[i]
        ..paint(canvas, layout.figures[i].topLeft)
        ..dispose();
    }

    // Square ends, so a thick arc stops at its reading and not past it.
    void arc(double share, Color color) => canvas.drawArc(
      Rect.fromCircle(center: layout.centre, radius: layout.radius),
      GaugeLayout.from,
      GaugeLayout.sweep * share,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = layout.stroke,
    );
    arc(1, palette.dataRest);
    // A sliver rather than nothing at zero, so the arc has a start.
    arc((at / scale.top).clamp(0.005, 1), palette.ink);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.at != at ||
      old.scale != scale ||
      old.palette != palette ||
      old.style != style;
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
    final double rim = size.shortestSide * GaugeLayout.weight * 0.7;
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
        stroke(palette.inkMuted, 2.5),
      )
      ..drawCircle(at(now), 8.5, Paint()..color = palette.surface)
      ..drawCircle(at(now), 6.5, Paint()..color = palette.ink);
  }

  @override
  bool shouldRepaint(_GPainter old) =>
      old.seconds != seconds ||
      old.lap != lap ||
      old.fullG != fullG ||
      old.palette != palette;
}
