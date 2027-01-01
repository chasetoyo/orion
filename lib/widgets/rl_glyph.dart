import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/theme/app_theme.dart';

/// One stroke of a glyph, on a 24×24 grid.
@immutable
sealed class _Part {
  const _Part({this.filled = false});

  /// Painted as a solid shape instead of a stroked outline — the dot in an
  /// info mark, the head of a pin.
  final bool filled;
}

final class _PathPart extends _Part {
  const _PathPart(this.data, {super.filled});

  /// SVG path data. Only the commands the set uses are understood: M L H V A
  /// C S Z, upper and lower case.
  final String data;
}

final class _CirclePart extends _Part {
  const _CirclePart(this.cx, this.cy, this.r, {super.filled});

  final double cx;
  final double cy;
  final double r;
}

final class _RectPart extends _Part {
  const _RectPart(this.x, this.y, this.w, this.h, {this.r = 0});

  final double x;
  final double y;
  final double w;
  final double h;
  final double r;
}

/// The app's line icons.
///
/// Drawn rather than taken from a font: they are the marks the design was
/// drawn with — a 24pt grid, a 2pt round-capped stroke — and painting them
/// lets them take any palette colour and stay crisp at any size. Material's
/// icon font has none of the motorsport marks (the start flag, the mountain
/// that stands for a circuit) and its outlines are a different weight.
enum RlGlyphs {
  chevronRight(<_Part>[_PathPart('M9 6l6 6-6 6')]),
  chevronLeft(<_Part>[_PathPart('M15 18l-6-6 6-6')]),
  chevronDown(<_Part>[_PathPart('M6 9l6 6 6-6')]),
  flag(<_Part>[_PathPart('M6 3v18'), _PathPart('M6 4h12l-3 4 3 4H6')]),
  stopwatch(<_Part>[
    _CirclePart(12, 13, 8),
    _PathPart('M12 13V9'),
    _PathPart('M9 2h6'),
  ]),
  track(<_Part>[
    _PathPart('M3 20l5-15 4 10 3-7 6 12'),
    _CirclePart(8, 5, 1.6, filled: true),
  ]),
  trackBare(<_Part>[_PathPart('M3 20l5-15 4 10 3-7 6 12')]),
  check(<_Part>[_PathPart('M5 12.5l4.5 4.5L19 7.5')]),
  grip(<_Part>[
    _PathPart('M5 8h14'),
    _PathPart('M5 12h14'),
    _PathPart('M5 16h14'),
  ]),
  sliders(<_Part>[
    _PathPart('M4 7h10'),
    _PathPart('M18 7h2'),
    _CirclePart(16, 7, 2),
    _PathPart('M4 17h2'),
    _PathPart('M10 17h10'),
    _CirclePart(8, 17, 2),
  ]),
  search(<_Part>[_CirclePart(11, 11, 7), _PathPart('M21 21l-4.3-4.3')]),
  arrowUp(<_Part>[_PathPart('M12 19V5'), _PathPart('M5 12l7-7 7 7')]),
  arrowDown(<_Part>[_PathPart('M12 5v14'), _PathPart('M19 12l-7 7-7-7')]),
  laps(<_Part>[_PathPart('M21 12a9 9 0 11-3-6.7'), _PathPart('M21 4v5h-5')]),
  gauge(<_Part>[_PathPart('M4 15a8 8 0 1116 0'), _PathPart('M12 15l4-6')]),

