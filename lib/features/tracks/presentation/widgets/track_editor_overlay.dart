import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/layout_draft.dart';

/// A pan that only claims a pointer landing on the selected mark.
///
/// [RlMap] pans and pinches through its own scale recognizer underneath this
/// one. An unconditional pan here would win the arena and freeze the map for
/// as long as anything was selected. Refusing the pointer in
/// [isPointerAllowed] hands it straight back, so a drag anywhere else pans
/// exactly as it did before — the editor never fights the map for it.
class MarkDragRecognizer extends PanGestureRecognizer {
  MarkDragRecognizer({required this.hitTest, super.debugOwner});

  /// Whether a down at this local position is on the selected mark.
  final bool Function(Offset localPosition) hitTest;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (!hitTest(event.localPosition)) return false;
    return super.isPointerAllowed(event);
  }
}

/// The marks a driver has placed, drawn over the tiles, and the gestures that
/// place and move them.
///
/// Painted rather than assembled from positioned widgets: a circuit can carry
/// forty apexes, and forty `Positioned` children rebuilt on every frame of a
/// pinch is the difference between a map that tracks the finger and one that
/// stutters.
class TrackEditorOverlay extends StatefulWidget {
  const TrackEditorOverlay({
    required this.draft,
    required this.camera,
    required this.onTap,
    required this.onDrag,
    super.key,
  });

  /// A finger is about 44 logical pixels. Hit-testing in screen space rather
  /// than in metres is deliberate: 44pt means the same thing at every zoom
  /// level, where "within five metres" is an unmissable target zoomed in and
  /// an impossible one zoomed out.
  static const double touchRadius = 22;

  final LayoutDraft draft;
  final MapCamera camera;
  final ValueChanged<GeoPoint> onTap;
  final ValueChanged<GeoPoint> onDrag;

  @override
  State<TrackEditorOverlay> createState() => _TrackEditorOverlayState();
}

class _TrackEditorOverlayState extends State<TrackEditorOverlay> {
  /// Where the selected mark is on screen, or null when nothing is selected.
  Offset? get _selectedAt {
    final MarkRef? ref = widget.draft.selection;
    if (ref == null) return null;
    final GeoPoint? point = widget.draft.pointOf(ref);
    return point == null ? null : widget.camera.toScreen(point);
  }

  bool _isOnSelection(Offset local) {
    final Offset? at = _selectedAt;
    if (at == null) return false;
    return (local - at).distance <= TrackEditorOverlay.touchRadius;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory<GestureRecognizer>>{
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (TapGestureRecognizer instance) {
                instance.onTapUp = (TapUpDetails details) =>
                    widget.onTap(widget.camera.toGeo(details.localPosition));
              },
            ),
        MarkDragRecognizer:
            GestureRecognizerFactoryWithHandlers<MarkDragRecognizer>(
              () => MarkDragRecognizer(hitTest: _isOnSelection),
              (MarkDragRecognizer instance) {
                instance.onUpdate = (DragUpdateDetails details) =>
                    widget.onDrag(widget.camera.toGeo(details.localPosition));
              },
            ),
      },
      child: CustomPaint(
        size: Size.infinite,
        painter: _EditorPainter(
          draft: widget.draft,
          camera: widget.camera,
          selectedAt: _selectedAt,
          start: palette.accent,
          corner: palette.ink,
          split: palette.inkMuted,
          halo: palette.canvas,
        ),
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter({
    required this.draft,
    required this.camera,
    required this.selectedAt,
    required this.start,
    required this.corner,
    required this.split,
    required this.halo,
  });

  final LayoutDraft draft;
  final MapCamera camera;
  final Offset? selectedAt;
  final Color start;
  final Color corner;
  final Color split;

  /// Drawn under every mark. Satellite and street tiles are busy enough that a
  /// thin coloured line disappears into them; a contrasting outline is what
  /// keeps a start line readable over both.
  final Color halo;

  static const double _lineWidth = 4;
  static const double _cornerRadius = 6;

  @override
  void paint(Canvas canvas, Size size) {
    for (final GeoSegment segment in draft.splitLines) {
      _line(canvas, segment, split);
    }
    // Both timing lines share a colour: they are the same kind of thing, and a
    // point-to-point venue has one of each.
    if (draft.startLine case final GeoSegment line) {
      _line(canvas, line, start);
    }
    if (draft.finishLine case final GeoSegment line) {
      _line(canvas, line, start);
    }
    for (final GeoPoint apex in draft.corners) {
      _dot(canvas, apex, corner);
    }
    // The half-placed post, so the driver can see the tap landed and what the
    // next one will connect to.
    if (draft.pendingPost case final GeoPoint post) {
      _dot(canvas, post, start, hollow: true);
    }
    if (selectedAt case final Offset at) {
      canvas
        ..drawCircle(
          at,
          TrackEditorOverlay.touchRadius,
          Paint()
            ..color = halo
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        )
        ..drawCircle(
          at,
          TrackEditorOverlay.touchRadius,
          Paint()
            ..color = start
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
  }

  void _line(Canvas canvas, GeoSegment segment, Color colour) {
    final Offset a = camera.toScreen(segment.a);
    final Offset b = camera.toScreen(segment.b);
    canvas
      ..drawLine(
        a,
        b,
        Paint()
          ..color = halo
          ..strokeWidth = _lineWidth + 3
          ..strokeCap = StrokeCap.round,
      )
      ..drawLine(
        a,
        b,
        Paint()
          ..color = colour
          ..strokeWidth = _lineWidth
          ..strokeCap = StrokeCap.round,
      );
  }

  void _dot(
    Canvas canvas,
    GeoPoint point,
    Color colour, {
    bool hollow = false,
  }) {
    final Offset at = camera.toScreen(point);
    canvas
      ..drawCircle(at, _cornerRadius + 1.5, Paint()..color = halo)
      ..drawCircle(
        at,
        _cornerRadius,
        Paint()
          ..color = colour
          ..style = hollow ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool shouldRepaint(_EditorPainter oldDelegate) =>
      oldDelegate.draft != draft ||
      oldDelegate.camera != camera ||
      oldDelegate.selectedAt != selectedAt ||
      oldDelegate.start != start ||
      oldDelegate.corner != corner ||
      oldDelegate.split != split ||
      oldDelegate.halo != halo;
}
