import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';

/// A turn on a graph's time axis: the slow part of it, in seconds.
typedef LaneTurn = ({int number, double fromS, double toS});

/// What a lap's lanes are read against: its turns, and a scale up the side.
@immutable
class LaneGuide {
  const LaneGuide({
    required this.turns,
    this.onTurn,
    this.before = const <LaneTurn>[],
    this.after = const <LaneTurn>[],
  });

  final List<LaneTurn> turns;

  /// The turns of the laps either side, on this lap's clock.
  final List<LaneTurn> before;
  final List<LaneTurn> after;

  List<LaneTurn> get all => <LaneTurn>[...before, ...turns, ...after];

  /// Called with the number of the turn tapped in the strip over the lanes.
  final ValueChanged<int>? onTurn;

  /// Beside the plots: the scale on the left, the page's edge on the right.
  static const double left = 48;
  static const double right = AppSpacing.gutter;
}

/// The turns' numbers over the lanes, each above its own band.
class LaneTurnStrip extends StatelessWidget {
  const LaneTurnStrip({
    required this.guide,
    required this.startS,
    required this.endS,
    super.key,
  });

  static const double _height = 28;

  static double heightFor(TextScaler scaler) =>
      math.max(_height, scaler.scale(13) * 1.3 + AppSpacing.sm);

