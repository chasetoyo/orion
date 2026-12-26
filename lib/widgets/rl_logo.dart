import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// The Orion mark: a star at the end of a lap, with the lap trailing behind it
/// like a comet's tail. The two together are the O.
///
/// Star and tail are different tones because the star has to be seen as a star
/// first.
///
/// Drawn rather than shipped as an asset so it inherits the palette, scales
/// without artefacts, and can be animated. The launcher icons are the same
/// geometry: if it changes here, change
/// `android/.../drawable/ic_launcher_foreground.xml` and regenerate the iOS
/// set with `tool/render_app_icons.dart`.
class RlLogoMark extends StatelessWidget {
  const RlLogoMark({
    required this.size,
    this.color,
    this.starColor,
    this.progress = 1,
    this.turn = 0,
    super.key,
  });

  /// The clear space in the middle of the mark, as a fraction of [size]. The
  /// splash opens the app through it.
  static const double innerRadius = 0.24;

  /// How the star takes a lap. Not one of [AppCurves], which are all fast away:
  /// here the launch is the part worth seeing.
  static const Curve lapCurve = Curves.easeInOutCubic;

  final double size;

  /// The tail. Defaults to the brand accent.
  final Color? color;

  /// The star. Defaults to the ink colour.
  final Color? starColor;

  /// How much of the mark has been drawn, 0–1.
  ///
  /// The star lights, runs one lap laying the tail down behind it, and flares
  /// to full size as it stops. Everywhere but the splash this stays at 1, which
  /// paints the mark whole.
  final double progress;

  /// How far round the finished mark has been carried, in laps. It is what the
  /// splash runs while something is still loading.
  final double turn;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        tail: color ?? context.palette.accent,
        star: starColor ?? context.palette.ink,
        progress: progress,
        turn: turn,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({
    required this.tail,
    required this.star,
    required this.progress,
    required this.turn,
  });

  final Color tail;
  final Color star;
  final double progress;
  final double turn;

  // On a 100-unit grid. Angles run clockwise from three o'clock, which is how
  // Flutter measures them on a screen.
  static const double _radius = 34;
  static const double _stroke = 13;
  static const double _starRadius = 18;
  static const double _starAngle = -45 * math.pi / 180;

  /// Where the tail starts, and how far round it goes. It stops short of the
  /// star at both ends.
  static const double _tailStart = -18 * math.pi / 180;
  static const double _tailSweep = 290 * math.pi / 180;

  /// How far the thick end of the tail follows behind the star.
  static const double _gap = 43 * math.pi / 180;

  /// Points along each edge of a whole tail.
  static const int _steps = 120;

  /// The star has lit by here and the lap begins; from [_flare] it swells to
  /// full size, having run the lap at [_running] of it.
  static const double _launch = 0.2;
  static const double _flare = 0.72;
  static const double _running = 0.6;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    canvas.scale(size.width / 100);

    final double lap = RlLogoMark.lapCurve.transform(
      ((progress - _launch) / (1 - _launch)).clamp(0, 1),
    );
    final double carried = turn * 2 * math.pi;
    final double starAt = _starAngle + lap * 2 * math.pi;

    final double drawn = (starAt - _gap - _tailStart).clamp(0.0, _tailSweep);
    if (drawn > 0) {
      canvas.drawPath(_tailPath(drawn, carried), Paint()..color = tail);
    }

    final double starSize =
        _running * _stage(0, _launch) + (1 - _running) * _stage(_flare, 1);
    canvas.drawPath(
      _starPath(_at(_radius, starAt + carried), _starRadius * starSize),
      Paint()..color = star,
    );
  }

  /// The slice of the run a stage occupies, eased and clamped to 0–1.
  double _stage(double from, double to) =>
      AppCurves.enter.transform(((progress - from) / (to - from)).clamp(0, 1));

  static Offset _at(double radius, double angle) =>
      const Offset(50, 50) + Offset.fromDirection(angle, radius);

  /// The first [drawn] radians of the tail. Its width depends on where round
  /// the lap it is, not on how much has been drawn, so nothing already laid
  /// down moves.
  static Path _tailPath(double drawn, double carried) {
    final int count = math.max(1, (_steps * drawn / _tailSweep).ceil());
    final List<Offset> outer = <Offset>[];
    final List<Offset> inner = <Offset>[];
    for (int i = 0; i <= count; i++) {
      final double along = drawn * i / count;
      final double half = _stroke / 2 * math.pow(along / _tailSweep, 0.8);
      final double angle = _tailStart + along + carried;
      outer.add(_at(_radius + half, angle));
      inner.add(_at(_radius - half, angle));
    }
    return Path()..addPolygon(<Offset>[...outer, ...inner.reversed], true);
  }

  /// Four points, waisted most of the way in. Always upright: it is a star, not
  /// a wheel.
  static Path _starPath(Offset center, double reach) {
    final double waist = reach * 0.16;
    final Path path = Path()..moveTo(center.dx, center.dy - reach);
    for (final (double x, double y, double tipX, double tipY)
        in <(double, double, double, double)>[
          (waist, -waist, reach, 0),
          (waist, waist, 0, reach),
          (-waist, waist, -reach, 0),
          (-waist, -waist, 0, -reach),
        ]) {
      path.quadraticBezierTo(
        center.dx + x,
        center.dy + y,
        center.dx + tipX,
        center.dy + tipY,
      );
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.tail != tail ||
      oldDelegate.star != star ||
      oldDelegate.progress != progress ||
      oldDelegate.turn != turn;
}

/// The mark with the product name set beneath it.
class RlWordmark extends StatelessWidget {
  const RlWordmark({
    required this.label,
    required this.markSize,
    this.markKey,
    this.markProgress = 1,
    this.turn = 0,
    this.labelReveal = 1,
    super.key,
  });

  final String label;
  final double markSize;

  /// Lets a caller find the mark on screen.
  final Key? markKey;

  /// Forwarded to [RlLogoMark.progress].
  final double markProgress;

  /// Forwarded to [RlLogoMark.turn].
  final double turn;

  /// How far the name has arrived, 0–1. Moved with a [Transform] so the lockup
  /// keeps its full height and the mark doesn't drift while it does.
  final double labelReveal;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlLogoMark(
          key: markKey,
          size: markSize,
          progress: markProgress,
          turn: turn,
        ),
        const SizedBox(height: AppSpacing.xl),
        Opacity(
          opacity: labelReveal.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - labelReveal) * AppSpacing.md),
            child: Text(
              // Lowercase and tracked in, per the design system. The name is
              // set as a wordmark rather than as a heading.
              label.toLowerCase(),
              // Lettering, not text: it has to stay in proportion to the mark.
              textScaler: TextScaler.noScaling,
              style: context.typography.headlineMedium?.copyWith(
                fontSize: markSize * 0.3,
                letterSpacing: -markSize * 0.008,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
