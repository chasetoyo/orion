import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/location/location_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_empty_state.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/location_access_controller.dart';
import '../../application/outline_trace.dart';
import '../../application/track_wizard_controller.dart';
import '../../application/tracks_providers.dart';
import 'timing_line_marks.dart';

/// The map card every map step of the wizard draws on.
///
/// Draws what the wizard knows — the outline (in sector colours once there is
/// a start line), the taps of a drawing, a live trace, and the timing lines —
/// and reports taps as positions on the ground with a finger's width in
/// metres, so the controller can snap them.
class WizardMap extends ConsumerWidget {
  const WizardMap({
    required this.state,
    required this.bounds,
    this.onTap,
    this.height = 380,
    super.key,
  });

  final TrackWizardState state;

  /// Held by the caller: [RlMap] re-frames whenever its bounds change, and a
  /// map that jumped on every tap would be unusable.
  final GeoBounds bounds;

  final void Function(GeoPoint point, double toleranceMetres)? onTap;
  final double height;

  /// Roughly a fingertip, in logical pixels.
  static const double _fingerPixels = 22;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);

    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
        child: RlMap(
          tiles: tiles,
          bounds: bounds,
          attribution: strings.mapAttribution,
          attributionSemanticLabel: strings.mapAttributionSemantics,
          recentreSemanticLabel: strings.mapRecentre,
          zoomInSemanticLabel: strings.trackEditorZoomIn,
          zoomOutSemanticLabel: strings.trackEditorZoomOut,
          onAttributionTap: () =>
              ref.read(linkServiceProvider).open(tiles.copyright),
          overlayBuilder: (BuildContext context, MapCamera camera) {
            final Widget paint = CustomPaint(
              size: Size.infinite,
              painter: _WizardPainter(
                state: state,
                camera: camera,
                palette: context.palette,
                marks: TimingLinePainter(
                  accent: context.palette.ink,
                  muted: context.palette.ink,
                  halo: context.palette.canvas,
                  onAccent: context.palette.canvas,
                  numberStyle: context.typography.labelSmall!.copyWith(
                    color: context.palette.canvas,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            );
            final void Function(GeoPoint, double)? tap = onTap;
            if (tap == null) return IgnorePointer(child: paint);
            // Taps only: drags and pinches fall through to the map, so finding
            // the next corner and tapping it stay one gesture surface.
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: (TapUpDetails details) => tap(
                camera.toGeo(details.localPosition),
                camera.metresPerPixel * _fingerPixels,
              ),
              child: paint,
            );
          },
        ),
      ),
    );
  }
}

class _WizardPainter extends CustomPainter {
  _WizardPainter({
    required this.state,
    required this.camera,
    required this.palette,
    required this.marks,
  });

  final TrackWizardState state;
  final MapCamera camera;
  final AppPalette palette;
  final TimingLinePainter marks;

  @override
  void paint(Canvas canvas, Size size) {
    switch (state.step) {
      case TrackWizardStep.drive:
        _polyline(canvas, state.trace, closed: false, colour: palette.accent);
        if (state.trace.isNotEmpty) {
          _dot(canvas, camera.toScreen(state.trace.last), palette.accent);
        }
      case TrackWizardStep.draw:
        final List<GeoPoint> taps = state.taps;
        if (taps.length >= 2) {
          final OutlineTrace smooth = OutlineTrace.smoothed(
            taps,
            closed: state.loopClosed,
          );
          _polyline(
            canvas,
            smooth.points,
            closed: state.loopClosed,
            colour: palette.accent,
          );
        }
        for (int i = 0; i < taps.length; i++) {
          final Offset at = camera.toScreen(taps[i]);
          if (i == taps.length - 1 && !state.loopClosed) {
            _ring(canvas, at);
          } else {
            canvas
              ..drawCircle(at, 5, Paint()..color = palette.canvas)
              ..drawCircle(at, 3.5, Paint()..color = palette.ink);
          }
        }
      case TrackWizardStep.start ||
          TrackWizardStep.sectors ||
          TrackWizardStep.review:
        _layout(canvas);
      case TrackWizardStep.basics || TrackWizardStep.outline:
        break;
    }
  }

