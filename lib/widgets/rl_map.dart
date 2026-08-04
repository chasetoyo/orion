import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/units/geo_bounds.dart';
import '../core/units/geo_point.dart';
import '../core/units/measurements.dart';
import '../core/units/web_mercator.dart';
import '../services/maps/map_tile_source.dart';
import 'rl_icon_button.dart';
import 'rl_pressable.dart';

/// Where the map is looking, and the only thing that turns coordinates into
/// pixels for anything drawn on top of it.
///
/// Value type on purpose: an overlay painter compares two of these to decide
/// whether it has to repaint, and a mutable camera would make that comparison
/// always false.
@immutable
class MapCamera {
  const MapCamera({
    required this.centre,
    required this.zoom,
    required this.size,
  });

  /// The camera that fits [bounds] inside [size], with [padding] free on every
  /// edge and the zoom held inside what the tile source serves.
  factory MapCamera.fitting({
    required GeoBounds bounds,
    required Size size,
    required double padding,
    required int minZoom,
    required int maxZoom,
  }) {
    return MapCamera(
      centre: bounds.centre,
      zoom: WebMercator.zoomToFit(
        bounds,
        size,
        padding: padding,
      ).clamp(minZoom.toDouble(), maxZoom.toDouble()),
      size: size,
    );
  }

  final GeoPoint centre;

  /// Fractional — tiles are scaled between integer levels so a circuit fills
  /// the frame instead of landing on whichever whole level is nearest.
  final double zoom;

  final Size size;

  /// World pixel of the viewport's top-left corner.
  Offset get origin =>
      WebMercator.project(centre, zoom) -
      Offset(size.width / 2, size.height / 2);

  Offset toScreen(GeoPoint point) => WebMercator.project(point, zoom) - origin;

  GeoPoint toGeo(Offset local) => WebMercator.unproject(local + origin, zoom);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapCamera &&
          other.centre == centre &&
          (other.zoom - zoom).abs() < 1e-9 &&
          other.size == size;

  @override
  int get hashCode => Object.hash(centre, (zoom * 1e9).round(), size);
}

/// Builds whatever is drawn on top of the tiles, in the camera's terms.
typedef RlMapOverlayBuilder =
    Widget Function(BuildContext context, MapCamera camera);

/// A raster map, framed on a set of bounds.
///
/// Not a general-purpose map: it opens looking at the thing it was given,
/// pans and pinches around it, and offers a way back to that framing. There
/// is no world to get lost in, which is what a track preview wants — and it
/// keeps the whole surface to one custom-painted widget over a tile grid
/// rather than a vendor map SDK.
class RlMap extends StatefulWidget {
  const RlMap({
    required this.tiles,
    required this.bounds,
    required this.attribution,
    required this.attributionSemanticLabel,
    required this.recentreSemanticLabel,
    this.onAttributionTap,
    this.overlayBuilder,
    super.key,
  });

  final MapTileSource tiles;

  /// What the camera frames on open, and the box panning is held inside.
  final GeoBounds bounds;

  /// Credit for the tiles. Required because every provider worth using makes
  /// showing it a condition of use.
  final String attribution;
  final String attributionSemanticLabel;
  final String recentreSemanticLabel;

  final VoidCallback? onAttributionTap;
  final RlMapOverlayBuilder? overlayBuilder;

  /// Breathing room between the framed bounds and the edge of the viewport.
  static const double framePadding = AppSpacing.xxl;

  /// How far past the framed bounds a drag may wander. Enough to see what is
  /// around the circuit — the access road, the paddock — and not so far that
  /// a stray fling leaves the driver looking at an empty field.
  static const Distance panMargin = Distance.fromKilometres(2);

  @override
  State<RlMap> createState() => _RlMapState();
}

class _RlMapState extends State<RlMap> {
  MapCamera? _camera;
  Size _size = Size.zero;
  GeoBounds? _framed;

  /// Whether the camera has been moved off its opening framing, which is the
  /// only time the recentre control has anything to do.
  bool _moved = false;

  double _gestureZoom = 0;
  GeoPoint? _gestureAnchor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final MapCamera camera = _cameraFor(constraints.biggest);

