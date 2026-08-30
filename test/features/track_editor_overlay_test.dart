import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/layout_draft.dart';
import 'package:orion/features/tracks/presentation/widgets/track_editor_overlay.dart';
import 'package:orion/widgets/rl_map.dart';

const Size _viewport = Size(300, 300);
const GeoPoint _centre = GeoPoint(latitude: 39.2350, longitude: -77.9720);

/// A camera centred on [_centre], so the mark placed there lands on the middle
/// pixel of the overlay and a drag from the centre starts on it.
const MapCamera _camera = MapCamera(centre: _centre, zoom: 17, size: _viewport);

/// The split's other post, well outside the viewport so it cannot be the one
/// a gesture at the centre lands on.
const GeoPoint _far = GeoPoint(latitude: 39.2450, longitude: -77.9620);

/// A split post at the camera centre, already selected.
LayoutDraft _draftWithSelectedPost() =>
    _draftWithPost().selectAt(_centre, toleranceMetres: 25);

/// The same post, left unselected — which is the state a driver is in when
/// they reach for a mark they placed a minute ago.
///
/// A whole split rather than a lone pending post: only a finished line has
/// posts to grab, and the second end is placed far enough away that a finger
/// at the camera centre can only be on the first.
LayoutDraft _draftWithPost() => const LayoutDraft()
    .placeAt(_centre, TrackEditorTool.sectors)
    .placeAt(_far, TrackEditorTool.sectors);

Widget _host({
  required LayoutDraft draft,
  void Function(GeoPoint point, double toleranceMetres)? onTap,
  bool Function(GeoPoint point, double toleranceMetres)? onGrab,
  ValueChanged<GeoPoint>? onDrag,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox.fromSize(
          size: _viewport,
          child: TrackEditorOverlay(
            draft: draft,
            camera: _camera,
            onTap: onTap ?? (GeoPoint _, double _) {},
            onGrab: onGrab ?? (GeoPoint _, double _) => true,
            onDrag: onDrag ?? (GeoPoint _) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a drag away from every mark is left to the map', (
    WidgetTester tester,
  ) async {
    // RlMap owns the pan. If the overlay took every drag, the map would freeze
    // the moment anything was placed.
    GeoPoint? dragged;
    await tester.pumpWidget(
      _host(
        draft: _draftWithSelectedPost(),
        onDrag: (GeoPoint p) => dragged = p,
      ),
    );

    await tester.dragFrom(
      tester.getTopLeft(find.byType(TrackEditorOverlay)) + const Offset(10, 10),
      const Offset(80, 80),
    );
    await tester.pump();

    expect(dragged, isNull);
  });

  testWidgets('a drag starting on the selected mark moves it', (
    WidgetTester tester,
  ) async {
    GeoPoint? dragged;
    await tester.pumpWidget(
      _host(
        draft: _draftWithSelectedPost(),
        onDrag: (GeoPoint p) => dragged = p,
      ),
    );

    await tester.dragFrom(
      tester.getCenter(find.byType(TrackEditorOverlay)),
      const Offset(60, 0),
    );
    await tester.pump();

    expect(dragged, isNotNull);
  });

  testWidgets('a drag on an unselected mark grabs it first', (
    WidgetTester tester,
  ) async {
    // Moving a mark used to cost two gestures — tap the rail row to select,
    // then drag. The drag now takes hold of whatever is under it.
    GeoPoint? grabbed;
    GeoPoint? dragged;
    await tester.pumpWidget(
      _host(
        draft: _draftWithPost(),
        onGrab: (GeoPoint p, double _) {
          grabbed = p;
          return true;
        },
        onDrag: (GeoPoint p) => dragged = p,
      ),
    );

    await tester.dragFrom(
      tester.getCenter(find.byType(TrackEditorOverlay)),
      const Offset(60, 0),
    );
    await tester.pump();

    expect(grabbed, isNotNull);
    expect(dragged, isNotNull);
  });

  testWidgets('a tap reports where it landed, and how close counts', (
    WidgetTester tester,
  ) async {
    GeoPoint? tapped;
    double? tolerance;
    await tester.pumpWidget(
      _host(
        draft: const LayoutDraft(),
        onTap: (GeoPoint p, double t) {
          tapped = p;
          tolerance = t;
        },
      ),
    );

    await tester.tap(find.byType(TrackEditorOverlay));
    await tester.pump();

    expect(tapped, isNotNull);
    // A fingertip at zoom 17 is a handful of metres, not the fixed 25 the
    // controller used to assume at every zoom level.
    expect(tolerance, closeTo(24 * _camera.metresPerPixel, 1e-6));
    expect(tolerance, lessThan(25));
  });
}
