import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_motion.dart';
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

  /// Ground covered by one logical pixel, for turning a finger-sized target
  /// into a distance on the earth.
  ///
  /// Mercator's scale climbs with latitude, so this is only exact along the
  /// centre parallel — which is where a hit-test tolerance is measured from,
  /// and the error across a phone-sized viewport is far below the slop a
  /// fingertip brings anyway.
  double get metresPerPixel =>
      _equatorMetres *
      math.cos(centre.latitude * math.pi / 180) /
      WebMercator.worldSize(zoom);

  static const double _equatorMetres = 40075016.686;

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

/// One more thing to credit beside the main attribution.
typedef RlMapCredit = ({String label, VoidCallback onTap});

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
    this.zoomInSemanticLabel,
    this.zoomOutSemanticLabel,
    this.leadingControls = const <Widget>[],
    this.controlsInset = EdgeInsets.zero,
    this.onAttributionTap,
    this.extraCredits = const <RlMapCredit>[],
    this.stackCredits = false,
    this.logo,
    this.overlayBuilder,
    this.showTiles = true,
    this.follow,
    this.onFollowReleased,
    this.followId,
    this.followZoom = defaultFollowZoom,
    this.followFocus = Alignment.center,
    this.interactive = true,
    this.showControls = true,
    this.ground,
    super.key,
  }) : assert(
         follow == null || onFollowReleased != null,
         'a drag lets go of the followed point, so the caller must hear it',
       );

  final MapTileSource tiles;

  /// What the camera frames on open, and the box panning is held inside.
  final GeoBounds bounds;

  /// Credit for the tiles. Required because every provider worth using makes
  /// showing it a condition of use.
  final String attribution;
  final String attributionSemanticLabel;
  final String recentreSemanticLabel;

  /// Supplying both adds the step-zoom pair to the control column. Worth it
  /// wherever a pinch is the wrong instrument — placing a mark to within a few
  /// metres means zooming without a second finger on the thing you are aiming
  /// at.
  final String? zoomInSemanticLabel;
  final String? zoomOutSemanticLabel;

  /// Caller-owned controls stacked above the map's own, so a screen that needs
  /// its own map affordance gets one column rather than two competing ones.
  final List<Widget> leadingControls;

  /// Room to leave for whatever the caller has floating over the map. The
  /// controls and the attribution both sit inside it, so a bottom sheet or a
  /// tool dock never buries them.
  final EdgeInsets controlsInset;

  final VoidCallback? onAttributionTap;

  /// Shown after [attribution], for a provider that asks for several links.
  final List<RlMapCredit> extraCredits;

  /// One credit to a line in the corner, instead of as many as fit across.
  final bool stackCredits;

  /// The provider's own mark, for one that asks for it. Bottom left.
  final Widget? logo;
  final RlMapOverlayBuilder? overlayBuilder;

  /// False leaves only the overlay on a plain surface, with the same camera
  /// and gestures. The attribution goes with the tiles it credits.
  final bool showTiles;

  /// A moving point to keep centred, zoomed in close. A pinch still zooms
  /// around it; a drag or the recentre control lets go of it and calls
  /// [onFollowReleased]. Clearing it from outside returns to the framing.
  final GeoPoint? follow;
  final VoidCallback? onFollowReleased;

  /// What [follow] is. When it changes the camera travels to the new one
  /// instead of cutting to it.
  final Object? followId;

  /// How close it holds [follow], before the driver pinches.
  final double followZoom;

  /// Where on the map [follow] is held, for a screen that covers part of it.
  final Alignment followFocus;

  /// False for a caller that places its own.
  final bool showControls;

  /// False for a map that is a backdrop: it stays on [bounds], with no
  /// gestures and no controls. The credits can still be pressed.
  final bool interactive;

  /// Seen wherever a tile hasn't arrived. A plain surface when null.
  final Widget? ground;

  /// Breathing room between the framed bounds and the edge of the viewport.
  static const double framePadding = AppSpacing.xxl;

  /// How far past the framed bounds a drag may wander. Enough to see what is
  /// around the circuit — the access road, the paddock — and not so far that
  /// a stray fling leaves the driver looking at an empty field.
  static const Distance panMargin = Distance.fromKilometres(2);

  /// How close [follow] looks unless told otherwise: a corner and its approach on a phone.
  static const double defaultFollowZoom = 17.5;

  @override
  State<RlMap> createState() => _RlMapState();
}

