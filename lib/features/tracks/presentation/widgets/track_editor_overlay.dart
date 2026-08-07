import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../services/api/models/track_geometry.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/layout_draft.dart';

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
    super.key,
  });

  /// A finger is about 44 logical pixels. Hit-testing in screen space rather
  /// than in metres is deliberate: 44pt means the same thing at every zoom
  /// level, where "within five metres" is an unmissable target zoomed in and
  /// an impossible one zoomed out.
  static const double touchRadius = 24;

  final LayoutDraft draft;
  final MapCamera camera;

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
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory<GestureRecognizer>>{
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
          timing: palette.accent,
          corner: palette.ink,
          split: palette.inkMuted,
          halo: palette.canvas,
          numberStyle: context.typography.labelSmall!.copyWith(
            color: palette.canvas,
            fontWeight: FontWeight.w700,
            height: 1,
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
    required this.timing,
    required this.corner,
    required this.split,
    required this.halo,
    required this.numberStyle,
  });

  final LayoutDraft draft;
  final MapCamera camera;
  final Offset? selectedAt;
  final bool isDragging;

  /// Start and finish share a colour: they are the same kind of thing, and a
  /// point-to-point venue has one of each.
  final Color timing;
  final Color corner;
  final Color split;

  /// Drawn under every mark. Satellite and street tiles are busy enough that a
  /// thin coloured line disappears into them; a contrasting outline is what
  /// keeps a start line readable over both.
  final Color halo;

  final TextStyle numberStyle;

  static const double _lineWidth = 5;
  static const double _postRadius = 7;
  static const double _apexRadius = 9;

  /// How far past the gate line its end caps stand. A bare segment between two
  /// dots reads as a route; the caps make it read as something you drive
  /// through, which is what a timing line is.
  static const double _capLength = 9;

  @override
  void paint(Canvas canvas, Size size) {
    // A forty-apex circuit zoomed into one hairpin is thirty-nine marks off
    // screen, and each one skipped here is a text layout not performed. The
    // margin is generous on purpose: a line with both posts just outside the
    // viewport still crosses it, and culling on the posts alone would drop it.
    final Rect drawable = (Offset.zero & size).inflate(size.longestSide);

    for (final GeoSegment segment in draft.splitLines) {
      _gate(canvas, drawable, segment, split);
    }
    if (draft.startLine case final GeoSegment line) {
      _gate(canvas, drawable, line, timing);
    }
    if (draft.finishLine case final GeoSegment line) {
      _gate(canvas, drawable, line, timing);
    }

    for (int i = 0; i < draft.corners.length; i++) {
      final Offset at = camera.toScreen(draft.corners[i]);
      if (!drawable.contains(at)) continue;
      _apex(canvas, at, i + 1);
    }

    // The half-placed post, so the driver can see the tap landed and what the
    // next one will connect to.
    if (draft.pendingPost case final GeoPoint post) {
      _pending(canvas, camera.toScreen(post));
    }

    if (selectedAt case final Offset at) {
      _selection(canvas, at);
    }
  }

  /// A timing line: the segment, a cap standing off each end, and a post on
  /// each end you can grab.
  void _gate(Canvas canvas, Rect drawable, GeoSegment segment, Color colour) {
    final Offset a = camera.toScreen(segment.a);
    final Offset b = camera.toScreen(segment.b);
    if (!drawable.contains(a) && !drawable.contains(b)) return;

    final Offset along = b - a;
    final double length = along.distance;
    // Two posts dropped on the same spot have no direction to stand a cap
    // across. Rare, and a division by zero either way.
    final Offset across = length < 1e-3
        ? Offset.zero
        : Offset(-along.dy, along.dx) / length * _capLength;

    canvas
      ..drawLine(a, b, _stroke(halo, _lineWidth + 4))
      ..drawLine(a, b, _stroke(colour, _lineWidth));

    if (across != Offset.zero) {
      for (final Offset end in <Offset>[a, b]) {
        canvas
          ..drawLine(end - across, end + across, _stroke(halo, _lineWidth + 3))
          ..drawLine(end - across, end + across, _stroke(colour, _lineWidth));
      }
    }

    for (final Offset end in <Offset>[a, b]) {
      _handle(canvas, end, _postRadius, colour);
    }
  }

  void _apex(Canvas canvas, Offset at, int number) {
    _handle(canvas, at, _apexRadius, corner);

    final TextPainter label = TextPainter(
      text: TextSpan(text: '$number', style: numberStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    // Numbered because "corner 7" is how a driver talks about a circuit, and
    // an unlabelled row of identical dots is not something you can check
    // against the track you are standing on.
    label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
  }

  void _pending(Canvas canvas, Offset at) {
    canvas
      ..drawCircle(at, _postRadius + 2, Paint()..color = halo)
      ..drawCircle(at, _postRadius, _stroke(timing, 3))
      // A second, wider ring: a lone post means the editor is mid-line and
      // waiting, which is worth saying louder than "there is a dot here".
      ..drawCircle(
        at,
        _postRadius + 7,
        _stroke(timing.withValues(alpha: 0.45), 2),
      );
  }

  void _selection(Canvas canvas, Offset at) {
    final double radius = TrackEditorOverlay.touchRadius + (isDragging ? 6 : 0);
    canvas
      ..drawCircle(at, radius, Paint()..color = timing.withValues(alpha: 0.14))
      ..drawCircle(at, radius, _stroke(halo, 4))
      ..drawCircle(at, radius, _stroke(timing, 2));
  }

  /// A grabbable dot: halo ring, fill, and a rim in the halo colour so it holds
  /// its edge over a dark tile as well as a pale one.
  void _handle(Canvas canvas, Offset at, double radius, Color colour) {
    canvas
      ..drawCircle(at, radius + 2, Paint()..color = halo)
      ..drawCircle(at, radius, Paint()..color = colour);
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
      oldDelegate.timing != timing ||
      oldDelegate.corner != corner ||
      oldDelegate.split != split ||
      oldDelegate.halo != halo ||
      oldDelegate.numberStyle != numberStyle;
}