  void _layout(Canvas canvas) {
    final OutlineTrace? outline = state.outline;
    if (outline == null) return;
    final double? start = state.start;
    final bool showSectors =
        start != null && state.step != TrackWizardStep.start;

    if (!showSectors) {
      _polyline(
        canvas,
        outline.points,
        closed: outline.closed,
        colour: palette.accent,
      );
    } else {
      final List<double> cuts = <double>[
        start,
        ...state.splits,
        if (outline.closed) start + outline.length else ?state.finish,
      ];
      if (!outline.closed) {
        _polyline(
          canvas,
          outline.points,
          closed: false,
          colour: palette.inkMuted,
        );
      }
      for (int i = 0; i + 1 < cuts.length; i++) {
        _polyline(
          canvas,
          outline.slice(cuts[i], cuts[i + 1]),
          closed: false,
          colour: palette.sectorTone(i),
        );
      }
    }

    if (start != null) {
      final GeoSegment line = outline.lineAcross(start);
      final Offset here = camera.toScreen(outline.pointAt(start));
      final Offset ahead = camera.toScreen(outline.pointAt(start + 8));
      marks.line(
        canvas,
        camera.toScreen(line.a),
        camera.toScreen(line.b),
        kind: TimingLineKind.start,
        withPosts: false,
        travel: ahead - here,
      );
    }
    final double? finish = state.finish;
    if (!state.isCircuit && finish != null) {
      final GeoSegment line = outline.lineAcross(finish);
      marks.line(
        canvas,
        camera.toScreen(line.a),
        camera.toScreen(line.b),
        kind: TimingLineKind.finish,
        withPosts: false,
      );
    }
    if (state.step != TrackWizardStep.start) {
      for (final double at in state.splits) {
        final GeoSegment line = outline.lineAcross(at);
        marks.line(
          canvas,
          camera.toScreen(line.a),
          camera.toScreen(line.b),
          kind: TimingLineKind.split,
          withPosts: false,
        );
      }
    }
  }

  void _polyline(
    Canvas canvas,
    List<GeoPoint> points, {
    required bool closed,
    required Color colour,
  }) {
    if (points.length < 2) return;
    final Path path = Path();
    final Offset first = camera.toScreen(points.first);
    path.moveTo(first.dx, first.dy);
    for (final GeoPoint p in points.skip(1)) {
      final Offset o = camera.toScreen(p);
      path.lineTo(o.dx, o.dy);
    }
    if (closed) path.close();
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(path, stroke(palette.canvas, 8))
      ..drawPath(path, stroke(colour, 4));
  }

  void _dot(Canvas canvas, Offset at, Color colour) {
    canvas
      ..drawCircle(at, 11, Paint()..color = colour.withValues(alpha: 0.25))
      ..drawCircle(at, 7, Paint()..color = palette.ink)
      ..drawCircle(at, 5, Paint()..color = colour);
  }

  void _ring(Canvas canvas, Offset at) {
    canvas
      ..drawCircle(at, 8, Paint()..color = palette.ink)
      ..drawCircle(at, 6, Paint()..color = palette.canvas)
      ..drawCircle(at, 4, Paint()..color = palette.ink);
  }

  @override
  bool shouldRepaint(_WizardPainter old) =>
      old.state != state || old.camera != camera || old.palette != palette;
}

/// [WizardMap], framed once and held.
///
/// Frames on the outline when there is one, else on what has been drawn, else
/// on the driver or the track's own centre. Re-frames only when the outline
/// itself changes — a re-trace, a reverse — never on a tap.
class FramedWizardMap extends ConsumerStatefulWidget {
  const FramedWizardMap({
    required this.state,
    this.onTap,
    this.height = 380,
    super.key,
  });

  final TrackWizardState state;
  final void Function(GeoPoint point, double toleranceMetres)? onTap;
  final double height;

