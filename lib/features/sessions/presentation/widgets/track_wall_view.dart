import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/lap_turns.dart';
import '../../application/track_wall.dart';

/// One channel standing up around the track, so a reading and the corner it
/// happened in are seen in one place. Dragging sideways turns it.
class TrackWallView extends StatefulWidget {
  const TrackWallView({
    required this.path,
    required this.wall,
    required this.isGap,
    required this.atM,
    required this.reading,
    required this.low,
    required this.high,
    required this.turns,
    required this.semanticLabel,
    super.key,
  });

  final WallPath path;
  final TrackWall wall;

  /// Coloured by time lost and gained rather than low to high.
  final bool isGap;

  /// How far into the lap the car is.
  final double atM;

  /// The value at the car, on a tag above it.
  final String reading;

  /// What the ends of the colour key are called.
  final String low;
  final String high;

  final List<LapTurn> turns;

  final String semanticLabel;

  @override
  State<TrackWallView> createState() => _TrackWallViewState();
}

class _TrackWallViewState extends State<TrackWallView> {
  /// Another lap of the same track keeps the way the driver turned it.
  late double _yaw = widget.path.broadside;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextStyle label = context.typography.bodySmall!.copyWith(
      color: palette.inkMuted,
    );
    return Semantics(
      label: '${widget.semanticLabel}, ${widget.reading}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (DragUpdateDetails d) =>
            setState(() => _yaw -= d.delta.dx * 0.009),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final WallCamera camera = WallCamera.fit(
                    widget.path.posts,
                    yaw: _yaw,
                    size: box.biggest,
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      // Only the car moves from frame to frame.
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _WallPainter(
                            path: widget.path,
                            wall: widget.wall,
                            camera: camera,
                            turns: widget.turns,
                            isGap: widget.isGap,
                            palette: palette,
                            style: label.copyWith(
                              color: palette.ink,
                              fontWeight: FontWeight.w700,
                            ),
                            textScaler: MediaQuery.textScalerOf(context),
                          ),
                        ),
                      ),
                      CustomPaint(
                        painter: _CarPainter(
                          path: widget.path,
                          wall: widget.wall,
                          camera: camera,
                          atM: widget.atM,
                          reading: widget.reading,
                          palette: palette,
                          textScaler: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(widget.low, style: label),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: 48,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                      gradient: LinearGradient(
                        colors: widget.isGap
                            ? <Color>[
                                palette.success,
                                palette.hairline,
                                palette.danger,
                              ]
                            : <Color>[
                                palette.channelRampCool,
                                palette.channelRampMid,
                                palette.channelRampHot,
                              ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(widget.high, style: label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays the track on the ground, turned by a yaw and seen from above at a
/// slant, and fits it to the panel at every turn of it.
@immutable
class WallCamera {
  const WallCamera._({
    required this.yaw,
    required this.scale,
    required this.shift,
    required this.wallHeight,
  });

  factory WallCamera.fit(
    List<Offset> posts, {
    required double yaw,
    required Size size,
  }) {
    double left = double.infinity;
    double top = double.infinity;
    double right = double.negativeInfinity;
    double bottom = double.negativeInfinity;
    for (final Offset post in posts) {
      final Offset p = _lay(post, yaw);
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      top = math.min(top, p.dy);
      bottom = math.max(bottom, p.dy);
    }
    final double wallHeight = size.height * 0.28;
    final double scale = math.min(
      math.max(1, size.width - _side * 2) / math.max(1, right - left),
      math.max(1, size.height - wallHeight - _above - _below) /
          math.max(1, bottom - top),
    );
    final Offset middle = Offset(left + right, top + bottom) / 2;
    return WallCamera._(
      yaw: yaw,
      scale: scale,
      wallHeight: wallHeight,
      shift:
          Offset(
            size.width / 2,
            (size.height + wallHeight + _above - _below) / 2,
          ) -
          middle * scale,
    );
  }

  /// Room at the edges for the turn names.
  static const double _side = 36;
  static const double _above = 8;
  static const double _below = 22;

  /// How much the slant flattens the ground.
  static const double _slant = 0.6;

  final double yaw;
  final double scale;
  final Offset shift;

  /// The tallest a wall stands.
  final double wallHeight;

  static Offset _lay(Offset p, double yaw) => Offset(
    p.dx * math.cos(yaw) - p.dy * math.sin(yaw),
    (p.dx * math.sin(yaw) + p.dy * math.cos(yaw)) * _slant,
  );

  Offset toScreen(Offset post) => _lay(post, yaw) * scale + shift;

  @override
  bool operator ==(Object other) =>
      other is WallCamera &&
      other.yaw == yaw &&
      other.scale == scale &&
      other.shift == shift &&
      other.wallHeight == wallHeight;

  @override
  int get hashCode => Object.hash(yaw, scale, shift, wallHeight);
}

class _WallPainter extends CustomPainter {
  const _WallPainter({
    required this.path,
    required this.wall,
    required this.camera,
    required this.turns,
    required this.isGap,
    required this.palette,
    required this.style,
    required this.textScaler,
  });

  final WallPath path;
  final TrackWall wall;
  final WallCamera camera;
  final List<LapTurn> turns;
  final bool isGap;
  final AppPalette palette;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> ground = <Offset>[
      for (final Offset post in path.posts) camera.toScreen(post),
    ];
    canvas.drawPath(
      Path()..addPolygon(ground, false),
      Paint()
        ..color = palette.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Farthest first, so the near side of the track stands in front.
    final List<int> order = <int>[for (int i = 0; i + 1 < ground.length; i++) i]
      ..sort(
        (int a, int b) => math
            .max(ground[a].dy, ground[a + 1].dy)
            .compareTo(math.max(ground[b].dy, ground[b + 1].dy)),
      );
    for (final int i in order) {
      final double? tone = wall.posts[i].tone;
      if (tone == null || wall.posts[i + 1].tone == null) continue;
      final Offset a = ground[i];
      final Offset b = ground[i + 1];
      final Offset upA = a.translate(0, -_tall(i));
      final Offset upB = b.translate(0, -_tall(i + 1));
      final Color color = _color(tone);
      canvas
        ..drawPath(
          Path()..addPolygon(<Offset>[a, b, upB, upA], true),
          Paint()..color = color.withValues(alpha: 0.8),
        )
        ..drawLine(
          upA,
          upB,
          Paint()
            ..color = color
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
    }
    _paintTurns(canvas, size, ground);
  }

  double _tall(int post) => wall.posts[post].height * camera.wallHeight;

  Color _color(double tone) {
    if (isGap) return tone > 0 ? palette.danger : palette.success;
    return tone < 0.5
        ? Color.lerp(palette.channelRampCool, palette.channelRampMid, tone * 2)!
        : Color.lerp(
            palette.channelRampMid,
            palette.channelRampHot,
            tone * 2 - 1,
          )!;
  }

  /// Each turn's name on the outside of it, less any that would land on
  /// another.
  void _paintTurns(Canvas canvas, Size size, List<Offset> ground) {
    final List<Rect> taken = <Rect>[];
    for (final LapTurn turn in turns) {
      final (int i, double t) = path.bracket(turn.apexM);
      final Offset at = Offset.lerp(ground[i], ground[i + 1], t)!;
      final Offset chord =
          (ground[math.max(0, i - 3)] +
              ground[math.min(ground.length - 1, i + 4)]) /
          2;
      final Offset out = at - chord;
      final Offset way = out.distance < 0.5
          ? const Offset(0, 1)
          : out / out.distance;
      final String name = 'T${turn.number}';
      final TextPainter halo = _text(
        name,
        style.copyWith(
          foreground: Paint()
            ..color = palette.canvas
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeJoin = StrokeJoin.round,
        ),
      );
      final TextPainter text = _text(name, style);
      final Rect box = Rect.fromCenter(
        center: at + way * (12 + text.width / 2),
        width: text.width,
        height: text.height,
      );
      if ((Offset.zero & size).contains(box.center) &&
          !taken.any((Rect other) => other.overlaps(box))) {
        taken.add(box);
        halo.paint(canvas, box.topLeft);
        text.paint(canvas, box.topLeft);
      }
      halo.dispose();
      text.dispose();
    }
  }

  TextPainter _text(String value, TextStyle style) => TextPainter(
    text: TextSpan(text: value, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_WallPainter old) =>
      old.path != path ||
      old.wall != wall ||
      old.camera != camera ||
      old.turns.length != turns.length ||
      old.isGap != isGap ||
      old.palette != palette;
}

/// The car, and its reading on a pole that clears the wall.
class _CarPainter extends CustomPainter {
  const _CarPainter({
    required this.path,
    required this.wall,
    required this.camera,
    required this.atM,
    required this.reading,
    required this.palette,
    required this.textScaler,
  });

  final WallPath path;
  final TrackWall wall;
  final WallCamera camera;
  final double atM;
  final String reading;
  final AppPalette palette;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final (int i, double t) = path.bracket(atM);
    final Offset at = camera.toScreen(
      Offset.lerp(path.posts[i], path.posts[i + 1], t)!,
    );
    final TextPainter text = TextPainter(
      text: TextSpan(
        text: reading,
        style: AppTypography.numeric(size: 17, color: palette.canvas),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final Size plate = Size(
      text.width + AppSpacing.md * 2,
      math.max(30, text.height + AppSpacing.xs * 2),
    );
    final Rect tag =
        Offset(
          (at.dx - plate.width / 2).clamp(
            AppSpacing.sm,
            math.max(AppSpacing.sm, size.width - plate.width - AppSpacing.sm),
          ),
          math.max(
            0,
            at.dy -
                wall.heightAt(i, t) * camera.wallHeight -
                plate.height -
                AppSpacing.md,
          ),
        ) &
        plate;
    canvas
      ..drawLine(
        at,
        Offset(at.dx, tag.bottom),
        Paint()
          ..color = palette.ink
          ..strokeWidth = 2,
      )
      ..drawCircle(at, 7, Paint()..color = palette.accent)
      ..drawCircle(
        at,
        7,
        Paint()
          ..color = palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(tag, const Radius.circular(6)),
        Paint()..color = palette.ink,
      );
    text.paint(canvas, tag.center - text.size.center(Offset.zero));
    text.dispose();
  }

  @override
  bool shouldRepaint(_CarPainter old) =>
      old.atM != atM ||
      old.reading != reading ||
      old.wall != wall ||
      old.camera != camera ||
      old.palette != palette;
}
