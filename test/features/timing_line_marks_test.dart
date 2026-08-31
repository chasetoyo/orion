import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/tracks/presentation/widgets/timing_line_marks.dart';

/// A canvas that keeps the paths it is handed and ignores everything else.
///
/// The arrow is the only path a start line draws — the line itself and its end
/// caps are `drawLine` — so a recorded path is the arrow, and where it sits
/// relative to the line is which way it points.
class _PathRecorder implements Canvas {
  final List<Path> paths = <Path>[];

  @override
  void drawPath(Path path, Paint paint) => paths.add(path);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const TimingLinePainter _painter = TimingLinePainter(
  accent: Color(0xFF000000),
  muted: Color(0xFF888888),
  halo: Color(0xFFFFFFFF),
  onAccent: Color(0xFFFFFFFF),
  numberStyle: TextStyle(fontSize: 10),
);

/// A horizontal line across the middle of a notional 100×100 canvas, so "the
/// arrow points down the screen" is `dy` greater than [_y].
const double _y = 50;
const Offset _a = Offset(10, _y);
const Offset _b = Offset(90, _y);

Rect _arrowOf({Offset? travel}) {
  final _PathRecorder canvas = _PathRecorder();
  _painter.line(
    canvas,
    _a,
    _b,
    kind: TimingLineKind.start,
    withPosts: false,
    travel: travel,
  );
  expect(canvas.paths, isNotEmpty, reason: 'no arrow was drawn');
  return canvas.paths.first.getBounds();
}

void main() {
  group('the start line arrow', () {
    test('points the way the lap travels', () {
      expect(_arrowOf(travel: const Offset(0, 12)).center.dy, greaterThan(_y));
      expect(_arrowOf(travel: const Offset(0, -12)).center.dy, lessThan(_y));
    });

    test('ignores the magnitude of the travel vector', () {
      expect(
        _arrowOf(travel: const Offset(0, 0.0001)),
        _arrowOf(travel: const Offset(0, 5000)),
      );
    });

    test('follows travel that is only mostly across the line', () {
      // A lap rarely crosses at ninety degrees. Anything with a component on
      // one side of the line belongs on that side.
      expect(_arrowOf(travel: const Offset(40, 3)).center.dy, greaterThan(_y));
    });

    test('is not drawn when no lap has said which way', () {
      final _PathRecorder canvas = _PathRecorder();
      _painter.line(canvas, _a, _b, kind: TimingLineKind.start);

      expect(
        canvas.paths,
        isEmpty,
        reason: 'a guessed arrow is wrong half the time; draw none',
      );
    });

    test('is not drawn for travel running along the line', () {
      // Parallel is a crossing that does not cross. There is no honest arrow.
      final _PathRecorder canvas = _PathRecorder();
      _painter.line(
        canvas,
        _a,
        _b,
        kind: TimingLineKind.start,
        travel: const Offset(30, 0),
      );

      expect(canvas.paths, isEmpty);
    });

    test('does not depend on which post was placed first', () {
      // The endpoint order is an accident of authoring. Reversing it must not
      // move the arrow.
      final _PathRecorder forwards = _PathRecorder();
      final _PathRecorder backwards = _PathRecorder();
      const Offset travel = Offset(0, 12);

      _painter
        ..line(
          forwards,
          _a,
          _b,
          kind: TimingLineKind.start,
          withPosts: false,
          travel: travel,
        )
        ..line(
          backwards,
          _b,
          _a,
          kind: TimingLineKind.start,
          withPosts: false,
          travel: travel,
        );

      expect(
        backwards.paths.first.getBounds().center.dy,
        closeTo(forwards.paths.first.getBounds().center.dy, 0.001),
      );
    });
  });
}
