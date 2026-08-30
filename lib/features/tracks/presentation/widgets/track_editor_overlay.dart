import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/layout_draft.dart';
import 'timing_line_marks.dart';

/// A pan that only claims a pointer landing on a placed mark.
///
/// [RlMap] pans and pinches through its own scale recognizer underneath this
/// one. An unconditional pan here would win the arena and freeze the map for
/// as long as anything was placed. Refusing the pointer in [isPointerAllowed]
/// hands it straight back, so a drag anywhere else pans exactly as it did
/// before — the editor never fights the map for it.
class MarkDragRecognizer extends PanGestureRecognizer {
  MarkDragRecognizer({required this.hitTest, super.debugOwner});

  /// Whether a down at this local position is on a mark that can be dragged.
  final bool Function(Offset localPosition) hitTest;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (!hitTest(event.localPosition)) return false;
    return super.isPointerAllowed(event);
  }
}

/// The marks a driver has placed, drawn over the tiles, and the gestures that
/// place, select and move them.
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
    required this.onGrab,
    required this.onDrag,
    this.isInteractive = true,
    super.key,
  });

  /// A finger is about 44 logical pixels. Hit-testing in screen space rather
  /// than in metres is deliberate: 44pt means the same thing at every zoom
  /// level, where "within five metres" is an unmissable target zoomed in and
  /// an impossible one zoomed out.
  static const double touchRadius = 24;

  final LayoutDraft draft;
  final MapCamera camera;

  /// Whether this step places anything. False on the two steps that only show
  /// the lines: the overlay still paints them, but claims no gestures at all,
  /// so the map behind a panel pans and pinches as if nothing were on top of
  /// it and a stray tap cannot draw a split.
  final bool isInteractive;

  /// A tap anywhere on the map, with the tolerance a fingertip covers at this
  /// zoom. The controller decides whether that means select or place.
  final void Function(GeoPoint point, double toleranceMetres) onTap;

  /// A drag beginning on a mark. Returns whether one was caught, which is what
  /// tells the overlay to keep painting the drag.
  final bool Function(GeoPoint point, double toleranceMetres) onGrab;

  final ValueChanged<GeoPoint> onDrag;

  @override
  State<TrackEditorOverlay> createState() => _TrackEditorOverlayState();
}

class _TrackEditorOverlayState extends State<TrackEditorOverlay> {
  /// Set while a mark is being dragged, so the painter can lift it.
  bool _dragging = false;

  /// The tolerance a fingertip covers on the ground, right now.
  double get _toleranceMetres =>
      TrackEditorOverlay.touchRadius * widget.camera.metresPerPixel;

  /// Where the selected mark is on screen, or null when nothing is selected.
  Offset? get _selectedAt {
    final MarkRef? ref = widget.draft.selection;
    if (ref == null) return null;
    final GeoPoint? point = widget.draft.pointOf(ref);
    return point == null ? null : widget.camera.toScreen(point);
  }

  /// Whether a pointer here is over something draggable.
  ///
  /// Every post and apex, not just the selected one. Requiring a mark to be
  /// selected before it would accept a drag meant moving one always cost two
  /// gestures, and the first of them had no feedback until it landed.
  bool _isOnAMark(Offset local) {
    if (!widget.isInteractive) return false;
    for (final GeoPoint point in widget.draft.draggablePoints) {
      final Offset at = widget.camera.toScreen(point);
      if ((local - at).distance <= TrackEditorOverlay.touchRadius) return true;
    }
    return false;
  }

  void _onDragStart(DragStartDetails details) {
    final bool caught = widget.onGrab(
      widget.camera.toGeo(details.localPosition),
      _toleranceMetres,
    );
    if (caught != _dragging) setState(() => _dragging = caught);
  }

  void _onDragUpdate(DragUpdateDetails details) =>
      widget.onDrag(widget.camera.toGeo(details.localPosition));

