import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/drive_line.dart';
import '../../application/lap_analysis.dart';

/// One reading, or both laps' side by side with the unit said once.
class DrivePair extends StatelessWidget {
  const DrivePair({
    required this.value,
    required this.other,
    required this.unit,
    required this.size,
    this.quiet = false,
    super.key,
  });

  final String value;

  /// The compared lap's. Null without one.
  final String? other;
  final String unit;
  final double size;

  /// Under a dial, where a lone reading is a caption rather than a figure.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? other = this.other;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: value),
          if (other != null)
            TextSpan(
              text: '  $other',
              style: TextStyle(color: palette.compareLap),
            ),
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
        ],
      ),
      maxLines: 1,
      style: AppTypography.numeric(
        size: size,
        color: other != null
            ? palette.accent
            : quiet
            ? palette.inkMuted
            : palette.ink,
      ),
    );
  }
}

/// Speed as a figure inside an arc of revs, or of speed on a car that logged
/// none.
///
/// The arc is full at the most either lap reached. There is no red end on it:
/// nothing recorded says where this engine's is.
class SpeedDial extends StatelessWidget {
  const SpeedDial({
    required this.speed,
    required this.unit,
    required this.share,
    this.rpm,
    this.otherSpeed,
    this.otherShare,
    this.otherRpm,
    super.key,
  });

  final String speed;
  final String unit;

  /// How far round the arc is, 0 to 1.
  final double share;

  /// Null leaves the revs out.
  final double? rpm;

  final String? otherSpeed;
  final double? otherShare;
  final double? otherRpm;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? otherSpeed = this.otherSpeed;
    final double? rpm = this.rpm;
    final double? otherRpm = this.otherRpm;
    final NumberFormat whole = NumberFormat.decimalPattern(
      context.strings.localeName,
    );
    final String unknown = context.strings.gpsValueUnknown;
    TextStyle figure(Color color) => AppTypography.numeric(
      size: otherSpeed == null ? 34 : 24,
      color: color,
    ).copyWith(height: 1.1);
    return _Dial(
      semanticLabel: rpm == null
          ? context.strings.driveSpeedDial
          : context.strings.driveSpeedRpmDial,
      painter: _ArcPainter(
        share: share,
        otherShare: otherShare,
        track: palette.hairline,
        color: palette.accent,
        otherColor: palette.compareLap,
      ),
      inside: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            speed,
            style: figure(otherSpeed == null ? palette.ink : palette.accent),
          ),
          if (otherSpeed != null)
            Text(otherSpeed, style: figure(palette.compareLap)),
          Text(
            unit,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
      caption: rpm == null
          ? null
          : DrivePair(
              value: whole.format(rpm.round()),
              other: otherSpeed == null
                  ? null
                  : otherRpm == null
                  ? unknown
                  : whole.format(otherRpm.round()),
              unit: context.strings.unitRpmShort,
              size: 14,
              quiet: true,
            ),
    );
  }
}

/// The load on the car, forward at the top as on the grip plot: where it is
/// now, the last few seconds, and everywhere the lap went.
class GMeter extends StatelessWidget {
  const GMeter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    this.other,
    this.otherSeconds = 0,
    super.key,
  });

  final DriveLap lap;
  final double seconds;

  /// The G at the outer ring.
  final double fullG;

  final DriveLap? other;
  final double otherSeconds;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final DriveLap? other = this.other;
    String total(DriveLap lap, double seconds) =>
        lap.loadAt(seconds)?.distance.toStringAsFixed(2) ??
        context.strings.gpsValueUnknown;
    return _Dial(
      semanticLabel: context.strings.driveGMeter,
      painter: _GPainter(
        lap: lap,
        seconds: seconds,
        fullG: fullG,
        other: other,
        otherSeconds: otherSeconds,
        palette: palette,
      ),
      caption: DrivePair(
        value: total(lap, seconds),
        other: other == null ? null : total(other, otherSeconds),
        unit: context.strings.unitGShort,
        size: 14,
        quiet: true,
      ),
    );
  }
}