  final LaneGuide guide;
  final double startS;
  final double endS;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = context.typography.labelSmall!.copyWith(
      color: context.palette.ink,
      fontWeight: FontWeight.w600,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.maxWidth - LaneGuide.left - LaneGuide.right;
        double x(double atS) =>
            LaneGuide.left + (atS - startS) / (endS - startS) * width;
        double middle(LaneTurn turn) => x((turn.fromS + turn.toS) / 2);
        final List<LaneTurn> shown = <LaneTurn>[
          for (final LaneTurn turn in guide.turns)
            if (turn.toS > startS && turn.fromS < endS) turn,
        ];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: guide.onTurn == null || shown.isEmpty
              ? null
              : (TapUpDetails d) {
                  LaneTurn nearest = shown.first;
                  for (final LaneTurn turn in shown) {
                    if ((middle(turn) - d.localPosition.dx).abs() <
                        (middle(nearest) - d.localPosition.dx).abs()) {
                      nearest = turn;
                    }
                  }
                  guide.onTurn!(nearest.number);
                },
          child: SizedBox(
            height: heightFor(scaler),
            child: CustomPaint(
              painter: _StripPainter(
                // Placed for the whole lap, on screen or not, so that none
                // comes or goes for want of room while the lanes run past.
                labels: turnLabelsAlong(
                  <(int, double)>[
                    for (final LaneTurn turn in guide.all)
                      (turn.number, middle(turn)),
                  ],
                  widthOf: (String text) {
                    final TextPainter painter = TextPainter(
                      text: TextSpan(text: text, style: style),
                      textDirection: TextDirection.ltr,
                      textScaler: scaler,
                    )..layout();
                    final double width = painter.width;
                    painter.dispose();
                    return width;
                  },
                ),
                style: style,
                textScaler: scaler,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The turns' numbers and where each goes. They count up, so one with no room
/// beside the last is left out rather than squeezed in.
List<(String, double)> turnLabelsAlong(
  List<(int, double)> turns, {
  required double Function(String) widthOf,
}) {
  const double apart = 5;
  final List<(String, double)> labels = <(String, double)>[];
  double clearFrom = double.negativeInfinity;
  for (final (int number, double at) in turns) {
    final String text = '$number';
    final double half = widthOf(text) / 2;
    if (at - half < clearFrom) continue;
    labels.add((text, at));
    clearFrom = at + half + apart;
  }
  return labels;
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.labels,
    required this.style,
    required this.textScaler,
  });

  final List<(String, double)> labels;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final (String label, double at) in labels) {
      if (at < LaneGuide.left - AppSpacing.md || at > size.width) continue;
      final TextPainter text = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      text.paint(
        canvas,
        Offset(at - text.width / 2, size.height - text.height),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      !listEquals(old.labels, labels) ||
      old.style != style ||
      old.textScaler != textScaler;
}

/// Round values between [low] and [high] to rule a graph at: no more than
/// [most] of them, and always one.
List<double> laneTicks(double low, double high, {required int most}) {
  final double span = high - low;
  if (span <= 0 || !span.isFinite) return <double>[low];
  double decade = math
      .pow(10, (math.log(span) / math.ln10).floor() - 2)
      .toDouble();
  while (true) {
    for (final double step in <double>[decade, decade * 2, decade * 5]) {
      final int from = (low / step - 1e-6).ceil();
      final int to = (high / step + 1e-6).floor();
      final int count = to - from + 1;
      if (count > most) continue;
      if (count < 1) return <double>[(low + high) / 2];
      return <double>[for (int i = from; i <= to; i++) i * step];
    }
    decade *= 10;
  }
}

/// A lane's turns as bands, and its scale: ruled lines with a value on each.
class LaneBackdropPainter extends CustomPainter {
  const LaneBackdropPainter({
    required this.turns,
    required this.startS,
    required this.endS,
    required this.low,
    required this.high,
    required this.signed,
    required this.band,
    required this.rule,
    required this.zero,
    required this.style,
    required this.textScaler,
  });

  factory LaneBackdropPainter.of(
    BuildContext context, {
    required LaneGuide guide,
    required double startS,
    required double endS,
    required double low,
    required double high,
    bool signed = false,
  }) {
    final AppPalette palette = context.palette;
    return LaneBackdropPainter(
      turns: guide.all,
      startS: startS,
      endS: endS,
      low: low,
      high: high,
      signed: signed,
      band: palette.quietFill,
      rule: palette.hairline,
      zero: palette.inkFaint,
      style: context.typography.labelSmall!.copyWith(
        fontSize: 11,
        color: palette.inkMuted,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
    );
  }

  final List<LaneTurn> turns;
  final double startS;
  final double endS;

  /// The values at the bottom and top, as printed.
  final double low;
  final double high;

  /// Gives values over zero a plus, as a gap needs.
  final bool signed;
  final Color band;
  final Color rule;
  final Color zero;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final double right = size.width - LaneGuide.right;
    final double width = right - LaneGuide.left;
    double x(double atS) =>
        (LaneGuide.left + (atS - startS) / (endS - startS) * width).clamp(
          LaneGuide.left,
          right,
        );
    for (final LaneTurn turn in turns) {
      if (turn.toS <= startS || turn.fromS >= endS) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x(turn.fromS), 0, x(turn.toS), size.height),
          const Radius.circular(AppRadii.xs),
        ),
        Paint()..color = band,
      );
    }

    final List<double> ticks = laneTicks(
      low,
      high,
      most: (size.height / 18).floor().clamp(2, 5),
    );
    final double step = ticks.length < 2 ? high - low : ticks[1] - ticks[0];
    final int decimals = step >= 1
        ? 0
        : (-math.log(step) / math.ln10 - 1e-9).ceil().clamp(0, 3);
    for (final double tick in ticks) {
      final double y =
          size.height - 2 - (tick - low) / (high - low) * (size.height - 4);
      final bool level = tick.abs() < step / 1000;
      canvas.drawLine(
        Offset(LaneGuide.left, y),
        Offset(right, y),
        Paint()
          ..color = level ? zero : rule
          ..strokeWidth = 1,
      );
      final String figure = tick.abs().toStringAsFixed(decimals);
      final TextPainter text = TextPainter(
        text: TextSpan(
          text: level
              ? '0'
              : tick < 0
              ? '−$figure'
              : signed
              ? '+$figure'
              : figure,
          style: style,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      text.paint(
        canvas,
        Offset(
          LaneGuide.left - AppSpacing.sm - text.width,
          (y - text.height / 2).clamp(
            -text.height / 4,
            size.height - text.height * 0.75,
          ),
        ),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(LaneBackdropPainter old) =>
      !listEquals(old.turns, turns) ||
      old.startS != startS ||
      old.endS != endS ||
      old.low != low ||
      old.high != high ||
      old.band != band ||
      old.style != style ||
      old.textScaler != textScaler;
}

/// Where a lap's line is at the playhead: how far up its lane, 0 to 1.
typedef LaneDot = ({double at, Color color});

class LanePlayheadPainter extends CustomPainter {
  const LanePlayheadPainter({
    required this.share,
    required this.dots,
    required this.ink,
    required this.ring,
  });

  /// How far across the plot, 0 to 1.
  final double share;
  final List<LaneDot> dots;
  final Color ink;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final double x =
        LaneGuide.left +
        share.clamp(0, 1) * (size.width - LaneGuide.left - LaneGuide.right);
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = ink
        ..strokeWidth = 1.5,
    );
    for (final LaneDot dot in dots) {
      final Offset at = Offset(
        x,
        size.height - 2 - dot.at.clamp(0, 1) * (size.height - 4),
      );
      canvas
        ..drawCircle(at, 6, Paint()..color = ring)
        ..drawCircle(at, 4, Paint()..color = dot.color);
    }
  }

  @override
  bool shouldRepaint(LanePlayheadPainter old) =>
      old.share != share ||
      old.ink != ink ||
      old.ring != ring ||
      !listEquals(old.dots, dots);
}