class _RlMapState extends State<RlMap> with SingleTickerProviderStateMixin {
  MapCamera? _camera;
  Size _size = Size.zero;
  GeoBounds? _framed;

  /// Whether the camera has been moved off its opening framing, which is the
  /// only time the recentre control has anything to do.
  bool _moved = false;

  double _gestureZoom = 0;
  GeoPoint? _gestureAnchor;
  Offset _gestureStart = Offset.zero;

  /// The driver let go of the followed point from in here, so the camera
  /// stays where they put it when the caller clears [RlMap.follow].
  bool _released = false;

  /// Built in [initState] rather than lazily. A `late final` here would be
  /// created by the first thing that touched it — and on a map nobody zoomed,
  /// that is `dispose`, where asking the mixin for a ticker means looking up an
  /// inherited widget on an element that has already gone.
  late AnimationController _stepper;
  double _stepFrom = 0;
  double _stepTo = 0;
  GeoPoint? _stepAround;

  /// Where the camera set off from when the followed point jumped. Null when a
  /// step only zooms.
  GeoPoint? _glideFrom;

  @override
  void initState() {
    super.initState();
    _stepper = AnimationController(vsync: this, duration: AppDurations.quick)
      ..addListener(_onStep);
  }

  /// The point to hold in the middle, or null when the camera is free.
  GeoPoint? get _followed => _released ? null : widget.follow;

  @override
  void didUpdateWidget(RlMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final GeoPoint? follow = widget.follow;
    final MapCamera? camera = _camera;
    if (follow == null) {
      if (oldWidget.follow != null && !_released && camera != null) {
        _frame();
      }
      _released = false;
      return;
    }
    if (_released || camera == null) return;
    // The glide under way is already heading for it.
    if (_glideFrom != null && _stepper.isAnimating) return;
    if (oldWidget.follow != null &&
        oldWidget.followId != widget.followId &&
        !MediaQuery.disableAnimationsOf(context)) {
      _animateZoom(camera.zoom, around: follow, from: camera.centre);
      return;
    }
    _camera = _placed(
      centre: _centreFor(follow, camera.zoom, camera.size),
      zoom: camera.zoom,
      size: camera.size,
    );
    _moved = true;
    if (oldWidget.follow == null) _animateZoom(_followZoom, around: follow);
  }

