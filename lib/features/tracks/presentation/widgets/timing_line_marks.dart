import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../../../services/api/models/track_geometry.dart';

/// Which of the three timing lines is being drawn.
enum TimingLineKind { start, finish, split }

/// How a start line, a finish line and a sector split are told apart.
///
/// By **form**, not by hue: a solid line, a chequered band, and a dash with
/// its number. The start line also carries an arrow, but only where a driven
/// lap has said which way it runs — see [TimingLinePainter.line]. Green, red and purple are spoken for — they are
/// lap deltas everywhere else in the app — and a phone held at arm's length in
/// direct sun is the worst possible place to ask someone to distinguish two
/// tints of the same line.
///
/// One painter for both surfaces. The editor draws these while a driver places
/// them and the track map draws them afterwards, and a start line that changed
/// shape between the two screens would read as a different thing.
class TimingLinePainter {
  const TimingLinePainter({
    required this.accent,
    required this.muted,
    required this.halo,
    required this.onAccent,
    required this.numberStyle,
  });

  /// Start and finish. They are the same kind of thing — the ends of a lap —
  /// and a point-to-point venue has one of each.
  final Color accent;

  /// Splits, which are analysis rather than the lap itself.
  final Color muted;

  /// Drawn under every mark. Street tiles are busy enough that a thin coloured
  /// line disappears into them; a contrasting outline is what keeps a start
  /// line readable over woodland, tarmac and buildings alike.
  final Color halo;

  final Color onAccent;
  final TextStyle numberStyle;

  static const double lineWidth = 5;
  static const double postRadius = 7;

  /// How far past the line its end caps stand. A bare segment between two dots
  /// reads as a route; the caps make it read as something you drive through,
  /// which is what a timing line is.
  static const double capLength = 9;

  /// One line, in the form its kind is told apart by.
  ///
  /// [number] labels a split — "S1", "S2" — and is ignored for the other two.
  /// [withPosts] draws the grabbable dots on each end, which only the editor
  /// wants: on the track map there is nothing to grab.
  ///
  /// [travel] is any screen-space vector pointing the way a lap runs through
  /// the line, and only a start line reads it. Null means the direction is not
  /// known — an unauthored draft, or a layout with no lap behind it yet — and
  /// then no arrow is drawn at all. The endpoint order `a → b` is emphatically
  /// not a substitute: which post was tapped first is an accident, and an
  /// arrow guessed from it is wrong half the time.
  void line(
    Canvas canvas,
    Offset a,
    Offset b, {
    required TimingLineKind kind,
    int? number,
    bool withPosts = true,
    Offset? travel,
  }) {
    final Offset along = b - a;
    final double length = along.distance;
    // Two posts dropped on the same spot have no direction to stand a cap
    // across, and no direction to point an arrow along. Rare, and a division
    // by zero either way.
    if (length < 1e-3) {
      if (withPosts) post(canvas, a, _colourOf(kind));
      return;
    }

    final Offset unit = along / length;
    final Offset normal = Offset(-unit.dy, unit.dx);
    final Color colour = _colourOf(kind);

    canvas.drawLine(a, b, _stroke(halo, lineWidth + 4));

    switch (kind) {
      case TimingLineKind.start:
        canvas.drawLine(a, b, _stroke(colour, lineWidth));
        if (_heading(normal, travel) case final Offset heading) {
          _arrow(canvas, (a + b) / 2, heading, colour);
        }
      case TimingLineKind.finish:
        canvas
          ..drawLine(a, b, _stroke(colour, lineWidth))
          ..save()
          ..clipRect(Rect.fromPoints(a, b).inflate(lineWidth));
        _chequer(canvas, a, unit, normal, length);
        canvas.restore();
      case TimingLineKind.split:
        _dashed(canvas, a, unit, length, colour);
    }

    // The caps sit outside the line's own colour so a split reads as dashed
    // between two solid ends rather than as a broken line.
    final Offset across = normal * capLength;
    for (final Offset end in <Offset>[a, b]) {
      canvas
        ..drawLine(end - across, end + across, _stroke(halo, lineWidth + 3))
        ..drawLine(end - across, end + across, _stroke(colour, lineWidth));
    }

    if (number != null) _badge(canvas, a - across - unit * 2, number, colour);

    if (withPosts) {
      for (final Offset end in <Offset>[a, b]) {
        post(canvas, end, colour);
      }
    }
  }

  Color _colourOf(TimingLineKind kind) =>
      kind == TimingLineKind.split ? muted : accent;

  /// A grabbable dot: halo ring then fill, so it holds its edge over a dark
  /// tile as well as a pale one.
  void post(Canvas canvas, Offset at, Color colour) {
    canvas
      ..drawCircle(at, postRadius + 2, Paint()..color = halo)
      ..drawCircle(at, postRadius, Paint()..color = colour);
  }

