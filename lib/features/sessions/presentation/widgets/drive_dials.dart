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

/// What a lap reads on the speed dial, its bars from 0 to 1. The revs are null
/// on a car that logged none.
typedef DialReading = ({
  String speed,
  double speedShare,
  double? rpm,
  double? rpmShare,
});

/// Speed as a figure inside an arc of it, with the revs on a bar underneath.
///
/// A compared lap has a second, thinner bar beside each, and its figures are in
/// its own colour. There is no red end on the revs, because nothing recorded
/// says where this engine's is.
class SpeedDial extends StatelessWidget {
  const SpeedDial({
    required this.reading,
    required this.unit,
    required this.top,
    required this.foot,
    this.other,
    super.key,
  });

  final DialReading reading;

  /// The compared lap's.
  final DialReading? other;
  final String unit;

  /// The speed at the end of the arc.
  final int top;

  /// See [footFor].
  final double foot;

  /// The end of a bar for a car that reached [peak]: the next whole [step]
  /// past it, so that the bar is never quite full.
  static int topFor(double peak, int step) =>
      (math.max(0, peak) ~/ step + 1) * step;

  /// The room under a dial, as a share of its width. Dials side by side are
  /// given the same, so that they are one size and their figures line up.
  static double footFor({required bool revs}) =>
      revs ? _figureRoom + _revRoom : _figureRoom;

