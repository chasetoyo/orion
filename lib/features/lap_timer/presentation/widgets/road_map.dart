import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/web_mercator.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_map.dart';

/// The roads around the driver, and the way they have come.
///
/// A backdrop, not a map to explore: it can't be dragged or pinched, because
/// everything over it can be pressed and a car is no place to pan a map.
class RoadMap extends ConsumerWidget {
  const RoadMap({
    required this.position,
    this.isLastKnown = false,
    this.route = const <GeoPoint>[],
    this.focus = Alignment.center,
    this.creditsInset = EdgeInsets.zero,
    super.key,
  });

  /// Null until the phone knows where it is, which leaves the bare grid.
  final GeoPoint? position;

  /// [position] is only where the phone was some time ago: the map opens there,
  /// but doesn't claim the car is on it.
  final bool isLastKnown;
  final List<GeoPoint> route;

  /// Where in the box to centre things, for a screen that covers part of it.
  final Alignment focus;
  final EdgeInsets creditsInset;

  /// About three miles across a phone: the roads within reach.
  static const double _closest = 14.2;

  /// The furthest out it goes to keep a whole drive in view. Past this the
  /// roads are gone and it stays with the car instead.
  static const double _furthest = 11.5;

  /// Kept clear around the drive, so the car is never against an edge.
  static const double _driveMargin = RlMap.framePadding + AppSpacing.xl;

  static final Uri _openMapTiles = Uri.parse('https://openmaptiles.org');
  static final Uri _openStreetMap = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final GeoPoint? here = position;
    final Widget grid = CustomPaint(
      painter: _GridPainter(land: palette.mapLand, line: palette.mapMinorRoad),
      child: const SizedBox.expand(),
    );
    if (here == null) return grid;

    final MapTileSource tiles = ref.watch(
      roadMapTileSourceProvider(palette.brightness),
    );
    void open(Uri link) => ref.read(linkServiceProvider).open(link);

    return ColoredBox(
      color: palette.mapLand,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) => RlMap(
          tiles: tiles,
          bounds: _view(here, constraints.biggest),
          interactive: false,
          ground: grid,
          controlsInset: creditsInset,
          attribution: strings.mapCreditOpenFreeMap,
          attributionSemanticLabel: strings.mapCreditOpenFreeMap,
          onAttributionTap: () => open(tiles.copyright),
          extraCredits: <RlMapCredit>[
            (
              label: strings.mapCreditOpenMapTiles,
              onTap: () => open(_openMapTiles),
            ),
            (label: strings.mapCreditOsm, onTap: () => open(_openStreetMap)),
          ],
          recentreSemanticLabel: strings.mapRecentre,
          overlayBuilder: (BuildContext context, MapCamera camera) =>
              isLastKnown
              ? const SizedBox.shrink()
              : CustomPaint(
                  painter: _DrivePainter(
                    camera: camera,
                    position: here,
                    route: route,
                    routeLength: route.length,
                    line: palette.accent,
                    ring: palette.isDark
                        ? palette.canvas
                        : palette.surfaceRaised,
                  ),
                ),
        ),
      ),
    );
  }

  /// What `RlMap` should frame: the whole drive while it fits, else the car.
  GeoBounds _view(GeoPoint here, Size size) {
    final GeoBounds? drive = GeoBounds.fromPoints(<GeoPoint>[...route, here]);
    double zoom = _closest;
    GeoPoint centre = here;
    if (drive != null) {
      final double fits = WebMercator.zoomToFit(
        drive,
        size,
        padding: _driveMargin,
      );
      if (fits >= _furthest) {
        zoom = math.min(fits, _closest);
        centre = drive.centre;
      } else {
        zoom = _furthest;
      }
    }

    final Offset middle =
        WebMercator.project(centre, zoom) -
        Offset(focus.x * size.width / 2, focus.y * size.height / 2);
    final Offset reach = Offset(
      math.max(1, size.width / 2 - RlMap.framePadding),
      math.max(1, size.height / 2 - RlMap.framePadding),
    );
    final GeoPoint northWest = WebMercator.unproject(middle - reach, zoom);
    final GeoPoint southEast = WebMercator.unproject(middle + reach, zoom);
    return GeoBounds(
      south: southEast.latitude,
      north: northWest.latitude,
      west: northWest.longitude,
      east: southEast.longitude,
    );
  }
}

/// Squared paper, for ground whose roads haven't arrived: plainly a map on its
/// way rather than a screen with nothing on it.
class _GridPainter extends CustomPainter {
  const _GridPainter({required this.land, required this.line});

  static const double _square = AppSpacing.xxxl;

  final Color land;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = land);
    final Path lines = Path();
    for (double x = _square / 2; x < size.width; x += _square) {
      lines
        ..moveTo(x, 0)
        ..lineTo(x, size.height);
    }
    for (double y = _square / 2; y < size.height; y += _square) {
      lines
        ..moveTo(0, y)
        ..lineTo(size.width, y);
    }
    canvas.drawPath(
      lines,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.land != land || old.line != line;
}

class _DrivePainter extends CustomPainter {
  const _DrivePainter({
    required this.camera,
    required this.position,
    required this.route,
    required this.routeLength,
    required this.line,
    required this.ring,
  });

  final MapCamera camera;
  final GeoPoint position;
  final List<GeoPoint> route;

  /// The route is one list that grows, so its length is what tells an old
  /// painter from a new one.
  final int routeLength;
  final Color line;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset at = camera.toScreen(position);
    if (route.isNotEmpty) {
      final Offset first = camera.toScreen(route.first);
      final Path path = Path()..moveTo(first.dx, first.dy);
      Offset last = first;
      for (final GeoPoint point in route) {
        final Offset next = camera.toScreen(point);
        // Zoomed out, most of a long drive lands on the pixel before it.
        if ((next - last).distanceSquared < 1) continue;
        path.lineTo(next.dx, next.dy);
        last = next;
      }
      path.lineTo(at.dx, at.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = line,
      );
    }
    canvas
      ..drawCircle(at, 30, Paint()..color = line.withValues(alpha: 0.2))
      ..drawCircle(at, 13, Paint()..color = ring)
      ..drawCircle(at, 9, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_DrivePainter old) =>
      old.camera != camera ||
      old.position != position ||
      old.routeLength != routeLength ||
      old.line != line ||
      old.ring != ring;
}
