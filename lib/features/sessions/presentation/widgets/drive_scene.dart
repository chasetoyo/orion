import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../application/drive_line.dart';
import '../../application/lap_turns.dart';
import 'playback_line_view.dart';

/// Looks down the driven line from behind and above the car.
class DriveCamera {
  DriveCamera.behind(DriveLine line, double atM, {required this.size})
    : _forward = _aim(line, atM),
      _eye = line.pointAt(atM) - _aim(line, atM) * _behindM;

  /// Mostly the way the car points, and partly the way the road goes next, so
  /// a corner comes into view before the car turns in.
  static Offset _aim(DriveLine line, double atM) {
    final Offset aim = line.headingAt(atM) + line.headingAt(atM + _lookM) * 0.7;
    // Only a hairpin tighter than the look ahead could cancel the two out.
    return aim.distance < 0.1 ? line.headingAt(atM) : aim / aim.distance;
  }

  static const double _behindM = 13;
  static const double _aboveM = 7;
  static const double _lookM = 16;

  /// Nothing closer than this is drawn: it would be under the lens.
  static const double nearM = 2.5;

  final Size size;
  final Offset _eye;
  final Offset _forward;

  late final double _focal = math.min(size.width * 0.77, size.height * 1.23);
  late final double _horizon = size.height * 0.24;

  double depthOf(Offset ground) {
    final Offset d = ground - _eye;
    return d.dx * _forward.dx + d.dy * _forward.dy;
  }

  /// Where a place [heightM] above the ground is on screen. Only means
  /// anything past [nearM].
  Offset toScreen(Offset ground, [double heightM = 0]) {
    final Offset d = ground - _eye;
    final double depth = depthOf(ground);
    final double across = -d.dx * _forward.dy + d.dy * _forward.dx;
    return Offset(
      size.width / 2 + _focal * across / depth,
      _horizon + _focal * (_aboveM - heightM) / depth,
    );
  }
}

/// The lap from just behind the car: the line ahead of it, coloured by what
/// the car is about to do, the next turn, and the other lap's car.
class DriveScenePainter extends CustomPainter {
  const DriveScenePainter({
    required this.lap,
    required this.atM,
    required this.palette,
    required this.turns,
    required this.turnName,
    required this.labelStyle,
    required this.textScaler,
    this.nextTurns = const <LapTurn>[],
    this.phases,
    this.other,
    this.otherM = 0,
  });

  final DriveLap lap;
  final double atM;
  final AppPalette palette;
  final List<LapTurn> turns;

  /// The turns of the lap the car drives into, by that lap's distance.
  final List<LapTurn> nextTurns;
  final String Function(int number) turnName;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  /// One per sample. Null draws the line in one colour.
  final List<DrivePhase>? phases;

  final DriveLap? other;

  /// How far into its own lap the other car is.
  final double otherM;

  static const double _aheadM = 300;
  static const double _halfLineM = 0.75;
  static const double _pieceM = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final DriveCamera camera = DriveCamera.behind(lap.line, atM, size: size);
    _paintGround(canvas, camera);

    final DriveLap? other = this.other;
    if (other != null) {
      // From where that lap passed the car, whatever its car is doing.
      final double from = atM / lap.line.lengthM * other.line.lengthM;
      _paintLine(
        canvas,
        camera,
        other.line,
        from,
        (_) => palette.compareLap.withValues(alpha: 0.5),
      );
    }
    _paintLine(canvas, camera, lap.line, atM, _phaseColor);
    _paintTurn(canvas, camera, size);

