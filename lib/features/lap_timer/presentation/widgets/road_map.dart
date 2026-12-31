import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/measurements.dart';
import '../../../../core/units/web_mercator.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_map.dart';

/// The three credits every map drawn from OpenFreeMap has to show. The first is
/// the map's own attribution.
({String attribution, List<RlMapCredit> others}) roadMapCredits(
  AppStrings strings,
  void Function(Uri link) open,
) => (
  attribution: strings.mapCreditOpenFreeMap,
  others: <RlMapCredit>[
    (
      label: strings.mapCreditOpenMapTiles,
      onTap: () => open(Uri.parse('https://openmaptiles.org')),
    ),
    (
      label: strings.mapCreditOsm,
      onTap: () => open(Uri.parse('https://www.openstreetmap.org/copyright')),
    ),
  ],
);

/// The roads around the driver, and the way they have come.
///
/// A backdrop that can't be dragged or pinched, unless it is [explorable].
class RoadMap extends ConsumerStatefulWidget {
  const RoadMap({
    required this.position,
    this.isLastKnown = false,
    this.route = const <GeoPoint>[],
    this.focus = Alignment.center,
    this.creditsInset = EdgeInsets.zero,
    this.zoom = areaZoom,
    this.explorable = false,
    super.key,
  }) : breaks = const <int>{},
       _finished = false;

  /// A drive that is over: all of it in view, from its start to its end.
  RoadMap.finished({
    required this.route,
    this.breaks = const <int>{},
    super.key,
  }) : position = route.lastOrNull,
       isLastKnown = false,
       focus = Alignment.center,
       creditsInset = EdgeInsets.zero,
       zoom = drivingZoom,
       explorable = false,
       _finished = true;

  /// Null until the phone knows where it is, which leaves the bare grid.
  final GeoPoint? position;

  /// [position] is only where the phone was some time ago: the map opens there,
  /// but doesn't claim the car is on it.
  final bool isLastKnown;
  final List<GeoPoint> route;

  /// Points the GPS dropped out before, by index, so no line leads to them.
  final Set<int> breaks;

  /// Where in the box to centre things, for a screen that covers part of it.
  final Alignment focus;
  final EdgeInsets creditsInset;

  /// How close to look while it stays on [position]. A finished drive comes no
  /// closer than this either.
  final double zoom;

  /// Can be dragged and pinched. A drag lets go of [position], and a button
  /// appears that goes back to it.
  final bool explorable;
  final bool _finished;

  /// About three miles across a phone: the roads within reach.
  static const double areaZoom = 14.2;

  /// About a mile across a phone: the next few turnings.
  static const double drivingZoom = 15.4;

  /// The credits' height, kept clear under a finished drive.
  static const double _credits = 80;

  /// How far from the car the map can be dragged.
  static const Distance _reach = Distance.fromKilometres(100);

  @override
  ConsumerState<RoadMap> createState() => _RoadMapState();
}

class _RoadMapState extends ConsumerState<RoadMap> {
  /// The driver dragged the map off the car.
  bool _letGo = false;
  Size? _size;

  /// What an explorable map can be dragged around. Moved only once the car
  /// nears its edge, because the map frames itself afresh on a new one.
  GeoBounds? _ground;
  GeoPoint? _groundCentre;