  /// An arrow up against a limit: the most there was.
  peak(<_Part>[
    _PathPart('M5 4h14'),
    _PathPart('M12 20V9'),
    _PathPart('M7 14l5-5 5 5'),
  ]),
  route(<_Part>[
    _CirclePart(6, 19, 2.4),
    _CirclePart(18, 5, 2.4),
    _PathPart('M8.4 19H16a3.5 3.5 0 000-7H8a3.5 3.5 0 010-7h7.6'),
  ]),
  gMeter(<_Part>[
    _CirclePart(12, 12, 9),
    _CirclePart(15, 9, 2.2, filled: true),
  ]),
  cloudOff(<_Part>[
    _PathPart('M7 18a5 5 0 01-.9-9.9'),
    _PathPart('M9.5 5.4A6 6 0 0117.6 9 4.5 4.5 0 0120 17'),
    _PathPart('M3 3l18 18'),
  ]),
  cloud(<_Part>[
    _PathPart('M7 18a5 5 0 01-.9-9.9A6 6 0 0117.6 9 4.5 4.5 0 0117.5 18z'),
  ]),
  close(<_Part>[_PathPart('M6 6l12 12'), _PathPart('M18 6L6 18')]),
  info(<_Part>[
    _CirclePart(12, 12, 9),
    _PathPart('M12 8v5'),
    _CirclePart(12, 16.5, 0.6, filled: true),
  ]),
  infoAbout(<_Part>[
    _CirclePart(12, 12, 9),
    _PathPart('M12 11v6'),
    _CirclePart(12, 7.5, 0.6, filled: true),
  ]),
  external(<_Part>[
    _PathPart('M14 4h6v6'),
    _PathPart('M20 4l-9 9'),
    _PathPart('M18 14v5a1 1 0 01-1 1H5a1 1 0 01-1-1V7a1 1 0 011-1h5'),
  ]),
  fileDown(<_Part>[
    _PathPart('M14 3H7a2 2 0 00-2 2v14a2 2 0 002 2h10a2 2 0 002-2V8z'),
    _PathPart('M12 10v7'),
    _PathPart('M9 14l3 3 3-3'),
  ]),
  share(<_Part>[
    _PathPart('M12 15V3'),
    _PathPart('M8 7l4-4 4 4'),
    _PathPart('M5 13v6a2 2 0 002 2h10a2 2 0 002-2v-6'),
  ]),
  refresh(<_Part>[
    _PathPart('M20 11a8 8 0 10-2.3 5.7'),
    _PathPart('M20 4v7h-7'),
  ]),
  bluetooth(<_Part>[_PathPart('M7 7l10 10-5 4V3l5 4L7 17')]),
  lock(<_Part>[
    _RectPart(5, 11, 14, 10, r: 2),
    _PathPart('M8 11V7a4 4 0 018 0v4'),
  ]),
  pencil(<_Part>[
    _PathPart('M4 20l4-1 11-11-3-3L5 16l-1 4z'),
    _PathPart('M14 6l3 3'),
  ]),
  undo(<_Part>[
    _PathPart('M9 14L4 9l5-5'),
    _PathPart('M4 9h11a5 5 0 010 10h-3'),
  ]),
  ring(<_Part>[_CirclePart(12, 12, 7)]),
  ghost(<_Part>[
    _PathPart('M5 20V11a7 7 0 0114 0v9l-3.5-2.5L12 20l-3.5-2.5L5 20z'),
    _CirclePart(9.5, 11, 1, filled: true),
    _CirclePart(14.5, 11, 1, filled: true),
  ]),
  crosshair(<_Part>[
    _CirclePart(12, 12, 3),
    _PathPart('M12 2v4'),
    _PathPart('M12 18v4'),
    _PathPart('M2 12h4'),
    _PathPart('M18 12h4'),
  ]),
  obd(<_Part>[
    _PathPart('M4 8h16l-2 9H6z'),
    _PathPart('M8 11v3'),
    _PathPart('M12 11v3'),
    _PathPart('M16 11v3'),
  ]),
  trash(<_Part>[
    _PathPart('M4 7h16'),
    _PathPart('M9 7V4h6v3'),
    _PathPart('M6 7l1 13h10l1-13'),
  ]),
  pinOff(<_Part>[
    _PathPart('M12 21s-7-6.2-7-11.5a7 7 0 0114 0C19 14.8 12 21 12 21z'),
    _PathPart('M9 9.5h6'),
  ]),
  person(<_Part>[_CirclePart(12, 8, 4), _PathPart('M4 21a8 8 0 0116 0')]),
  ruler(<_Part>[
    _PathPart('M3 17L17 3l4 4L7 21z'),
    _PathPart('M8 12l2 2'),
    _PathPart('M11 9l2 2'),
  ]),
  corner(<_Part>[
    _PathPart('M5 4v6a6 6 0 006 6h8'),
    _PathPart('M15 12l4 4-4 4'),
  ]),
  clockwise(<_Part>[
    _PathPart('M21 12a9 9 0 10-3 6.7'),
    _PathPart('M21 6v5h-5'),
  ]),
  sparkle(<_Part>[
    _PathPart('M12 3l2 5.5L19.5 10 14 12l-2 5.5L10 12 4.5 10 10 8.5z'),
  ]),
  signOut(<_Part>[
    _PathPart('M15 4h4a1 1 0 011 1v14a1 1 0 01-1 1h-4'),
    _PathPart('M10 16l-4-4 4-4'),
    _PathPart('M6 12h10'),
  ]),
  more(<_Part>[
    _CirclePart(5, 12, 1.7, filled: true),
    _CirclePart(12, 12, 1.7, filled: true),
    _CirclePart(19, 12, 1.7, filled: true),
  ]),
  average(<_Part>[
    _PathPart('M3 8h10'),
    _PathPart('M3 12h16'),
    _PathPart('M3 16h7'),
  ]),
  target(<_Part>[
    _CirclePart(12, 12, 8),
    _CirclePart(12, 12, 4),
    _CirclePart(12, 12, 0.8, filled: true),
  ]),
  trend(<_Part>[_PathPart('M3 17l6-6 4 4 8-8'), _PathPart('M15 7h6v6')]),
  appearance(<_Part>[
    _CirclePart(12, 12, 9),
    _PathPart('M12 3a9 9 0 010 18z', filled: true),
  ]),
  braces(<_Part>[
    _PathPart('M8 4H6a2 2 0 00-2 2v4l-2 2 2 2v4a2 2 0 002 2h2'),
    _PathPart('M16 4h2a2 2 0 012 2v4l2 2-2 2v4a2 2 0 01-2 2h-2'),
  ]),
  key(<_Part>[
    _CirclePart(8, 15, 4),
    _PathPart('M11 12l9-9'),
    _PathPart('M16 7l3 3'),
  ]),
  play(<_Part>[
    _PathPart(
      'M7 4.5v15a1 1 0 001.5.86l12-7.5a1 1 0 000-1.72l-12-7.5A1 1 0 007 4.5z',
      filled: true,
    ),
  ]),
  spinnerArc(<_Part>[_PathPart('M12 3a9 9 0 109 9')]),
  phone(<_Part>[_RectPart(6, 3, 12, 18, r: 3), _PathPart('M10 17h4')]),
  trophy(<_Part>[
    _PathPart('M8 4h8v5a4 4 0 01-8 0z'),
    _PathPart('M4 5h4v2a3 3 0 01-3 3'),
    _PathPart('M20 5h-4v2a3 3 0 003 3'),
    _PathPart('M12 13v4'),
    _PathPart('M8 21h8'),
  ]),