  /// [normal] turned to agree with [travel], or null when there is nothing to
  /// point at.
  ///
  /// The sign is taken in the caller's own space, so neither this nor its
  /// callers has to reason about the handedness of a projection: a camera puts
  /// north at the top and latitude therefore runs the opposite way to `dy`,
  /// which would silently flip a cross product computed in degrees.
  ///
  /// A travel vector parallel to the line is a crossing that does not cross,
  /// and there is no honest arrow for it.
  static Offset? _heading(Offset normal, Offset? travel) {
    if (travel == null) return null;
    final double along = normal.dx * travel.dx + normal.dy * travel.dy;
    if (along.abs() < 1e-9) return null;
    return along > 0 ? normal : -normal;
  }

  /// Which way a lap runs through the start line. The one piece of information
  /// a bare segment cannot carry, and the difference between timing a circuit
  /// forwards and backwards. [heading] points the way the lap goes.
  void _arrow(Canvas canvas, Offset at, Offset heading, Color colour) {
    const double reach = 15;
    const double halfBase = 6;
    final Offset tip = at + heading * reach;
    final Offset base = at + heading * (reach - 9);
    final Offset side = Offset(-heading.dy, heading.dx) * halfBase;

    final Path head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(base.dx + side.dx, base.dy + side.dy)
      ..lineTo(base.dx - side.dx, base.dy - side.dy)
      ..close();

    canvas
      ..drawPath(head, _stroke(halo, 3.5))
      ..drawPath(head, Paint()..color = colour);
  }

  /// The chequered band that says "finish", laid along the line in two rows of
  /// alternating squares.
  void _chequer(
    Canvas canvas,
    Offset a,
    Offset unit,
    Offset normal,
    double length,
  ) {
    const double square = 4.5;
    final Paint dark = Paint()..color = halo;
    final int cells = (length / square).floor();

    for (int i = 0; i < cells; i++) {
      for (int row = 0; row < 2; row++) {
        if ((i + row).isEven) continue;
        final Offset origin =
            a +
            unit * (i * square) +
            normal * (row * square - lineWidth / 2 + 0.25);
        final Path cell = Path()
          ..moveTo(origin.dx, origin.dy)
          ..lineTo(origin.dx + unit.dx * square, origin.dy + unit.dy * square)
          ..lineTo(
            origin.dx + (unit.dx + normal.dx) * square,
            origin.dy + (unit.dy + normal.dy) * square,
          )
          ..lineTo(
            origin.dx + normal.dx * square,
            origin.dy + normal.dy * square,
          )
          ..close();
        canvas.drawPath(cell, dark);
      }
    }
  }

  void _dashed(
    Canvas canvas,
    Offset a,
    Offset unit,
    double length,
    Color colour,
  ) {
    const double dash = 7;
    const double gap = 6;
    final Paint paint = _stroke(colour, lineWidth);

    for (double t = 0; t < length; t += dash + gap) {
      final double end = math.min(t + dash, length);
      canvas.drawLine(a + unit * t, a + unit * end, paint);
    }
  }

  /// "S1", "S2" — the order splits are driven in, which is the only thing that
  /// distinguishes one dashed line from the next.
  void _badge(Canvas canvas, Offset at, int number, Color colour) {
    final TextPainter label = TextPainter(
      text: TextSpan(text: 'S$number', style: numberStyle),
      textDirection: TextDirection.ltr,
    )..layout();

    final Rect box = Rect.fromCenter(
      center: at,
      width: label.width + 10,
      height: label.height + 4,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box.inflate(1.5), const Radius.circular(7)),
        Paint()..color = halo,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(6)),
        Paint()..color = colour,
      );
    label.paint(canvas, box.center - Offset(label.width / 2, label.height / 2));
  }

  /// A lone post: the editor is mid-line and waiting for the second tap.
  void pending(Canvas canvas, Offset at) {
    canvas
      ..drawCircle(at, postRadius + 2, Paint()..color = halo)
      ..drawCircle(at, postRadius, _stroke(accent, 3))
      ..drawCircle(
        at,
        postRadius + 7,
        _stroke(accent.withValues(alpha: 0.45), 2),
      );
  }

  static Paint _stroke(Color colour, double width) => Paint()
    ..color = colour
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimingLinePainter &&
          other.accent == accent &&
          other.muted == muted &&
          other.halo == halo &&
          other.onAccent == onAccent &&
          other.numberStyle == numberStyle;

  @override
  int get hashCode => Object.hash(accent, muted, halo, onAccent, numberStyle);
}

/// Every line a draft or a configuration carries, in drawing order.
///
/// Splits first so the two that end a lap sit on top of them where they
/// overlap, which at a venue whose first split is metres past the start line
/// is not a hypothetical.
List<({GeoSegment segment, TimingLineKind kind, int? number})> timingLinesOf({
  GeoSegment? startLine,
  GeoSegment? finishLine,
  List<GeoSegment> splitLines = const <GeoSegment>[],
}) {
  return <({GeoSegment segment, TimingLineKind kind, int? number})>[
    for (int i = 0; i < splitLines.length; i++)
      (segment: splitLines[i], kind: TimingLineKind.split, number: i + 1),
    if (finishLine case final GeoSegment line)
      (segment: line, kind: TimingLineKind.finish, number: null),
    if (startLine case final GeoSegment line)
      (segment: line, kind: TimingLineKind.start, number: null),
  ];
}
