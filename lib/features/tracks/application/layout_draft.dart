import 'package:flutter/foundation.dart';

import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/track_geometry.dart';

/// What a tap on the map means right now.
///
/// A modal tool rather than a sequence of steps. Placing a track is not
/// linear — a driver walking the paddock remembers a corner they missed after
/// they have marked the splits — and a wizard that only goes forwards would
/// make that a restart.
enum TrackEditorTool { start, finish, sectors, corners }

/// Which kind of thing a [MarkRef] points at.
enum MarkKind { start, finish, split, corner }

/// One placed mark, by reference.
///
/// The indirection is what makes tapping the map, dragging, and picking a row
/// out of the rail one mechanism instead of three: each of them resolves to a
/// [MarkRef], and everything downstream works on that.
@immutable
class MarkRef {
  const MarkRef({required this.kind, required this.index, this.end});

  final MarkKind kind;

  /// Position within its kind. Always 0 for [MarkKind.start] and
  /// [MarkKind.finish], of which there is at most one each.
  final int index;

  /// Which post of a two-post line — 0 or 1. Null for a corner, which is a
  /// single point.
  final int? end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MarkRef &&
          other.kind == kind &&
          other.index == index &&
          other.end == end;

  @override
  int get hashCode => Object.hash(kind, index, end);

  @override
  String toString() => 'MarkRef($kind, $index, end: $end)';
}

/// A layout's geometry while it is being drawn, and which mark is selected.
///
/// Knows nothing about tracks, requests or storage. That separation is what
/// lets the same type back a brand-new track, a new layout on an existing
/// track, and an edit of a published one without carrying three sets of
/// unrelated fields around.
@immutable
class LayoutDraft {
  const LayoutDraft({
    this.startLine,
    this.finishLine,
    this.splitLines = const <GeoSegment>[],
    this.corners = const <GeoPoint>[],
    this.pendingPost,
    this.selection,
  });

  final GeoSegment? startLine;
  final GeoSegment? finishLine;
  final List<GeoSegment> splitLines;
  final List<GeoPoint> corners;

  /// The first post of a two-tap line, waiting for its partner. Held on the
  /// draft rather than in the screen so a rebuild — a rotation, a keyboard
  /// opening — cannot lose half a line.
  final GeoPoint? pendingPost;

  final MarkRef? selection;

  bool get isEmpty =>
      startLine == null &&
      finishLine == null &&
      splitLines.isEmpty &&
      corners.isEmpty &&
      pendingPost == null;

  /// Everything placed so far, for framing the map and for the track's bounds.
  List<GeoPoint> get allPoints => <GeoPoint>[
    if (startLine != null) ...<GeoPoint>[startLine!.a, startLine!.b],
    if (finishLine != null) ...<GeoPoint>[finishLine!.a, finishLine!.b],
    ...corners,
    for (final GeoSegment split in splitLines) ...<GeoPoint>[split.a, split.b],
    ?pendingPost,
  ];

  GeoBounds? get bounds => GeoBounds.fromPoints(allPoints);

  /// A tap, in the terms of [tool].
  LayoutDraft placeAt(GeoPoint point, TrackEditorTool tool) {
    switch (tool) {
      case TrackEditorTool.corners:
        return copyWith(
          corners: <GeoPoint>[...corners, point],
          clearSelection: true,
        );

      case TrackEditorTool.start:
        final GeoPoint? first = pendingPost;
        if (first == null) {
          return copyWith(pendingPost: point, clearSelection: true);
        }
        // Replaces rather than appends: there is exactly one start line, and
        // drawing a second one means the first was wrong.
        return copyWith(
          startLine: GeoSegment(a: first, b: point),
          clearPendingPost: true,
          clearSelection: true,
        );

      case TrackEditorTool.finish:
        final GeoPoint? first = pendingPost;
        if (first == null) {
          return copyWith(pendingPost: point, clearSelection: true);
        }
        return copyWith(
          finishLine: GeoSegment(a: first, b: point),
          clearPendingPost: true,
          clearSelection: true,
        );

      case TrackEditorTool.sectors:
        final GeoPoint? first = pendingPost;
        if (first == null) {
          return copyWith(pendingPost: point, clearSelection: true);
        }
        return copyWith(
          splitLines: <GeoSegment>[
            ...splitLines,
            GeoSegment(a: first, b: point),
          ],
          clearPendingPost: true,
          clearSelection: true,
        );
    }
  }

  /// Every mark the given tool has placed, in the order the rail lists them.
  List<MarkRef> marksFor(TrackEditorTool tool) {
    switch (tool) {
      case TrackEditorTool.start:
        return startLine == null
            ? const <MarkRef>[]
            : const <MarkRef>[MarkRef(kind: MarkKind.start, index: 0)];
      case TrackEditorTool.finish:
        return finishLine == null
            ? const <MarkRef>[]
            : const <MarkRef>[MarkRef(kind: MarkKind.finish, index: 0)];
      case TrackEditorTool.sectors:
        return <MarkRef>[
          for (int i = 0; i < splitLines.length; i++)
            MarkRef(kind: MarkKind.split, index: i),
        ];
      case TrackEditorTool.corners:
        return <MarkRef>[
          for (int i = 0; i < corners.length; i++)
            MarkRef(kind: MarkKind.corner, index: i),
        ];
    }
  }

  /// Where a mark sits, for framing and hit-testing. A line with no [MarkRef.end]
  /// resolves to its own midpoint, which is what "pan to this split" means.
  GeoPoint? pointOf(MarkRef ref) {
    switch (ref.kind) {
      case MarkKind.start:
        return _endOf(startLine, ref.end);
      case MarkKind.finish:
        return _endOf(finishLine, ref.end);
      case MarkKind.split:
        if (ref.index < 0 || ref.index >= splitLines.length) return null;
        return _endOf(splitLines[ref.index], ref.end);
      case MarkKind.corner:
        if (ref.index < 0 || ref.index >= corners.length) return null;
        return corners[ref.index];
    }
  }

  static GeoPoint? _endOf(GeoSegment? segment, int? end) {
    if (segment == null) return null;
    return switch (end) {
      0 => segment.a,
      1 => segment.b,
      _ => segment.midpoint,
    };
  }

  LayoutDraft copyWith({
    GeoSegment? startLine,
    GeoSegment? finishLine,
    List<GeoSegment>? splitLines,
    List<GeoPoint>? corners,
    GeoPoint? pendingPost,
    MarkRef? selection,
    bool clearPendingPost = false,
    bool clearSelection = false,
    bool clearStartLine = false,
    bool clearFinishLine = false,
  }) {
    return LayoutDraft(
      startLine: clearStartLine ? null : (startLine ?? this.startLine),
      finishLine: clearFinishLine ? null : (finishLine ?? this.finishLine),
      splitLines: splitLines ?? this.splitLines,
      corners: corners ?? this.corners,
      pendingPost: clearPendingPost ? null : (pendingPost ?? this.pendingPost),
      selection: clearSelection ? null : (selection ?? this.selection),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayoutDraft &&
          other.startLine == startLine &&
          other.finishLine == finishLine &&
          other.pendingPost == pendingPost &&
          other.selection == selection &&
          listEquals(other.splitLines, splitLines) &&
          listEquals(other.corners, corners);

  @override
  int get hashCode => Object.hash(
    startLine,
    finishLine,
    pendingPost,
    selection,
    Object.hashAll(splitLines),
    Object.hashAll(corners),
  );
}