  GeoBounds _groundAround(GeoPoint here) {
    final GeoPoint? centre = _groundCentre;
    if (centre == null ||
        (!_letGo &&
            haversineBetween(centre, here).metres >
                RoadMap._reach.metres / 2)) {
      _groundCentre = here;
      _ground = GeoBounds.around(here, RoadMap._reach);
    }
    return _ground!;
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final GeoPoint? here = widget.position;
    final EdgeInsets inset = widget.creditsInset;
    const Widget grid = RoadMapGround();
    if (here == null) return grid;

    final MapTileSource tiles = ref.watch(
      roadMapTileSourceProvider(palette.brightness),
    );
    void open(Uri link) => ref.read(linkServiceProvider).open(link);
    final (:String attribution, :List<RlMapCredit> others) = roadMapCredits(
      strings,
      open,
    );

    return ColoredBox(
      color: palette.mapLand,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Turning the phone goes back to the car: what was on screen no
          // longer fits it.
          if (_size != constraints.biggest) _letGo = false;
          _size = constraints.biggest;
          final Widget map = RlMap(
            tiles: tiles,
            bounds: widget.explorable
                ? _groundAround(here)
                : _view(here, constraints.biggest),
            interactive: widget.explorable,
            showControls: false,
            follow: widget.explorable && !_letGo ? here : null,
            followZoom: widget.zoom,
            followFocus: widget.focus,
            onFollowReleased: () => setState(() => _letGo = true),
            ground: grid,
            controlsInset: widget.explorable
                // Clear of the button, whether or not it is there yet, so the
                // credits don't move when it appears.
                ? inset.copyWith(
                    left: inset.left + AppSpacing.md + RlIconButton.extent,
                  )
                : inset,
            attribution: attribution,
            attributionSemanticLabel: attribution,
            onAttributionTap: () => open(tiles.copyright),
            extraCredits: others,
            stackCredits: true,
            recentreSemanticLabel: strings.mapRecentre,
            overlayBuilder: (BuildContext context, MapCamera camera) =>
                widget.isLastKnown
                ? const SizedBox.shrink()
                : CustomPaint(
                    painter: _DrivePainter(
                      camera: camera,
                      position: here,
                      route: widget.route,
                      routeLength: widget.route.length,
                      breaks: widget.breaks,
                      finished: widget._finished,
                      ink: palette.ink,
                      line: palette.accent,
                      ring: palette.isDark
                          ? palette.canvas
                          : palette.surfaceRaised,
                    ),
                  ),
          );
          if (!widget.explorable) return map;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              map,
              if (_letGo)
                Positioned(
                  left: inset.left + AppSpacing.md,
                  bottom: inset.bottom + AppSpacing.md,
                  child: RlIconButton(
                    icon: const Icon(Icons.my_location_rounded),
                    semanticLabel: strings.freeDriveRecentre,
                    onPressed: () => setState(() => _letGo = false),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// What `RlMap` should frame: the car, or the whole of a finished drive.
  GeoBounds _view(GeoPoint here, Size size) {
    final double covered = widget._finished ? RoadMap._credits : 0;
    final GeoBounds? drive = widget._finished
        ? GeoBounds.fromPoints(widget.route)
        : null;
    final double zoom = drive == null
        ? widget.zoom
        : math.min(
            WebMercator.zoomToFit(
              drive,
              Size(size.width, size.height - covered),
              padding: RlMap.framePadding,
            ),
            widget.zoom,
          );
    final GeoPoint centre = drive?.centre ?? here;

    final Offset middle =
        WebMercator.project(centre, zoom) -
        Offset(
          widget.focus.x * size.width / 2,
          widget.focus.y * size.height / 2 - covered / 2,
        );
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

/// What a road map stands on until its roads arrive.
class RoadMapGround extends StatelessWidget {
  const RoadMapGround({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GridPainter(
      land: context.palette.mapLand,
      line: context.palette.mapMinorRoad,
    ),
    child: const SizedBox.expand(),
  );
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
    required this.breaks,
    required this.finished,
    required this.ink,
    required this.line,
    required this.ring,
  });

  final MapCamera camera;
  final GeoPoint position;
  final List<GeoPoint> route;

  /// The route is one list that grows, so its length is what tells an old
  /// painter from a new one.
  final int routeLength;
  final Set<int> breaks;

  /// Marks where the drive began and ended instead of where the car is.
  final bool finished;
  final Color ink;
  final Color line;
  final Color ring;

  static const double _lineWidth = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset at = camera.toScreen(position);
    if (route.isNotEmpty) {
      final Offset first = camera.toScreen(route.first);
      final Path path = Path();
      final Rect view = (Offset.zero & size).inflate(_lineWidth);
      Offset last = first;
      bool drawing = false;
      void to(Offset next) {
        // Up close, most of a long drive is off the screen.
        if (Rect.fromPoints(last, next).overlaps(view)) {
          if (!drawing) path.moveTo(last.dx, last.dy);
          path.lineTo(next.dx, next.dy);
          drawing = true;
        } else {
          drawing = false;
        }
        last = next;
      }

      for (int i = 0; i < route.length; i++) {
        final Offset next = camera.toScreen(route[i]);
        if (breaks.contains(i)) {
          drawing = false;
          last = next;
          continue;
        }
        // Zoomed out, most of a long drive lands on the pixel before it.
        if ((next - last).distanceSquared >= 1) to(next);
      }
      to(at);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lineWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = line,
      );
    }
    if (finished) {
      final Offset start = camera.toScreen(route.first);
      canvas
        ..drawCircle(start, 6, Paint()..color = ink)
        ..drawCircle(start, 3.5, Paint()..color = ring)
        ..drawCircle(at, 8, Paint()..color = ring)
        ..drawCircle(at, 6, Paint()..color = ink);
      return;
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
      old.finished != finished ||
      !setEquals(old.breaks, breaks) ||
      old.ink != ink ||
      old.line != line ||
      old.ring != ring;
}
