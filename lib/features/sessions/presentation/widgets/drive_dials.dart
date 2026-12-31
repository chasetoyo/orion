import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/drive_line.dart';
import '../../application/lap_analysis.dart';

/// Speed as a figure inside an arc of revs, or of speed on a car that logged
/// none.
///
/// One lap's only, in one colour: a second arc for the compared lap made it a
/// puzzle. There is no red end on it, because nothing recorded says where this
/// engine's is, and no scale, because figures at its ends ran into the revs.
class SpeedDial extends StatelessWidget {
  const SpeedDial({
    required this.speed,
    required this.unit,
    required this.share,
    this.rpm,
    this.otherSpeed,
    super.key,
  });

  final String speed;
  final String unit;

  /// How far round the arc is, 0 to 1.
  final double share;

  /// Null leaves the revs out.
  final double? rpm;

  /// The compared lap's, said small.
  final String? otherSpeed;

  /// The end of an arc for a car that reached [peak]: the next whole [step]
  /// past it, so that the arc is never quite full.
  static int topFor(double peak, int step) =>
      (math.max(0, peak) ~/ step + 1) * step;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? otherSpeed = this.otherSpeed;
    final double? rpm = this.rpm;
    final TextStyle? small = context.typography.bodySmall?.copyWith(
      color: palette.inkMuted,
    );
    return _Dial(
      semanticLabel: rpm == null
          ? context.strings.driveSpeedDial
          : context.strings.driveSpeedRpmDial,
      foot: rpm == null
          ? null
          : FractionallySizedBox(
              widthFactor: 0.56,
              heightFactor: 0.32,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      NumberFormat.decimalPattern(
                        context.strings.localeName,
                      ).format(rpm.round()),
                      style: AppTypography.numeric(
                        size: 24,
                        color: palette.ink,
                      ).copyWith(height: 1.1),
                    ),
                    Text(context.strings.unitRpmShort, style: small),
                  ],
                ),
              ),
            ),
      child: CustomPaint(
        painter: _ArcPainter(
          share: share,
          track: palette.dataRest,
          color: palette.ink,
        ),
        child: Stack(
          children: <Widget>[
            Align(
              // Raised to leave the revs a place of their own.
              alignment: rpm == null
                  ? Alignment.center
                  : const Alignment(0, -0.6),
              child: FractionallySizedBox(
                widthFactor: 0.64,
                heightFactor: rpm == null ? 0.62 : 0.5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        speed,
                        style: AppTypography.numeric(
                          size: 46,
                          color: palette.ink,
                        ).copyWith(height: 1.05),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: <Widget>[
                          Text(unit, style: small),
                          if (otherSpeed != null)
                            Text(
                              context.strings.driveVersus(otherSpeed),
                              style: small?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The load on the car, forward at the top as on the grip plot: where it is
/// now, and the last few seconds.
class GMeter extends StatelessWidget {
  const GMeter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    super.key,
  });

  final DriveLap lap;
  final double seconds;

  /// The G at the outer ring.
  final double fullG;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _Dial(
      semanticLabel: strings.driveGMeter,
      foot: FractionallySizedBox(
        widthFactor: 0.5,
        heightFactor: 0.17,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _Figure(
            value:
                lap.loadAt(seconds)?.distance.toStringAsFixed(2) ??
                strings.gpsValueUnknown,
            unit: strings.unitGShort,
            size: 18,
          ),
        ),
      ),
      child: CustomPaint(
        painter: _GPainter(
          lap: lap,
          seconds: seconds,
          fullG: fullG,
          palette: context.palette,
        ),
      ),
    );
  }
}

/// A square instrument laid over the road, with its figure in the gap at
/// the [foot] of it.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.semanticLabel,
    required this.foot,
    required this.child,
  });

  final String semanticLabel;
  final Widget? foot;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: AspectRatio(
        aspectRatio: 1,
        child: DecoratedBox(
          // The road's own ground, so its lines stop short of the figures.
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              child,
              if (foot case final Widget foot)
                Align(alignment: Alignment.bottomCenter, child: foot),
            ],
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.unit, required this.size});

  final String value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: <InlineSpan>[
        TextSpan(text: value),
        TextSpan(
          text: ' $unit',
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    ),
    maxLines: 1,
    style: AppTypography.numeric(size: size, color: context.palette.ink),
  );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.share,
    required this.track,
    required this.color,
  });

  final double share;
  final Color track;
  final Color color;

  static const double _from = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - AppSpacing.xs,
    );
    void arc(double share, Color color) => canvas.drawArc(
      circle,
      _from,
      // A dot rather than nothing at zero, so the arc has a start.
      _sweep * share.clamp(0.001, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    arc(1, track);
    arc(share, color);
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.share != share || old.track != track || old.color != color;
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
    // Level with the top of the arc beside it, and clear of its own figure.
    final double radius = size.shortestSide * 0.4;
    final Offset centre = Offset(size.width / 2, radius + AppSpacing.xxs);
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