  @override
  void dispose() {
    _stepper.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final MapCamera camera = _cameraFor(constraints.biggest);

        return ClipRect(
          child: GestureDetector(
            onScaleStart: widget.interactive ? _onScaleStart : null,
            onScaleUpdate: widget.interactive ? _onScaleUpdate : null,
            onScaleEnd: widget.interactive ? _onScaleEnd : null,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Under the tiles, so a level that hasn't loaded yet — or a
                // paddock with no signal — reads as an empty map rather than
                // as whatever was behind the screen.
                widget.ground ?? ColoredBox(color: palette.surface),
                if (widget.showTiles)
                  RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        // A coarser level held under the sharp one. Crossing a
                        // level boundary replaces every tile at once, and the
                        // replacements are not decoded yet — without something
                        // beneath them the map blinks to empty on every pinch.
                        // This level was already fetched on the way here, so it
                        // paints on the same frame and the blink becomes a
                        // half-second of softness.
                        _TileLayer(
                          camera: camera,
                          tiles: widget.tiles,
                          levelsBack: _TileLayer.backdropLevels,
                        ),
                        _TileLayer(camera: camera, tiles: widget.tiles),
                      ],
                    ),
                  ),
                // Raster tiles are drawn for a light background. Dimming them
                // in the dark theme is what keeps a bright rectangle from
                // being the loudest thing on a night pit wall, and it pushes
                // the drawn layout forward at the same time. Imagery is
                // already dark, and dimming it only hides the ground.
                if (widget.showTiles &&
                    palette.isDark &&
                    widget.tiles.dimAtNight)
                  ColoredBox(color: palette.canvas.withValues(alpha: 0.42)),
                if (widget.overlayBuilder case final RlMapOverlayBuilder build)
                  build(context, camera),
                if (widget.interactive && widget.showControls)
                  Positioned.fill(
                    child: SafeArea(
                      child: Padding(
                        padding: widget.controlsInset,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: _MapControls(
                              children: <Widget>[
                                ...widget.leadingControls,
                                if (widget.zoomInSemanticLabel
                                    case final String label)
                                  _MapControl(
                                    icon: Icons.add_rounded,
                                    semanticLabel: label,
                                    onPressed: _canZoomIn
                                        ? () => _stepZoom(1)
                                        : null,
                                  ),
                                if (widget.zoomOutSemanticLabel
                                    case final String label)
                                  _MapControl(
                                    icon: Icons.remove_rounded,
                                    semanticLabel: label,
                                    onPressed: _canZoomOut
                                        ? () => _stepZoom(-1)
                                        : null,
                                  ),
                                // Always in the column, disabled when the camera
                                // is already framed. Adding it on the first pan
                                // grew the stack under whatever finger had just
                                // pressed zoom, and the second press of a pair
                                // landed on the wrong button.
                                // Without tiles it would sit on the bare drawing,
                                // so there it waits until it has something to do.
                                // Nor while following: the camera is where it
                                // was asked to be.
                                if (_followed == null &&
                                    (_moved || widget.showTiles))
                                  _MapControl(
                                    icon: Icons.filter_center_focus_rounded,
                                    semanticLabel: widget.recentreSemanticLabel,
                                    onPressed: _moved ? _recentre : null,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (widget.showTiles)
                  Positioned(
                    left: AppSpacing.sm + widget.controlsInset.left,
                    right: AppSpacing.sm + widget.controlsInset.right,
                    bottom: AppSpacing.sm + widget.controlsInset.bottom,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        ?widget.logo,
                        Expanded(
                          child: _Credits(
                            stacked: widget.stackCredits,
                            children: <Widget>[
                              _Attribution(
                                label: widget.attribution,
                                semanticLabel: widget.attributionSemanticLabel,
                                onTap: widget.onAttributionTap,
                              ),
                              for (final RlMapCredit credit
                                  in widget.extraCredits)
                                _Attribution(
                                  label: credit.label,
                                  semanticLabel: credit.label,
                                  onTap: credit.onTap,
                                ),
                            ],
                          ),
                        ),
                      ],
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
    final GeoPoint? followed = _followed;
    _moved = followed != null;
    if (followed == null) return _camera = _fit(size);
    final double zoom = camera?.zoom ?? _followZoom;
    return _camera = _placed(
      centre: _centreFor(followed, zoom, size),
      zoom: zoom,
      size: size,
    );
  }

  /// Where to look for [followed] to sit at [RlMap.followFocus].
  GeoPoint _centreFor(GeoPoint followed, double zoom, Size size) =>
      widget.followFocus == Alignment.center
      ? followed
      : WebMercator.unproject(
          WebMercator.project(followed, zoom) -
              widget.followFocus.alongSize(size) +
              size.center(Offset.zero),
          zoom,
        );

  MapCamera _fit(Size size) => MapCamera.fitting(
    bounds: widget.bounds,
    size: size,
    padding: RlMap.framePadding,
    minZoom: widget.tiles.minZoom,
    maxZoom: widget.tiles.maxZoom,
  );

  void _recentre() {
    setState(_frame);
    if (_followed != null) _release();
  }

  void _frame() {
    _stepper.stop();
    _camera = _fit(_size);
    _moved = false;
  }

  void _release() {
    _released = true;
    widget.onFollowReleased?.call();
  }

  /// Always closer than the framing, even on a kart track that opens tight.
  double get _followZoom => math
      .max(widget.followZoom, _fit(_size).zoom + 1)
      .clamp(_minZoom, _maxZoom);

  double get _maxZoom => widget.tiles.maxZoom.toDouble();

  /// As far out as the pan box goes and no further.
  ///
  /// Clamping only the centre — which is all this used to do — let a pinch run
  /// down to the tile source's own floor, and zoom 2 over a circuit is the
  /// whole planet with the camera pinned to one paddock. The widest view worth
  /// offering is the one where the box you are allowed to pan around already
  /// fills the screen.
  ///
  /// The opening framing is a floor on that in turn. On a venue big enough that
  /// the two-kilometre margin barely widens it, the box alone would work out
  /// *tighter* than the view the map opened on, and a pinch outwards would jump
  /// inwards.
  double get _minZoom {
    final double box = WebMercator.zoomToFit(
      widget.bounds.padded(RlMap.panMargin),
      _size,
    );
    final double opening = WebMercator.zoomToFit(
      widget.bounds,
      _size,
      padding: RlMap.framePadding,
    );
    return math
        .min(box, opening)
        .clamp(widget.tiles.minZoom.toDouble(), _maxZoom);
  }

  bool get _canZoomIn => (_camera?.zoom ?? _maxZoom) < _maxZoom - 1e-3;
  bool get _canZoomOut => (_camera?.zoom ?? _minZoom) > _minZoom + 1e-3;

  /// A whole level, animated, about the middle of the screen.
  ///
  /// The pinch it replaces has to happen on top of the map, which is exactly
  /// where the mark being aimed at is. Two fingers over the target is the
  /// reason placing a corner accurately was guesswork.
  void _stepZoom(double levels) {
    final MapCamera? camera = _camera;
    if (camera == null) return;

    final double target = (camera.zoom + levels).clamp(_minZoom, _maxZoom);
    if ((target - camera.zoom).abs() < 1e-6) return;
    _animateZoom(target, around: camera.centre);
  }

  void _animateZoom(double target, {required GeoPoint around, GeoPoint? from}) {
    _glideFrom = from;
    _stepFrom = _camera!.zoom;
    _stepTo = target;
    _stepAround = around;
    _stepper
      ..stop()
      ..forward(from: 0);
  }

  void _onStep() {
    final MapCamera? camera = _camera;
    if (camera == null || (_followed ?? _stepAround) == null) return;

    final double t = AppCurves.standard.transform(_stepper.value);
    final double zoom = _stepFrom + (_stepTo - _stepFrom) * t;
    final GeoPoint around = switch (_followed) {
      final GeoPoint followed => _centreFor(followed, zoom, camera.size),
      null => _stepAround!,
    };
    setState(() {
      _camera = _placed(
        centre: switch (_glideFrom) {
          final GeoPoint from => GeoPoint.lerp(from, around, t),
          null => around,
        },
        zoom: zoom,
        size: camera.size,
      );
      _moved = true;
    });
  }

  void _onScaleStart(ScaleStartDetails details) {
    final MapCamera? camera = _camera;
    if (camera == null) return;

    _stepper.stop();
    _gestureZoom = camera.zoom;
    _gestureStart = details.localFocalPoint;
    // Remembered as a coordinate rather than a pixel: the pixel moves when the
    // zoom changes, and the whole point is that this spot doesn't.
    _gestureAnchor = camera.toGeo(details.localFocalPoint);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final MapCamera? camera = _camera;
    if (camera == null || _gestureAnchor == null) return;

    // A one-finger drag reports a scale of exactly 1, so panning falls out of
    // the same arithmetic as pinching rather than needing its own branch.
    final double zoom = (_gestureZoom + math.log(details.scale) / math.ln2)
        .clamp(_minZoom, _maxZoom);

    if (_followed case final GeoPoint followed) {
      // Past the slop, so the finger left behind by a pinch doesn't let go.
      final bool dragged =
          details.pointerCount == 1 &&
          (details.localFocalPoint - _gestureStart).distance > kTouchSlop;
      if (!dragged) {
        setState(() {
          _camera = _placed(
            centre: _centreFor(followed, zoom, camera.size),
            zoom: zoom,
            size: camera.size,
          );
        });
        return;
      }
      _gestureAnchor = camera.toGeo(details.localFocalPoint);
      _release();
    }
    final GeoPoint anchor = _gestureAnchor!;

    // Put the centre wherever it has to be for the grabbed coordinate to stay
    // under the fingers.
    final Offset centrePixel =
        WebMercator.project(anchor, zoom) +
        Offset(camera.size.width / 2, camera.size.height / 2) -
        details.localFocalPoint;

    final MapCamera next = _placed(
      centre: WebMercator.unproject(centrePixel, zoom),
      zoom: zoom,
      size: camera.size,
    );
    if (next == camera) return;

    setState(() {
      _camera = next;
      _moved = true;
    });
  }

  void _onScaleEnd(ScaleEndDetails details) => _gestureAnchor = null;

  MapCamera _placed({
    required GeoPoint centre,
    required double zoom,
    required Size size,
  }) {
    return MapCamera(centre: _held(centre, zoom, size), zoom: zoom, size: size);
  }

  /// Holds the *viewport* inside the pan box, not the centre.
  ///
  /// Clamping the centre meant the box grew and shrank with the zoom in the
  /// wrong direction: zoomed in it did nothing, and zoomed out it let the
  /// framed circuit slide to a corner of the screen while the camera insisted
  /// it was still centred on it. Working in world pixels puts the constraint
  /// where it belongs — on what is actually visible.
  GeoPoint _held(GeoPoint centre, double zoom, Size size) {
    final GeoBounds limit = widget.bounds.padded(RlMap.panMargin);
    final Offset northWest = WebMercator.project(
      GeoPoint(latitude: limit.north, longitude: limit.west),
      zoom,
    );
    final Offset southEast = WebMercator.project(
      GeoPoint(latitude: limit.south, longitude: limit.east),
      zoom,
    );
    final Offset at = WebMercator.project(centre, zoom);

    return WebMercator.unproject(
      Offset(
        _within(at.dx, northWest.dx, southEast.dx, size.width),
        _within(at.dy, northWest.dy, southEast.dy, size.height),
      ),
      zoom,
    );
  }

  /// One axis of the clamp: half a viewport in from each edge, or the box's own
  /// middle when the viewport is wider than the box has room to give.
  static double _within(double value, double low, double high, double extent) {
    final double half = extent / 2;
    final double first = low + half;
    final double last = high - half;
    if (first > last) return (low + high) / 2;
    return value.clamp(first, last);
  }
}

/// The map's own affordances, grouped into one card rather than scattered.
class _MapControls extends StatelessWidget {
  const _MapControls({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    if (children.isEmpty) return const SizedBox.shrink();

    return AnimatedSize(
      duration: AppDurations.quick,
      curve: AppCurves.standard,
      alignment: Alignment.centerRight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Translucent for the same reason the attribution is: these belong
          // to the map, not to a panel parked on top of it.
          color: palette.surface.withValues(alpha: 0.92),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          border: Border.all(color: palette.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < children.length; i++) ...<Widget>[
              if (i > 0)
                SizedBox(
                  width: 30,
                  child: Divider(color: palette.hairline, height: 1),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One button in a [_MapControls] stack.
class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // No disabled colour of its own: RlPressable already fades a control it
    // cannot action, and dimming the icon as well double-fades it to nothing.
    return RlIconButton.plain(
      icon: Icon(icon, size: 22, color: context.palette.ink),
      semanticLabel: semanticLabel,
      onPressed: onPressed,
    );
  }
}

/// The tile grid for one camera.
///
/// Tiles exist at integer zooms only, so the nearest level is drawn and scaled
/// to meet the camera's fractional one. Scaling up by more than a factor of
/// two is visibly soft, which is why the level is rounded rather than floored.
class _TileLayer extends StatelessWidget {
  const _TileLayer({
    required this.camera,
    required this.tiles,
    this.levelsBack = 0,
  });

  final MapCamera camera;
  final MapTileSource tiles;

  /// How many levels coarser than the camera to draw. Zero is the sharp layer;
  /// anything else is the backdrop held under it.
  final int levelsBack;

  /// Two levels back is four tiles' worth of detail lost, which is soft but
  /// unmistakably the same map. One level is barely worth the draw; three is
  /// mush.
  static const int backdropLevels = 2;

  /// Tiles are placed at fractional pixel offsets, and neighbours that round
  /// apart leave a hairline of background showing through the seam. Half a
  /// pixel of overlap costs nothing and closes it.
  static const double _seam = 0.5;

  @override
  Widget build(BuildContext context) {
    final int zoom = (camera.zoom.round() - levelsBack).clamp(
      tiles.minZoom,
      tiles.maxZoom,
    );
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

/// The credits against the map's right edge.
class _Credits extends StatelessWidget {
  const _Credits({required this.stacked, required this.children});

  final bool stacked;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => stacked
      ? Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: AppSpacing.xxs,
          children: children,
        )
      : Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.xxs,
          runSpacing: AppSpacing.xxs,
          children: children,
        );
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