  void _onDragEnd(DragEndDetails details) => _onDragCancel();

  void _onDragCancel() {
    if (_dragging) setState(() => _dragging = false);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RawGestureDetector(
      behavior: widget.isInteractive
          ? HitTestBehavior.opaque
          : HitTestBehavior.translucent,
      gestures: !widget.isInteractive
          ? const <Type, GestureRecognizerFactory<GestureRecognizer>>{}
          : <Type, GestureRecognizerFactory<GestureRecognizer>>{
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (TapGestureRecognizer instance) {
                      instance.onTapUp = (TapUpDetails details) => widget.onTap(
                        widget.camera.toGeo(details.localPosition),
                        _toleranceMetres,
                      );
                    },
                  ),
              MarkDragRecognizer:
                  GestureRecognizerFactoryWithHandlers<MarkDragRecognizer>(
                    () => MarkDragRecognizer(hitTest: _isOnAMark),
                    (MarkDragRecognizer instance) {
                      instance
                        ..onStart = _onDragStart
                        ..onUpdate = _onDragUpdate
                        ..onEnd = _onDragEnd
                        ..onCancel = _onDragCancel;
                    },
                  ),
            },
      child: CustomPaint(
        size: Size.infinite,
        painter: _EditorPainter(
          draft: widget.draft,
          camera: widget.camera,
          selectedAt: _selectedAt,
          isDragging: _dragging,
          marks: TimingLinePainter(
            accent: palette.accent,
            muted: palette.inkMuted,
            halo: palette.canvas,
            onAccent: palette.onAccent,
            numberStyle: context.typography.labelSmall!.copyWith(
              color: palette.onAccent,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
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
    required this.isDragging,
    required this.marks,
  });

  final LayoutDraft draft;
  final MapCamera camera;
  final Offset? selectedAt;
  final bool isDragging;

  /// The shared vocabulary of forms, so a line placed here looks the same as
  /// the one the track map draws afterwards.
  final TimingLinePainter marks;

  @override
  void paint(Canvas canvas, Size size) {
    // A circuit zoomed into one hairpin is most of its splits off screen, and
    // each one skipped here is a text layout not performed. The margin is
    // generous on purpose: a line with both posts just outside the viewport
    // still crosses it, and culling on the posts alone would drop it.
    final Rect drawable = (Offset.zero & size).inflate(size.longestSide);

    for (final ({GeoSegment segment, TimingLineKind kind, int? number}) line
        in timingLinesOf(
          startLine: draft.startLine,
          finishLine: draft.finishLine,
          splitLines: draft.splitLines,
        )) {
      final Offset a = camera.toScreen(line.segment.a);
      final Offset b = camera.toScreen(line.segment.b);
      if (!drawable.contains(a) && !drawable.contains(b)) continue;
      marks.line(canvas, a, b, kind: line.kind, number: line.number);
    }

    // The half-placed post, so the driver can see the tap landed and what the
    // next one will connect to.
    if (draft.pendingPost case final GeoPoint post) {
      marks.pending(canvas, camera.toScreen(post));
    }

    if (selectedAt case final Offset at) {
      _selection(canvas, at);
    }
  }

  void _selection(Canvas canvas, Offset at) {
    final double radius = TrackEditorOverlay.touchRadius + (isDragging ? 6 : 0);
    canvas
      ..drawCircle(
        at,
        radius,
        Paint()..color = marks.accent.withValues(alpha: 0.14),
      )
      ..drawCircle(at, radius, _stroke(marks.halo, 4))
      ..drawCircle(at, radius, _stroke(marks.accent, 2));
  }

  static Paint _stroke(Color colour, double width) => Paint()
    ..color = colour
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_EditorPainter oldDelegate) =>
      oldDelegate.draft != draft ||
      oldDelegate.camera != camera ||
      oldDelegate.selectedAt != selectedAt ||
      oldDelegate.isDragging != isDragging ||
      oldDelegate.marks != marks;
}