  static const double _figureRoom = 0.15;
  static const double _revRoom = 0.14;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final DialReading? other = this.other;
    final double? rpmShare = reading.rpmShare;
    final Color ink = other == null ? palette.ink : palette.accent;
    final TextStyle? small = context.typography.bodySmall?.copyWith(
      color: palette.inkMuted,
    );
    final NumberFormat whole = NumberFormat.decimalPattern(strings.localeName);
    return _Dial(
      semanticLabel: reading.rpm == null
          ? strings.driveSpeedDial
          : strings.driveSpeedRpmDial,
      foot: foot,
      bar: rpmShare == null
          ? null
          : _RevPainter(
              share: rpmShare,
              otherShare: other?.rpmShare,
              track: palette.dataRest,
              color: ink,
              otherColor: palette.compareLap,
            ),
      figure: switch (reading.rpm) {
        null => null,
        final double rpm => _Figure(
          value: whole.format(rpm.round()),
          other: switch (other?.rpm) {
            null => null,
            final double rpm => whole.format(rpm.round()),
          },
          unit: strings.unitRpmShort,
        ),
      },
      child: CustomPaint(
        painter: _ArcPainter(
          share: reading.speedShare,
          otherShare: other?.speedShare,
          track: palette.dataRest,
          color: ink,
          otherColor: palette.compareLap,
        ),
        child: Stack(
          children: <Widget>[
            Align(
              alignment: const Alignment(-0.85, 1),
              child: _end('0', small),
            ),
            Align(
              alignment: const Alignment(0.85, 1),
              child: _end('$top', small),
            ),
            Center(
              child: FractionallySizedBox(
                widthFactor: other == null ? 0.64 : 0.58,
                heightFactor: 0.6,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        reading.speed,
                        style: AppTypography.numeric(
                          size: 46,
                          color: palette.ink,
                        ).copyWith(height: 1.05),
                      ),
                      Text(unit, style: small),
                      if (other != null)
                        Text(
                          strings.driveVersus(other.speed),
                          style: small?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: palette.compareLap,
                          ),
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

  static Widget _end(String text, TextStyle? style) => FractionallySizedBox(
    widthFactor: 0.2,
    heightFactor: 0.12,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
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
    required this.foot,
    super.key,
  });

  final DriveLap lap;
  final double seconds;

  /// The G at the outer ring.
  final double fullG;

  /// See [SpeedDial.footFor].
  final double foot;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _Dial(
      semanticLabel: strings.driveGMeter,
      foot: foot,
      figure: _Figure(
        value:
            lap.loadAt(seconds)?.distance.toStringAsFixed(2) ??
            strings.gpsValueUnknown,
        unit: strings.unitGShort,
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

/// A round instrument laid over the road, its [figure] on a line of its own
/// under it, where no width of figure can run into the scale.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.semanticLabel,
    required this.foot,
    required this.figure,
    required this.child,
    this.bar,
  });

  final String semanticLabel;
  final double foot;
  final Widget? figure;
  final CustomPainter? bar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel,
    child: AspectRatio(
      aspectRatio: 1 / (1 + foot),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) => Column(
          children: <Widget>[
            SizedBox.square(
              dimension: box.maxWidth,
              child: DecoratedBox(
                // The road's own ground, so its lines stop short of the figures.
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  shape: BoxShape.circle,
                ),
                child: child,
              ),
            ),
            Expanded(
              child: bar == null
                  ? const SizedBox()
                  : CustomPaint(painter: bar, size: Size.infinite),
            ),
            SizedBox(
              height: box.maxWidth * SpeedDial._figureRoom,
              // Two laps' revs may run a little wider than the dial.
              child: OverflowBox(
                maxWidth: box.maxWidth * 1.25,
                child: FittedBox(fit: BoxFit.scaleDown, child: figure),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.unit, this.other});

  final String value;

  /// The compared lap's.
  final String? other;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: value),
          if (other case final String other)
            TextSpan(
              text: ' ${context.strings.driveVersus(other)}',
              style: TextStyle(color: palette.compareLap),
            ),
          TextSpan(
            text: ' $unit',
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
      maxLines: 1,
      style: AppTypography.numeric(size: 16, color: palette.ink),
    );
  }
}

/// One lap's bar over its track, and the compared lap's thinner one inside it.
abstract class _BarsPainter extends CustomPainter {
  const _BarsPainter({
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

  /// Never quite nothing, so that a bar at zero still has a start.
  static double drawn(double share) => share.clamp(0.001, 1);

  static Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.share != share ||
      old.otherShare != otherShare ||
      old.track != track ||
      old.color != color ||
      old.otherColor != otherColor;
}

class _RevPainter extends _BarsPainter {
  const _RevPainter({
    required super.share,
    required super.otherShare,
    required super.track,
    required super.color,
    required super.otherColor,
  });

  static const double _width = 4;
  static const double _otherWidth = 3;

  @override
  void paint(Canvas canvas, Size size) {
    void bar(double y, double width, double share, Color color) {
      final double left = size.width * 0.04 + width / 2;
      canvas.drawLine(
        Offset(left, y),
        Offset(left + (size.width - left * 2) * _BarsPainter.drawn(share), y),
        _BarsPainter.stroke(color, width),
      );
    }

    // Nearer the dial than the figure, which it would otherwise underline.
    final double y = size.height * 0.4;
    final double? other = otherShare;
    if (other == null) {
      bar(y, _width, 1, track);
      bar(y, _width, share, color);
      return;
    }
    const double apart = (_width + _otherWidth) / 2 + AppSpacing.xxs;
    bar(y - apart / 2, _width, 1, track);
    bar(y - apart / 2, _width, share, color);
    bar(y + apart / 2, _otherWidth, 1, track);
    bar(y + apart / 2, _otherWidth, other, otherColor);
  }
}

class _ArcPainter extends _BarsPainter {
  const _ArcPainter({
    required super.share,
    required super.otherShare,
    required super.track,
    required super.color,
    required super.otherColor,
  });

  static const double _from = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.shortestSide / 2 - AppSpacing.xs;
    void arc(double radius, double width, double share, Color color) =>
        canvas.drawArc(
          Rect.fromCircle(center: size.center(Offset.zero), radius: radius),
          _from,
          _sweep * _BarsPainter.drawn(share),
          false,
          _BarsPainter.stroke(color, width),
        );
    arc(radius, 5, 1, track);
    arc(radius, 5, share, color);
    if (otherShare case final double other) {
      arc(radius - 9, 4, 1, track);
      arc(radius - 9, 4, other, otherColor);
    }
  }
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
    // Level with the arc beside it.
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