  /// Filled and stroked, so the stroke's round joins soften the points.
  star(<_Part>[
    _PathPart(
      'M12 3.9L14.5 9.2L20.4 10L16.1 14L17.2 19.8L12 17L6.8 19.8L7.9 14L3.6 10L9.5 9.2z',
      filled: true,
    ),
    _PathPart(
      'M12 3.9L14.5 9.2L20.4 10L16.1 14L17.2 19.8L12 17L6.8 19.8L7.9 14L3.6 10L9.5 9.2z',
    ),
  ]),
  warning(<_Part>[
    _PathPart('M12 3l9.5 17h-19z'),
    _PathPart('M12 10v4'),
    _CirclePart(12, 17, 0.6, filled: true),
  ]),
  gpsOff(<_Part>[
    _PathPart('M4 10a8 8 0 0116 0'),
    _PathPart('M7.5 10a4.5 4.5 0 019 0'),
    _CirclePart(12, 13, 1.6, filled: true),
    _PathPart('M12 15v6'),
  ]),
  expand(<_Part>[
    _PathPart('M4 20L20 4'),
    _PathPart('M14 4h6v6'),
    _PathPart('M4 14v6h6'),
  ]),
  plus(<_Part>[_PathPart('M12 5v14'), _PathPart('M5 12h14')]),
  arrowUpRight(<_Part>[_PathPart('M7 17L17 7'), _PathPart('M8 7h9v9')]),
  camera(<_Part>[
    _PathPart('M4 8h3l2-3h6l2 3h3v11H4z'),
    _CirclePart(12, 13, 3.5),
  ]),
  photo(<_Part>[
    _RectPart(3, 4, 18, 16, r: 3),
    _CirclePart(9, 10, 2),
    _PathPart('M21 16l-5-5-9 9'),
  ]),
  swap(<_Part>[
    _PathPart('M4 8h14'),
    _PathPart('M14 4l4 4-4 4'),
    _PathPart('M20 16H6'),
    _PathPart('M10 12l-4 4 4 4'),
  ]),
  pause(<_Part>[_RectPart(5, 4, 5, 16, r: 1), _RectPart(14, 4, 5, 16, r: 1)]),
  playOutline(<_Part>[_PathPart('M7 4l13 8-13 8z')]),
  map(<_Part>[
    _PathPart('M9 4L3 6v14l6-2 6 2 6-2V4l-6 2z'),
    _PathPart('M9 4v14'),
    _PathPart('M15 6v14'),
  ]),
  mail(<_Part>[_RectPart(3, 5, 18, 14, r: 3), _PathPart('M4 7l8 6 8-6')]);

