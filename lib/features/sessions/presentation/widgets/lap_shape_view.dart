import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/lap_shape.dart';
import '../../application/lap_turns.dart';

/// The lap from straight above, coloured by [tones], with its turns numbered
/// and the car on it. Or one stretch of it, close up.
class LapShapeView extends StatelessWidget {
  const LapShapeView({
    required this.shape,
    required this.tones,
    required this.atM,
    required this.semanticLabel,
    this.turns = const <LapTurn>[],
    this.onTurn,
    this.stretch,
    super.key,
  });

  final LapShape shape;

  /// One per post of [shape].
  final List<LapTone> tones;

  /// How far into the lap the car is.
  final double atM;

  /// Numbered on the outside of each.
  final List<LapTurn> turns;
  final ValueChanged<LapTurn>? onTurn;

  /// The metres into the lap to show, from and to. Null shows all of it.
  final (double, double)? stretch;

  final String semanticLabel;

  /// How near a turn a tap must land.
  static const double _tapReach = 44;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final (int from, int to) = switch (stretch) {
            (final double a, final double b) => (
              shape.bracket(a).$1,
              shape.bracket(b).$1 + 1,
            ),
            null => (0, shape.posts.length - 1),
          };
          final LapFit fit = LapFit.of(
            shape.posts.sublist(from, to + 1),
            size: box.biggest,
            mayTurn: stretch == null,
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: onTurn == null || turns.isEmpty
                ? null
                : (TapUpDetails d) => _tapped(fit, d.localPosition),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Only the car moves from frame to frame.
                RepaintBoundary(
                  child: CustomPaint(
                    painter: LapShapePainter(
                      shape: shape,
                      tones: tones,
                      from: from,
                      to: to,
                      fit: fit,
                      turns: turns,
                      palette: palette,
                      width: stretch == null ? 5 : 7,
                      style: context.typography.labelSmall!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w700,
                      ),
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.3),
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _CarPainter(
                    at: fit.toScreen(shape.pointAt(atM)),
                    fill: palette.accent,
                    rim: palette.ink,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _tapped(LapFit fit, Offset at) {
    LapTurn? nearest;
    double best = _tapReach;
    for (final LapTurn turn in turns) {
      final double off =
          (fit.toScreen(shape.pointAt(turn.apexM)) - at).distance;
      if (off < best) {
        best = off;
        nearest = turn;
      }
    }
    if (nearest != null) onTurn!(nearest);
  }
}

/// The colour a stretch in [tone] is drawn in.
Color lapToneColor(AppPalette palette, LapTone tone) => switch (tone) {
  LapTone.lost => palette.danger,
  LapTone.gained => palette.success,
  LapTone.braking => palette.warning,
  LapTone.accelerating || LapTone.plain => palette.accent,
  LapTone.even || LapTone.steady => palette.inkFaint,
};

/// What the colours of [tones] mean.
class LapToneKey extends StatelessWidget {
  const LapToneKey({required this.tones, super.key});

  final List<LapTone> tones;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, LapTone tone) in tones.indexed) ...<Widget>[
          if (i > 0) const SizedBox(width: AppSpacing.md),
          Container(
            width: 14,
            height: 4,
            decoration: BoxDecoration(
              color: lapToneColor(palette, tone),
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.xs),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
          Text(
            switch (tone) {
              LapTone.lost => strings.playbackGapLost,
              LapTone.gained => strings.playbackGapGained,
              LapTone.even => strings.turnCostEven,
              LapTone.braking => strings.playbackBraking,
              LapTone.steady => strings.playbackSteady,
              LapTone.accelerating => strings.playbackAccelerating,
              LapTone.plain => '',
            },
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}

/// Lays some of the lap out to fill a panel, north up.
@immutable
class LapFit {
  const LapFit._({
    required this.scale,
    required this.shift,
    required this.onSide,
  });

  factory LapFit.of(
    List<Offset> posts, {
    required Size size,
    bool mayTurn = false,
  }) {
    LapFit lay({required bool onSide}) {
      double left = double.infinity;
      double top = double.infinity;
      double right = double.negativeInfinity;
      double bottom = double.negativeInfinity;
      for (final Offset post in posts) {
        final Offset p = _lay(post, onSide);
        left = math.min(left, p.dx);
        right = math.max(right, p.dx);
        top = math.min(top, p.dy);
        bottom = math.max(bottom, p.dy);
      }
      final double scale = math.min(
        math.max(1, size.width - _edge * 2) / math.max(1, right - left),
        math.max(1, size.height - _edge * 2) / math.max(1, bottom - top),
      );
      return LapFit._(
        scale: scale,
        shift:
            size.center(Offset.zero) -
            Offset(left + right, top + bottom) / 2 * scale,
        onSide: onSide,
      );
    }

    final LapFit upright = lay(onSide: false);
    if (!mayTurn) return upright;
    final LapFit onSide = lay(onSide: true);
    return onSide.scale > upright.scale * _worthTurning ? onSide : upright;
  }

  /// Room around the edge for the turn numbers.
  static const double _edge = 26;

  /// How much larger a lap must come out to be laid on its side: enough that
  /// a tall track is readable, and one that nearly fits stays north up.
  static const double _worthTurning = 1.35;

  final double scale;
  final Offset shift;

  /// Turned a quarter, so north is to the right.
  final bool onSide;

  static Offset _lay(Offset p, bool onSide) => onSide ? Offset(-p.dy, p.dx) : p;

  Offset toScreen(Offset post) => _lay(post, onSide) * scale + shift;

  @override
  bool operator ==(Object other) =>
      other is LapFit &&
      other.scale == scale &&
      other.shift == shift &&
      other.onSide == onSide;

  @override
  int get hashCode => Object.hash(scale, shift, onSide);
}

@visibleForTesting
class LapShapePainter extends CustomPainter {
  const LapShapePainter({
    required this.shape,
    required this.tones,
    required this.from,
    required this.to,
    required this.fit,
    required this.turns,
    required this.palette,
    required this.width,
    required this.style,
    required this.textScaler,
  });

  final LapShape shape;
  final List<LapTone> tones;

  /// The first and last posts drawn.
  final int from;
  final int to;
  final LapFit fit;
  final List<LapTurn> turns;
  final AppPalette palette;
  final double width;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> line = <Offset>[
      for (int i = from; i <= to; i++) fit.toScreen(shape.posts[i]),
    ];
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(
      Path()..addPolygon(line, false),
      stroke(palette.hairline, width * 2),
    );
    int start = 0;
    for (int i = 1; i < line.length; i++) {
      final LapTone tone = tones[from + start];
      if (i < line.length - 1 && tones[from + i] == tone) continue;
      canvas.drawPath(
        Path()..addPolygon(line.sublist(start, i + 1), false),
        stroke(
          lapToneColor(palette, tone),
          // Orange and blue are close in brightness, so width says it too.
          palette.colorSafe && tone == LapTone.lost ? width * 1.6 : width,
        ),
      );
      start = i;
    }
    _paintTurns(canvas, size, line);
  }

  /// Each turn's number on the outside of it, or inside where that is taken.
  /// Left out where there is room for neither.
  void _paintTurns(Canvas canvas, Size size, List<Offset> line) {
    final List<Rect> taken = <Rect>[];
    for (final LapTurn turn in turns) {
      final (int i, double t) = shape.bracket(turn.apexM);
      final Offset at = Offset.lerp(line[i], line[i + 1], t)!;
      final Offset chord =
          (line[math.max(0, i - 10)] +
              line[math.min(line.length - 1, i + 11)]) /
          2;
      final Offset out = at - chord;
      final Offset way = out.distance < 0.5
          ? const Offset(0, 1)
          : out / out.distance;
      final TextPainter text = TextPainter(
        text: TextSpan(text: '${turn.number}', style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      for (final double side in <double>[1, -1]) {
        final Rect box = Rect.fromCenter(
          center: at + way * side * (width + 4 + text.height / 2),
          width: text.width,
          height: text.height,
        );
        // The line's height leaves room over and under a figure.
        final Rect clear = Rect.fromCenter(
          center: box.center,
          width: box.width + 2,
          height: box.height - 5,
        );
        if (!(Offset.zero & size).contains(box.center) ||
            taken.any((Rect other) => other.overlaps(clear)) ||
            line.any(clear.contains)) {
          continue;
        }
        taken.add(clear);
        text.paint(canvas, box.topLeft);
        break;
      }
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(LapShapePainter old) =>
      old.shape != shape ||
      old.tones != tones ||
      old.from != from ||
      old.to != to ||
      old.fit != fit ||
      old.turns.length != turns.length ||
      old.palette != palette ||
      old.textScaler != textScaler;
}

class _CarPainter extends CustomPainter {
  const _CarPainter({required this.at, required this.fill, required this.rim});

  final Offset at;
  final Color fill;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawCircle(at, 7, Paint()..color = fill)
      ..drawCircle(
        at,
        7,
        Paint()
          ..color = rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_CarPainter old) =>
      old.at != at || old.fill != fill || old.rim != rim;
}