        return ClipRect(
          child: GestureDetector(
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Under the tiles, so a level that hasn't loaded yet — or a
                // paddock with no signal — reads as an empty map rather than
                // as whatever was behind the screen.
                ColoredBox(color: palette.surface),
                RepaintBoundary(
                  child: _TileLayer(camera: camera, tiles: widget.tiles),
                ),
                // Raster tiles are drawn for a light background. Dimming them
                // in the dark theme is what keeps a bright rectangle from
                // being the loudest thing on a night pit wall, and it pushes
                // the drawn layout forward at the same time.
                if (palette.isDark)
                  ColoredBox(color: palette.canvas.withValues(alpha: 0.42)),
                if (widget.overlayBuilder case final RlMapOverlayBuilder build)
                  build(context, camera),
                if (_moved)
                  Positioned(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                    child: RlIconButton(
                      icon: Icon(
                        Icons.filter_center_focus_rounded,
                        size: 20,
                        color: palette.ink,
                      ),
                      semanticLabel: widget.recentreSemanticLabel,
                      onPressed: _recentre,
                    ),
                  ),
                Positioned(
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: _Attribution(
                    label: widget.attribution,
                    semanticLabel: widget.attributionSemanticLabel,
                    onTap: widget.onAttributionTap,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The current camera, re-framed when there is nothing to keep — the first
  /// layout, a resize, or a different set of bounds to look at.
  MapCamera _cameraFor(Size size) {
    final MapCamera? camera = _camera;
    if (camera != null && size == _size && widget.bounds == _framed) {
      return camera;
    }

    _size = size;
    _framed = widget.bounds;
    _moved = false;
    return _camera = _fit(size);
  }

  MapCamera _fit(Size size) => MapCamera.fitting(
    bounds: widget.bounds,
    size: size,
    padding: RlMap.framePadding,
    minZoom: widget.tiles.minZoom,
    maxZoom: widget.tiles.maxZoom,
  );

  void _recentre() => setState(() {
    _camera = _fit(_size);
    _moved = false;
  });

  void _onScaleStart(ScaleStartDetails details) {
    final MapCamera? camera = _camera;
    if (camera == null) return;

    _gestureZoom = camera.zoom;
    // Remembered as a coordinate rather than a pixel: the pixel moves when the
    // zoom changes, and the whole point is that this spot doesn't.
    _gestureAnchor = camera.toGeo(details.localFocalPoint);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final MapCamera? camera = _camera;
    final GeoPoint? anchor = _gestureAnchor;
    if (camera == null || anchor == null) return;

    // A one-finger drag reports a scale of exactly 1, so panning falls out of
    // the same arithmetic as pinching rather than needing its own branch.
    final double zoom = (_gestureZoom + math.log(details.scale) / math.ln2)
        .clamp(
          widget.tiles.minZoom.toDouble(),
          widget.tiles.maxZoom.toDouble(),
        );

    // Put the centre wherever it has to be for the grabbed coordinate to stay
    // under the fingers.
    final Offset centrePixel =
        WebMercator.project(anchor, zoom) +
        Offset(camera.size.width / 2, camera.size.height / 2) -
        details.localFocalPoint;

    final MapCamera next = MapCamera(
      centre: _held(WebMercator.unproject(centrePixel, zoom)),
      zoom: zoom,
      size: camera.size,
    );
    if (next == camera) return;

    setState(() {
      _camera = next;
      _moved = true;
    });
  }

  GeoPoint _held(GeoPoint centre) {
    final GeoBounds limit = widget.bounds.padded(RlMap.panMargin);
    return GeoPoint(
      latitude: centre.latitude.clamp(limit.south, limit.north),
      longitude: centre.longitude.clamp(limit.west, limit.east),
    );
  }
}

/// The tile grid for one camera.
///
/// Tiles exist at integer zooms only, so the nearest level is drawn and scaled
/// to meet the camera's fractional one. Scaling up by more than a factor of
/// two is visibly soft, which is why the level is rounded rather than floored.
class _TileLayer extends StatelessWidget {
  const _TileLayer({required this.camera, required this.tiles});

  final MapCamera camera;
  final MapTileSource tiles;

  /// Tiles are placed at fractional pixel offsets, and neighbours that round
  /// apart leave a hairline of background showing through the seam. Half a
  /// pixel of overlap costs nothing and closes it.
  static const double _seam = 0.5;

  @override
  Widget build(BuildContext context) {
    final int zoom = camera.zoom.round().clamp(tiles.minZoom, tiles.maxZoom);
    final double scale = math.pow(2, camera.zoom - zoom).toDouble();
    final double dimension = WebMercator.tileSize * scale;

    // The viewport in this level's own pixels, which is what the tile grid is
    // indexed in.
    final Offset origin =
        WebMercator.project(camera.centre, zoom.toDouble()) -
        Offset(camera.size.width / 2 / scale, camera.size.height / 2 / scale);
    final double spanX = camera.size.width / scale;
    final double spanY = camera.size.height / scale;

    final int count = 1 << zoom;
    final int firstX = (origin.dx / WebMercator.tileSize).floor();
    final int lastX = ((origin.dx + spanX) / WebMercator.tileSize).floor();
    final int firstY = (origin.dy / WebMercator.tileSize).floor();
    final int lastY = ((origin.dy + spanY) / WebMercator.tileSize).floor();

    return Stack(
      children: <Widget>[
        for (int y = firstY; y <= lastY; y++)
          // Rows outside the grid are sky, not map — nothing to ask for.
          if (y >= 0 && y < count)
            for (int x = firstX; x <= lastX; x++)
              Positioned(
                left: (x * WebMercator.tileSize - origin.dx) * scale,
                top: (y * WebMercator.tileSize - origin.dy) * scale,
                width: dimension + _seam,
                height: dimension + _seam,
                child: Image(
                  // Columns wrap: the world is a cylinder, and a viewport that
                  // straddles the antimeridian asks for both sides of it.
                  // Dart's modulo is never negative, so this wraps west of the
                  // prime meridian as well.
                  image: tiles.tile(MapTile(zoom: zoom, x: x % count, y: y)),
                  fit: BoxFit.fill,
                  // Without this a tile blanks to nothing while the next zoom
                  // loads, and the map flickers on every pinch.
                  gaplessPlayback: true,
                  // A tile that never arrives leaves the empty map showing,
                  // not a broken-image glyph.
                  errorBuilder:
                      (BuildContext context, Object error, StackTrace? stack) =>
                          const SizedBox.shrink(),
                ),
              ),
      ],
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution({
    required this.label,
    required this.semanticLabel,
    this.onTap,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onTap,
      scale: 0.98,
      semanticLabel: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Translucent so it reads as part of the map rather than a card
          // sitting on it, opaque enough to stay legible over a dense city.
          color: palette.surface.withValues(alpha: 0.82),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xxs,
          ),
          child: Text(
            label,
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
