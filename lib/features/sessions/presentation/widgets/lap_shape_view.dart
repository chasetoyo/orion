import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/lap_shape.dart';
import '../../application/lap_turns.dart';

/// How one post of a [LapShape] is drawn.
typedef LapInk = ({Color color, bool wide});

/// The lap from straight above, with its turns numbered and the car on it.
///
/// Zoomed in, the car holds still in the middle and the track runs under it.
class LapShapeView extends StatefulWidget {
  const LapShapeView({
    required this.shape,
    required this.inks,
    required this.atM,
    required this.semanticLabel,
    this.zoom = 0,
    this.closeM = 300,
    this.turns = const <LapTurn>[],
    this.onTurn,
    this.frame,
    super.key,
  });

  final LapShape shape;

  /// The lap the panel is laid out for, when it is not [shape]: one lap giving
  /// way to the next must not move the track.
  final LapShape? frame;

  /// One per post of [shape]. The same list while the colours are the same.
  final List<LapInk> inks;

  /// How far into the lap the car is.
  final double atM;

  /// From the whole lap at 0 to the ground around the car at 1.
  final double zoom;

  /// The metres of ground across the panel's short side when zoomed in.
  final double closeM;

  /// Numbered on the outside of each.
  final List<LapTurn> turns;
  final ValueChanged<LapTurn>? onTurn;

  final String semanticLabel;

  @override
  State<LapShapeView> createState() => _LapShapeViewState();
}

class _LapShapeViewState extends State<LapShapeView> {
  /// How near a turn a tap must land.
  static const double _tapReach = 44;

  /// Zooming in on a short lap still brings it closer by this much.
  static const double _leastZoom = 1.6;

  /// The whole lap in the panel, kept because finding it reads every post.
  (LapShape, Size, LapFit)? _whole;

  LapFit _wholeIn(Size size) {
    final LapShape frame = widget.frame ?? widget.shape;
    final (LapShape, Size, LapFit)? held = _whole;
    if (held != null && held.$1 == frame && held.$2 == size) {
      return held.$3;
    }
    final LapFit fit = LapFit.of(frame.posts, size: size, mayTurn: true);
    _whole = (frame, size, fit);
    return fit;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final LapShapeView(:LapShape shape, :double zoom) = widget;
    return Semantics(
      label: widget.semanticLabel,
      image: true,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final Size size = box.biggest;
          final LapFit whole = _wholeIn(size);
          final Offset post = shape.pointAt(widget.atM);
          final double close = math.max(
            whole.scale * _leastZoom,
            size.shortestSide / widget.closeM,
          );
          final LapFit fit = whole.at(
            whole.scale * math.pow(close / whole.scale, zoom),
          );
          final Offset car = Offset.lerp(
            whole.toScreen(post),
            size.center(Offset.zero),
            zoom,
          )!;
          // The track is painted once and slid about, so following the car
          // does not draw it again on every frame.
          final Offset slide = zoom == 0
              ? whole.shift
              : car - fit.toScreen(post);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: widget.onTurn == null || widget.turns.isEmpty
                ? null
                : (TapUpDetails d) => _tapped(fit, d.localPosition - slide),
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Transform.translate(
                    offset: slide,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: LapShapePainter(
                          shape: shape,
                          inks: widget.inks,
                          fit: fit,
                          within: zoom == 0 ? -slide & size : null,
                          turns: widget.turns,
                          palette: palette,
                          width: 5 + 3 * zoom,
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
                  ),
                  CustomPaint(
                    painter: _CarPainter(
                      at: car,
                      fill: palette.accent,
                      rim: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _tapped(LapFit fit, Offset at) {
    LapTurn? nearest;
    double best = _tapReach;
    for (final LapTurn turn in widget.turns) {
      final double off =
          (fit.toScreen(widget.shape.pointAt(turn.apexM)) - at).distance;
      if (off < best) {
        best = off;
        nearest = turn;
      }
    }
    if (nearest != null) widget.onTurn!(nearest);
  }
}

/// The colour a stretch in [tone] is drawn in.
Color lapToneColor(AppPalette palette, LapTone tone) => switch (tone) {
  LapTone.lost => palette.danger,
  LapTone.gained => palette.success,
  LapTone.even => palette.inkFaint,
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

  /// This way up at [scale], with the first post at the origin.
  LapFit at(double scale) =>
      LapFit._(scale: scale, shift: Offset.zero, onSide: onSide);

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
    required this.inks,
    required this.fit,
    required this.within,
    required this.turns,
    required this.palette,
    required this.width,
    required this.style,
    required this.textScaler,
  });

  final LapShape shape;
  final List<LapInk> inks;
  final LapFit fit;

  /// Where a turn's number must fit. Null puts them all in.
  final Rect? within;
  final List<LapTurn> turns;
  final AppPalette palette;
  final double width;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> line = <Offset>[
      for (final Offset post in shape.posts) fit.toScreen(post),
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
      final LapInk ink = inks[start];
      if (i < line.length - 1 && inks[i] == ink) continue;
      canvas.drawPath(
        Path()..addPolygon(line.sublist(start, i + 1), false),
        stroke(ink.color, ink.wide ? width * 1.6 : width),
      );
      start = i;
    }
    _paintTurns(canvas, line);
  }

  /// Each turn's number on the outside of it, or inside where that is taken.
  /// Left out where there is room for neither.
  void _paintTurns(Canvas canvas, List<Offset> line) {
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
        if (!(within?.contains(box.center) ?? true) ||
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
      !identical(old.inks, inks) ||
      old.fit != fit ||
      old.within != within ||
      old.width != width ||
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