  @override
  ConsumerState<FramedWizardMap> createState() => _FramedWizardMapState();
}

class _FramedWizardMapState extends ConsumerState<FramedWizardMap> {
  static const Distance _venueRadius = Distance.fromMetres(700);
  static const Distance _margin = Distance.fromMetres(40);

  /// Shared by every map of one wizard, so stepping from the drawing to the
  /// start line keeps the camera where the driver left it.
  WizardFrame get _memo => ref.watch(wizardFrameProvider(widget.state.target));

  GeoBounds? _resolve() {
    final TrackWizardState state = widget.state;
    final OutlineTrace? outline = state.outline;
    if (outline != null && state.step != TrackWizardStep.draw) {
      return outline.bounds?.padded(_margin);
    }
    final GeoBounds? drawn = GeoBounds.fromPoints(
      state.step == TrackWizardStep.drive ? state.trace : state.taps,
    );
    if (drawn != null && state.taps.length > 1) return drawn.padded(_margin);

    final String? trackId = state.target.trackId;
    if (trackId != null) {
      final GeoPoint? centre = ref
          .watch(trackByIdProvider(trackId))
          .valueOrNull
          ?.center;
      if (centre != null) return GeoBounds.around(centre, _venueRadius);
    }
    final GeoPoint? here = ref.watch(currentPositionProvider).valueOrNull;
    return here == null ? null : GeoBounds.around(here, _venueRadius);
  }

  @override
  Widget build(BuildContext context) {
    final OutlineTrace? outline = widget.state.outline;
    // A new outline re-frames only when it does not already fit: one drawn on
    // this very map does, and jumping the camera under the finger that just
    // drew it would lose the driver's place.
    final WizardFrame memo = _memo;
    final GeoBounds? held = memo.frame;
    final bool fits =
        held != null && outline != null && outline.points.every(held.contains);
    // Once there is an outline to place lines on, it is what the map is
    // about: frame on it, the same way on every step that uses it.
    final bool placing =
        outline != null &&
        widget.state.step != TrackWizardStep.draw &&
        widget.state.step != TrackWizardStep.drive;
    if (placing && !identical(outline, memo.outline)) {
      memo.frame = _resolve();
    } else if (held == null || (!identical(outline, memo.outline) && !fits)) {
      final GeoBounds? frame = _resolve();
      if (frame != null) memo.frame = frame;
    }
    memo.outline = outline;
    final GeoBounds? frame = memo.frame;
    if (frame == null) {
      return SizedBox(height: widget.height, child: const _NeedsLocation());
    }
    return WizardMap(
      state: widget.state,
      bounds: frame,
      onTap: widget.onTap,
      height: widget.height,
    );
  }
}

/// No position and nothing to frame on, so there is no map yet.
class _NeedsLocation extends ConsumerWidget {
  const _NeedsLocation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
      ),
      child: RlEmptyState(
        glyph: RlGlyphs.crosshair,
        title: strings.trackEditorNoLocationTitle,
        message: strings.trackEditorNoLocationBody,
        actionLabel: strings.tracksLocationAllow,
        onAction: ref.read(locationAccessControllerProvider.notifier).request,
      ),
    );
  }
}

/// Where one wizard's maps are framed. Mutable on purpose and never listened
/// to: changing it must not rebuild anything, only be there for the next map.
///
/// The screens that host the maps watch [wizardFrameProvider] to keep it for
/// their whole life — the maps of consecutive steps are different widgets, and
/// a frame that lived only as long as one of them would re-frame on every
/// step.
class WizardFrame {
  GeoBounds? frame;
  OutlineTrace? outline;
}

final AutoDisposeProviderFamily<WizardFrame, TrackWizardTarget>
wizardFrameProvider = Provider.autoDispose
    .family<WizardFrame, TrackWizardTarget>(
      (Ref ref, TrackWizardTarget _) => WizardFrame(),
      name: 'wizardFrame',
    );