class _Dial extends StatelessWidget {
  const _Dial({
    required this.semanticLabel,
    required this.painter,
    this.inside,
    this.caption,
  });

  final String semanticLabel;
  final CustomPainter painter;
  final Widget? inside;
  final Widget? caption;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel,
    child: Column(
      children: <Widget>[
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(
              painter: painter,
              child: inside == null
                  ? null
                  : LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints box) =>
                          Padding(
                            padding: EdgeInsets.all(box.maxWidth * 0.2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: inside,
                            ),
                          ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // Held open without one, so two dials keep one size.
        FittedBox(
          fit: BoxFit.scaleDown,
          child:
              caption ??
              const DrivePair(value: '', other: null, unit: '', size: 14),
        ),
      ],
    ),
  );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.share,
    required this.otherShare,
    required this.track,
    required this.color,
    required this.otherColor,
  });

  final double share;
  final double? otherShare;
  final Color track;
  final Color color;
  final Color otherColor;

  static const double _from = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - 4;
    void arc(double r, double share, Color color, double width) =>
        canvas.drawArc(
          Rect.fromCircle(center: centre, radius: r),
          _from,
          // A dot rather than nothing at zero, so the arc has a start.
          _sweep * share.clamp(0.001, 1),
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
    arc(radius, 1, track, 7);
    arc(radius, share, color, 7);
    if (otherShare case final double other) {
      arc(radius - 9, other, otherColor, 5);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.share != share ||
      old.otherShare != otherShare ||
      old.track != track ||
      old.color != color ||
      old.otherColor != otherColor;
}

class _GPainter extends CustomPainter {
  const _GPainter({
    required this.lap,
    required this.seconds,
    required this.fullG,
    required this.other,
    required this.otherSeconds,
    required this.palette,
  });

  final DriveLap lap;
  final double seconds;
  final double fullG;
  final DriveLap? other;
  final double otherSeconds;
  final AppPalette palette;

  static const double _trailS = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - 2;
    Offset at(Offset g) => centre + Offset(g.dx, -g.dy) * (radius / fullG);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final Paint ring = stroke(palette.hairline, 1.5);
    canvas
      ..drawCircle(centre, radius, ring)
      ..drawCircle(centre, radius / 2, ring)
      ..drawLine(
        centre.translate(-radius, 0),
        centre.translate(radius, 0),
        stroke(palette.hairline, 1),
      )
      ..drawLine(
        centre.translate(0, -radius),
        centre.translate(0, radius),
        stroke(palette.hairline, 1),
      )
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: centre, radius: radius + 2)),
      )
      ..drawPath(
        Path()..addPolygon(<Offset>[
          for (final Offset g in lap.loadTrace) at(g),
        ], false),
        stroke(palette.inkFaint.withValues(alpha: 0.35), 1.2),
      );
    void trail(DriveLap lap, double seconds, Color color) {
      final List<Offset>? loads = lap.loads;
      final Offset? now = lap.loadAt(seconds);
      if (loads == null || now == null) return;
      final List<double> times = lap.elapsedS;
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
        stroke(color, 1.8),
      );
    }

    void dot(DriveLap lap, double seconds, Color color, double r) {
      final Offset? now = lap.loadAt(seconds);
      if (now == null) return;
      final Offset p = at(now);
      canvas
        ..drawCircle(p, r + 2, Paint()..color = palette.canvas)
        ..drawCircle(p, r, Paint()..color = color);
    }

    final DriveLap? other = this.other;
    if (other != null) trail(other, otherSeconds, palette.compareLap);
    trail(lap, seconds, palette.accent);
    canvas.restore();
    if (other != null) dot(other, otherSeconds, palette.compareLap, 5);
    dot(lap, seconds, palette.accent, 6);
  }

  @override
  bool shouldRepaint(_GPainter old) =>
      old.seconds != seconds ||
      old.otherSeconds != otherSeconds ||
      old.lap != lap ||
      old.other != other ||
      old.fullG != fullG ||
      old.palette != palette;
}
