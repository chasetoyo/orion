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

  group('selection', () {
    // Roughly 11m of latitude, well inside a 25m tolerance and well outside
    // the sub-metre equality GeoPoint uses.
    const GeoPoint near = GeoPoint(latitude: 39.23510, longitude: -77.9720);
    const GeoPoint far = GeoPoint(latitude: 39.9000, longitude: -77.9720);

    LayoutDraft withCorners() => const LayoutDraft()
        .placeAt(_a, TrackEditorTool.corners)
        .placeAt(_c, TrackEditorTool.corners);

    test('a tap near a corner selects it', () {
      final LayoutDraft draft = withCorners().selectAt(
        near,
        toleranceMetres: 25,
      );
      expect(draft.selection, const MarkRef(kind: MarkKind.corner, index: 0));
    });

    test('a tap in open ground clears the selection', () {
      // Otherwise a selection made minutes ago silently captures the next drag.
      final LayoutDraft draft = withCorners()
          .selectAt(near, toleranceMetres: 25)
          .selectAt(far, toleranceMetres: 25);
      expect(draft.selection, isNull);
    });

    test('the nearest mark wins when two are in range', () {
      final LayoutDraft draft = withCorners().selectAt(
        _c,
        toleranceMetres: 100000,
      );
      expect(draft.selection, const MarkRef(kind: MarkKind.corner, index: 1));
    });

    test('a line selects the post that was tapped, not the line', () {
      // You drag a post, so that is what selection has to resolve to.
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.start)
          .placeAt(_b, TrackEditorTool.start)
          .selectAt(_b, toleranceMetres: 25);

      expect(
        draft.selection,
        const MarkRef(kind: MarkKind.start, index: 0, end: 1),
      );
    });
  });

  group('move and delete', () {
    test('moving the selected post moves only that end', () {
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.start)
          .placeAt(_b, TrackEditorTool.start)
          .selectAt(_b, toleranceMetres: 25)
          .moveSelected(_d);

      expect(draft.startLine, const GeoSegment(a: _a, b: _d));
    });

    test('moving with nothing selected changes nothing', () {
      final LayoutDraft before = withCornersForMove();
      expect(before.moveSelected(_d), before);
    });

    test('deleting a corner renumbers the ones after it', () {
      // The rail lists marks by index, so a stale index would point the driver
      // at the wrong apex.
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.corners)
          .placeAt(_b, TrackEditorTool.corners)
          .placeAt(_c, TrackEditorTool.corners)
          .selectAt(_b, toleranceMetres: 25)
          .deleteSelected();

      expect(draft.corners, <GeoPoint>[_a, _c]);
      expect(draft.selection, isNull);
      expect(draft.marksFor(TrackEditorTool.corners), <MarkRef>[
        const MarkRef(kind: MarkKind.corner, index: 0),
        const MarkRef(kind: MarkKind.corner, index: 1),
      ]);
    });

    test('deleting a post deletes the whole line', () {
      // Half a start line is not a thing the timer can use, and leaving one
      // post floating would look like a mark the driver placed on purpose.
      final LayoutDraft draft = const LayoutDraft()
          .placeAt(_a, TrackEditorTool.start)
          .placeAt(_b, TrackEditorTool.start)
          .selectAt(_b, toleranceMetres: 25)
          .deleteSelected();

      expect(draft.startLine, isNull);
      expect(draft.selection, isNull);
    });
  });
}

LayoutDraft withCornersForMove() => const LayoutDraft()
    .placeAt(_a, TrackEditorTool.corners)
    .placeAt(_c, TrackEditorTool.corners);