    void ownCar() => _paintCar(canvas, camera, lap.line, atM, palette.accent);
    if (other == null) {
      ownCar();
    } else {
      void otherCar() =>
          _paintCar(canvas, camera, other.line, otherM, palette.compareLap);
      final bool ahead =
          camera.depthOf(other.line.pointAt(otherM)) >=
          camera.depthOf(lap.line.pointAt(atM));
      if (ahead) otherCar();
      ownCar();
      if (!ahead) otherCar();
    }
    canvas.restore();
  }

  Color _phaseColor(double m) {
    final DrivePhase? phase = phases == null ? null : lap.phaseAt(m);
    if (phase == null) return palette.inkFaint;
    final Color color = phaseColor(palette, phase, onTiles: false);
    // The car's own colour, held back so the car stands out on it.
    return phase == DrivePhase.accelerating
        ? Color.lerp(color, palette.surface, 0.45)!
        : color;
  }

  /// Lines across the road, fixed to it, which is what makes standing still
  /// and moving look different.
  void _paintGround(Canvas canvas, DriveCamera camera) {
    const double every = 25;
    final Paint paint = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1.5;
    // Counted from before the lap, so they stay put as one gives way to the
    // next.
    final double driven = lap.line.drivenM;
    final double first = ((driven + atM) / every).floor() * every - driven;
    for (double m = first - every; m < first + _aheadM; m += every) {
      if (!lap.line.reaches(m)) continue;
      final Offset middle = lap.line.pointAt(m);
      final Offset across = _across(lap.line.headingAt(m)) * 26;
      if (camera.depthOf(middle + across) < DriveCamera.nearM ||
          camera.depthOf(middle - across) < DriveCamera.nearM) {
        continue;
      }
      canvas.drawLine(
        camera.toScreen(middle + across),
        camera.toScreen(middle - across),
        paint,
      );
    }
  }

  void _paintLine(
    Canvas canvas,
    DriveCamera camera,
    DriveLine line,
    double fromM,
    Color Function(double m) colorAt,
  ) {
    // One shape per stretch of colour: piece by piece, the seams show.
    final List<Offset> left = <Offset>[];
    final List<Offset> right = <Offset>[];
    Color? color;
    void flush() {
      if (left.length > 1 && color != null) {
        canvas.drawPath(
          Path()..addPolygon(<Offset>[...left, ...right.reversed], true),
          Paint()..color = color,
        );
      }
      left.clear();
      right.clear();
    }

    for (double d = -_pieceM * 4; d <= _aheadM; d += _pieceM) {
      // Fixed to the road, so the ends of the pieces do not crawl along it.
      final double m = ((fromM + d) / _pieceM).round() * _pieceM;
      if (!line.reaches(m)) continue;
      final Offset middle = line.pointAt(m);
      final Offset across = _across(line.headingAt(m)) * _halfLineM;
      if (camera.depthOf(middle + across) < DriveCamera.nearM ||
          camera.depthOf(middle - across) < DriveCamera.nearM) {
        flush();
        continue;
      }
      final Offset l = camera.toScreen(middle - across);
      final Offset r = camera.toScreen(middle + across);
      final Color here = colorAt(m);
      if (color != null && here != color) {
        left.add(l);
        right.add(r);
        flush();
      }
      color = here;
      left.add(l);
      right.add(r);
    }
    flush();
  }

  static Offset _across(Offset heading) => Offset(-heading.dy, heading.dx);

  /// A signpost on the outside of the next turn.
  void _paintTurn(Canvas canvas, DriveCamera camera, Size size) {
    LapTurn? next;
    double ahead = _aheadM;
    void consider(LapTurn turn, double d) {
      if (d < 0 || d >= ahead) return;
      next = turn;
      ahead = d;
    }

    final double lengthM = lap.line.lengthM;
    final bool rollsOn = lap.line.after != null;
    for (final LapTurn turn in turns) {
      final double d = turn.apexM - atM;
      consider(turn, d < 0 && lap.line.joins && !rollsOn ? d + lengthM : d);
    }
    if (rollsOn) {
      for (final LapTurn turn in nextTurns) {
        consider(turn, turn.apexM + lengthM - atM);
      }
    }
    final int? number = next?.number;
    if (number == null) return;
    final double apexM = atM + ahead;
    final Offset apex = lap.line.pointAt(apexM);
    final Offset out =
        apex -
        (lap.line.pointAt(apexM - 15) + lap.line.pointAt(apexM + 15)) / 2;
    final Offset foot = out.distance < 0.05
        ? apex + _across(lap.line.headingAt(apexM)) * 9
        : apex + out / out.distance * 9;
    final double depth = camera.depthOf(foot);
    if (depth < 12) return;
    // In from the distance, and gone before the car is on top of it.
    final double opacity = math.min(
      ((_aheadM - ahead) / 40).clamp(0, 1),
      ((depth - 12) / 10).clamp(0, 1),
    );
    if (opacity == 0) return;

    final TextPainter text = TextPainter(
      text: TextSpan(
        text: turnName(number),
        style: labelStyle.copyWith(
          color: palette.ink.withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final Offset base = camera.toScreen(foot);
    final double height = text.height + 10;
    final Rect plate = Rect.fromLTWH(
      base.dx - text.width / 2 - 12,
      math.max(8, camera.toScreen(foot, 7).dy - height),
      text.width + 24,
      height,
    );
    // Half a sign at the edge says less than none.
    if (plate.left >= 0 && plate.right <= size.width) {
      final RRect shape = RRect.fromRectAndRadius(
        plate,
        const Radius.circular(6),
      );
      canvas
        ..drawLine(
          base,
          Offset(base.dx, plate.bottom),
          Paint()
            ..color = palette.inkMuted.withValues(alpha: opacity)
            ..strokeWidth = 2,
        )
        ..drawRRect(
          shape,
          Paint()..color = palette.surfaceRaised.withValues(alpha: opacity),
        );
      text.paint(canvas, plate.center - text.size.center(Offset.zero));
    }
    text.dispose();
  }

  void _paintCar(
    Canvas canvas,
    DriveCamera camera,
    DriveLine line,
    double m,
    Color color,
  ) {
    final Offset at = line.pointAt(m);
    if (camera.depthOf(at) < 6) return;
    final Offset ahead = line.headingAt(m);
    final Offset across = _across(ahead);
    // The same dark in both themes: tyres and glass do not follow the app.
    final Color dark = palette.mapLabel.withValues(alpha: 1);

    Offset corner(double f, double s, double h) =>
        camera.toScreen(at + ahead * f + across * s, h);
    void face(List<Offset> corners, Color color, {bool always = false}) {
      // Corners run clockwise seen from outside, so a face turned away from
      // the camera comes out the other way round.
      double area = 0;
      for (int i = 0; i < corners.length; i++) {
        final Offset a = corners[i];
        final Offset b = corners[(i + 1) % corners.length];
        area += a.dx * b.dy - b.dx * a.dy;
      }
      if (area <= 0 && !always) return;
      canvas.drawPath(
        Path()..addPolygon(corners, true),
        Paint()..color = color,
      );
    }

    /// From [back] to [front], [low] to [high], narrowing to [roof].
    void box(
      double back,
      double front,
      double half,
      double low,
      double high,
      double roof, {
      required Color top,
      required Color rear,
      required Color side,
    }) {
      final Offset bl = corner(back, -half, low);
      final Offset br = corner(back, half, low);
      final Offset fl = corner(front, -half, low);
      final Offset fr = corner(front, half, low);
      final Offset tbl = corner(back, -roof, high);
      final Offset tbr = corner(back, roof, high);
      final Offset tfl = corner(front, -roof, high);
      final Offset tfr = corner(front, roof, high);
      face(<Offset>[tfl, tbl, bl, fl], side);
      face(<Offset>[tbr, tfr, fr, br], side);
      face(<Offset>[tfr, tfl, fl, fr], rear);
      face(<Offset>[tfl, tfr, tbr, tbl], top);
      face(<Offset>[tbl, tbr, br, bl], rear);
    }

    face(
      <Offset>[
        corner(-2.2, -1.05, 0),
        corner(-2.2, 1.05, 0),
        corner(2.3, 1.05, 0),
        corner(2.3, -1.05, 0),
      ],
      dark.withValues(alpha: 0.45),
      always: true,
    );
    box(
      -2.1,
      2.1,
      0.95,
      0.18,
      0.82,
      0.9,
      top: color,
      rear: Color.lerp(color, dark, 0.3)!,
      side: Color.lerp(color, dark, 0.45)!,
    );
    box(
      -1.3,
      0.7,
      0.8,
      0.82,
      1.28,
      0.62,
      top: color,
      rear: Color.lerp(dark, color, 0.08)!,
      side: dark,
    );
  }

  @override
  bool shouldRepaint(DriveScenePainter old) =>
      old.atM != atM ||
      old.otherM != otherM ||
      old.lap != lap ||
      old.other != other ||
      old.palette != palette ||
      old.turns.length != turns.length ||
      old.nextTurns.length != nextTurns.length;
}