  const RlGlyphs(this._parts);

  final List<_Part> _parts;
}

/// Draws one of [RlGlyphs].
///
/// Colour defaults to the ambient [IconTheme] so a glyph dropped where an
/// [Icon] was takes the same tint.
class RlGlyph extends StatelessWidget {
  const RlGlyph(
    this.glyph, {
    this.size = 20,
    this.color,
    this.strokeWidth = 2,
    super.key,
  });

  final RlGlyphs glyph;
  final double size;
  final Color? color;

  /// In grid units — the 24pt design grid, not logical pixels — so a glyph
  /// keeps its weight as it scales.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color tint =
        color ?? IconTheme.of(context).color ?? context.palette.ink;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, tint, strokeWidth)),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.strokeWidth);

  final RlGlyphs glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    canvas
      ..save()
      ..scale(scale);
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    for (final _Part part in glyph._parts) {
      final Path path = switch (part) {
        _PathPart(:final String data) => parseSvgPath(data),
        _CirclePart(:final double cx, :final double cy, :final double r) =>
          Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
        _RectPart(
          :final double x,
          :final double y,
          :final double w,
          :final double h,
          :final double r,
        ) =>
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h),
              Radius.circular(r),
            ),
          ),
      };
      canvas.drawPath(path, part.filled ? fill : stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}

final Map<String, Path> _pathCache = <String, Path>{};

/// Parses the subset of SVG path data the glyph set and the track marks use.
///
/// Cached by string: a glyph is drawn on every frame of a list scroll, and
/// its data never changes.
Path parseSvgPath(String data) =>
    _pathCache.putIfAbsent(data, () => _SvgPathParser(data).parse());

class _SvgPathParser {
  _SvgPathParser(this.source);

  final String source;
  int _i = 0;

