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

/// A corner at the camera centre, already selected.
LayoutDraft _draftWithSelectedCorner() => const LayoutDraft()
    .placeAt(_centre, TrackEditorTool.corners)
    .selectAt(_centre, toleranceMetres: 25);

Widget _host({
  required LayoutDraft draft,
  ValueChanged<GeoPoint>? onTap,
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
            onTap: onTap ?? (GeoPoint _) {},
            onDrag: onDrag ?? (GeoPoint _) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a drag away from the selected mark is left to the map', (
    WidgetTester tester,
  ) async {
    // RlMap owns the pan. If the overlay took every drag, the map would freeze
    // the moment anything was selected.
    GeoPoint? dragged;
    await tester.pumpWidget(
      _host(
        draft: _draftWithSelectedCorner(),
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
        draft: _draftWithSelectedCorner(),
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

  testWidgets('a tap reports where it landed', (WidgetTester tester) async {
    GeoPoint? tapped;
    await tester.pumpWidget(
      _host(draft: const LayoutDraft(), onTap: (GeoPoint p) => tapped = p),
    );

    await tester.tap(find.byType(TrackEditorOverlay));
    await tester.pump();

    expect(tapped, isNotNull);
  });
}
