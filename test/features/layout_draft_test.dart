import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/layout_draft.dart';
import 'package:orion/services/api/models/track_geometry.dart';

const GeoPoint _a = GeoPoint(latitude: 39.2350, longitude: -77.9720);
const GeoPoint _b = GeoPoint(latitude: 39.2351, longitude: -77.9718);
const GeoPoint _c = GeoPoint(latitude: 39.2360, longitude: -77.9700);
const GeoPoint _d = GeoPoint(latitude: 39.2362, longitude: -77.9698);

void main() {
  group('placement', () {
    test('a line takes two taps and shows the first', () {
      // A two-tap gesture with no feedback after the first tap looks like the
      // tap was missed, which is how you get four posts and one line.
      final LayoutDraft half = const LayoutDraft().placeAt(
        _a,
        TrackEditorTool.start,
      );
      expect(half.pendingPost, _a);
      expect(half.startLine, isNull);

      final LayoutDraft whole = half.placeAt(_b, TrackEditorTool.start);
      expect(whole.pendingPost, isNull);
      expect(whole.startLine, const GeoSegment(a: _a, b: _b));
    });

    test('a second start line replaces the first', () {
      // There is exactly one start line; drawing another means the first was
      // wrong.
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.start)
          .placeAt(_b, TrackEditorTool.start)
          .placeAt(_c, TrackEditorTool.start)
          .placeAt(_d, TrackEditorTool.start);

      expect(draft.startLine, const GeoSegment(a: _c, b: _d));
    });

    test('the finish line is its own mark, not a second start', () {
      // Point-to-point venues — hillclimbs, autocross — have a finish that is
      // nowhere near the start.
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.start)
          .placeAt(_b, TrackEditorTool.start)
          .placeAt(_c, TrackEditorTool.finish)
          .placeAt(_d, TrackEditorTool.finish);

      expect(draft.startLine, const GeoSegment(a: _a, b: _b));
      expect(draft.finishLine, const GeoSegment(a: _c, b: _d));
    });

    test('splits append rather than replace', () {
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.sectors)
          .placeAt(_b, TrackEditorTool.sectors)
          .placeAt(_c, TrackEditorTool.sectors)
          .placeAt(_d, TrackEditorTool.sectors);

      expect(draft.splitLines, <GeoSegment>[
        const GeoSegment(a: _a, b: _b),
        const GeoSegment(a: _c, b: _d),
      ]);
    });

    test('corners take one tap each', () {
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.corners)
          .placeAt(_b, TrackEditorTool.corners);

      expect(draft.corners, <GeoPoint>[_a, _b]);
      expect(draft.pendingPost, isNull);
    });

    test('marksFor names every placed mark of the active tool', () {
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.corners)
          .placeAt(_b, TrackEditorTool.corners);

      expect(draft.marksFor(TrackEditorTool.corners), <MarkRef>[
        const MarkRef(kind: MarkKind.corner, index: 0),
        const MarkRef(kind: MarkKind.corner, index: 1),
      ]);
    });
  });
}