  static final RegExp _number = RegExp(
    r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  );

  Path parse() {
    final Path path = Path();
    double x = 0;
    double y = 0;
    double startX = 0;
    double startY = 0;
    String command = '';
    // The second control point of the last cubic, for S's reflection.
    double? lastCx;
    double? lastCy;
    while (true) {
      _skipSeparators();
      if (_i >= source.length) break;
      final String c = source[_i];
      if (RegExp('[A-Za-z]').hasMatch(c)) {
        command = c;
        _i++;
      }
      final bool wasCubic =
          command == 'C' || command == 'c' || command == 'S' || command == 's';
      if (!wasCubic) {
        lastCx = null;
        lastCy = null;
      }
      switch (command) {
        case 'M' || 'm':
          final bool rel = command == 'm';
          x = _num() + (rel ? x : 0);
          y = _num() + (rel ? y : 0);
          path.moveTo(x, y);
          startX = x;
          startY = y;
          // Subsequent pairs after a move are implicit line-tos.
          command = rel ? 'l' : 'L';
        case 'L' || 'l':
          final bool rel = command == 'l';
          x = _num() + (rel ? x : 0);
          y = _num() + (rel ? y : 0);
          path.lineTo(x, y);
        case 'H' || 'h':
          x = _num() + (command == 'h' ? x : 0);
          path.lineTo(x, y);
        case 'V' || 'v':
          y = _num() + (command == 'v' ? y : 0);
          path.lineTo(x, y);
        case 'C' || 'c':
          final bool rel = command == 'c';
          final double x1 = _num() + (rel ? x : 0);
          final double y1 = _num() + (rel ? y : 0);
          final double x2 = _num() + (rel ? x : 0);
          final double y2 = _num() + (rel ? y : 0);
          x = _num() + (rel ? x : 0);
          y = _num() + (rel ? y : 0);
          path.cubicTo(x1, y1, x2, y2, x, y);
          lastCx = x2;
          lastCy = y2;
        case 'S' || 's':
          final bool rel = command == 's';
          final double x1 = lastCx == null ? x : 2 * x - lastCx;
          final double y1 = lastCy == null ? y : 2 * y - lastCy;
          final double x2 = _num() + (rel ? x : 0);
          final double y2 = _num() + (rel ? y : 0);
          x = _num() + (rel ? x : 0);
          y = _num() + (rel ? y : 0);
          path.cubicTo(x1, y1, x2, y2, x, y);
          lastCx = x2;
          lastCy = y2;
        case 'A' || 'a':
          final bool rel = command == 'a';
          final double rx = _num();
          final double ry = _num();
          final double rotation = _num();
          final bool largeArc = _flag();
          final bool sweep = _flag();
          x = _num() + (rel ? x : 0);
          y = _num() + (rel ? y : 0);
          path.arcToPoint(
            Offset(x, y),
            radius: Radius.elliptical(rx, ry),
            rotation: rotation * math.pi / 180,
            largeArc: largeArc,
            clockwise: sweep,
          );
        case 'Z' || 'z':
          path.close();
          x = startX;
          y = startY;
        default:
          // Unknown command: stop rather than loop forever on bad data.
          return path;
      }
    }
    return path;
  }

  void _skipSeparators() {
    while (_i < source.length &&
        (source[_i] == ' ' || source[_i] == ',' || source[_i] == '\n')) {
      _i++;
    }
  }

  double _num() {
    _skipSeparators();
    final Match? match = _number.matchAsPrefix(source, _i);
    if (match == null) return 0;
    _i = match.end;
    return double.parse(match.group(0)!);
  }

  /// Arc flags may be written without separators ("a9 9 0 11-3-6.7"), so a
  /// flag is exactly one character, never a number.
  bool _flag() {
    _skipSeparators();
    if (_i >= source.length) return false;
    final bool value = source[_i] == '1';
    _i++;
    return value;
  }
}
