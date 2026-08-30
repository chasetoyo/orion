import 'package:flutter/foundation.dart';

import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/track_geometry.dart';

/// What a tap on the map means right now.
///
/// A tool rather than a step, even though the editor now walks through them in
/// order. The two are separate on purpose: [TrackEditorStep] decides which
/// tool is live and what the chrome says, and the draft only ever needs to
/// know what the next tap means.
///
/// Corners used to be a fourth. They were never a timing input —
/// `LapCrossingDetector` takes a start line and nothing else — so tapping out
/// apexes bought a drawing, and a worse one than the driving line a single
/// completed lap backfills.
enum TrackEditorTool { start, finish, sectors }

/// Which kind of thing a [MarkRef] points at.
enum MarkKind { start, finish, split }

/// Where the driver is in the authoring flow.
///
/// Five steps, and the order is the order they are numbered in. It is not a
/// one-way wizard: the header's title opens the step list and any step is
/// reachable from it, because nothing a step placed is thrown away by leaving
/// it. What the sequence buys is that a driver standing in a paddock is asked
/// one question at a time instead of being handed a dock of modal tools.
enum TrackEditorStep {
  start,
  finish,
  sectors,
  details,
  review;

  /// 1-based, for "step 3 of 5".
  int get number => index + 1;

  static int get count => values.length;

  /// What a tap on the map means during this step, or null for the two steps
  /// that are not drawn on.
  TrackEditorTool? get tool => switch (this) {
    TrackEditorStep.start => TrackEditorTool.start,
    TrackEditorStep.finish => TrackEditorTool.finish,
    TrackEditorStep.sectors => TrackEditorTool.sectors,
    TrackEditorStep.details || TrackEditorStep.review => null,
  };

  /// Whether the map is the surface being worked on, as opposed to a backdrop
  /// behind a panel.
  bool get isPlacing => tool != null;

  TrackEditorStep? get next =>
      index + 1 < values.length ? values[index + 1] : null;
}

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

  /// Which post of a two-post line — 0 or 1. Null when the reference means
  /// the whole line, which is what the step list hands back.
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
    this.pendingPost,
    this.selection,
  });

  final GeoSegment? startLine;
  final GeoSegment? finishLine;
  final List<GeoSegment> splitLines;

  /// The first post of a two-tap line, waiting for its partner. Held on the
  /// draft rather than in the screen so a rebuild — a rotation, a keyboard
  /// opening — cannot lose half a line.
  final GeoPoint? pendingPost;

  final MarkRef? selection;

  bool get isEmpty =>
      startLine == null &&
      finishLine == null &&
      splitLines.isEmpty &&
      pendingPost == null;

  /// Everything placed so far, for framing the map and for the track's bounds.
  List<GeoPoint> get allPoints => <GeoPoint>[
    if (startLine != null) ...<GeoPoint>[startLine!.a, startLine!.b],
    if (finishLine != null) ...<GeoPoint>[finishLine!.a, finishLine!.b],
    for (final GeoSegment split in splitLines) ...<GeoPoint>[split.a, split.b],
    ?pendingPost,
  ];

  GeoBounds? get bounds => GeoBounds.fromPoints(allPoints);

  /// A tap, in the terms of [tool].
  LayoutDraft placeAt(GeoPoint point, TrackEditorTool tool) {
    switch (tool) {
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

  /// Every selectable point, paired with the reference that names it. Lines
  /// contribute their two posts rather than themselves, because a post is what
  /// a finger lands on and what a drag moves.
  List<(MarkRef, GeoPoint)> get _selectable => <(MarkRef, GeoPoint)>[
    if (startLine case final GeoSegment line) ...<(MarkRef, GeoPoint)>[
      (const MarkRef(kind: MarkKind.start, index: 0, end: 0), line.a),
      (const MarkRef(kind: MarkKind.start, index: 0, end: 1), line.b),
    ],
    if (finishLine case final GeoSegment line) ...<(MarkRef, GeoPoint)>[
      (const MarkRef(kind: MarkKind.finish, index: 0, end: 0), line.a),
      (const MarkRef(kind: MarkKind.finish, index: 0, end: 1), line.b),
    ],
    for (int i = 0; i < splitLines.length; i++) ...<(MarkRef, GeoPoint)>[
      (MarkRef(kind: MarkKind.split, index: i, end: 0), splitLines[i].a),
      (MarkRef(kind: MarkKind.split, index: i, end: 1), splitLines[i].b),
    ],
  ];

  /// Just the positions of [_selectable], for hit-testing a finger against the
  /// map before deciding whether a drag belongs to the editor or to the map
  /// underneath it. The reference is not needed to answer that.
  List<GeoPoint> get draggablePoints => <GeoPoint>[
    for (final (MarkRef _, GeoPoint at) in _selectable) at,
  ];

  /// Selects the mark nearest [point], or clears the selection when the
  /// nearest is further than [toleranceMetres].
  ///
  /// Clearing on a miss is deliberate. A selection that survived a tap in open
  /// ground would silently capture the next drag, and the driver would move a
  /// mark they had stopped thinking about.
  LayoutDraft selectAt(GeoPoint point, {required double toleranceMetres}) {
    MarkRef? best;
    double bestMetres = double.infinity;

    for (final (MarkRef ref, GeoPoint at) in _selectable) {
      final double metres = haversineBetween(point, at).metres;
      if (metres < bestMetres) {
        bestMetres = metres;
        best = ref;
      }
    }

    if (best == null || bestMetres > toleranceMetres) {
      return copyWith(clearSelection: true);
    }
    return copyWith(selection: best);
  }

  /// Puts the selected mark at [to]. A no-op when nothing is selected, so a
  /// stray drag cannot invent a mark.
  LayoutDraft moveSelected(GeoPoint to) {
    final MarkRef? ref = selection;
    if (ref == null) return this;

    switch (ref.kind) {
      case MarkKind.start:
        final GeoSegment? moved = _movedSegment(startLine, ref.end, to);
        return moved == null ? this : copyWith(startLine: moved);
      case MarkKind.finish:
        final GeoSegment? moved = _movedSegment(finishLine, ref.end, to);
        return moved == null ? this : copyWith(finishLine: moved);
      case MarkKind.split:
        if (ref.index < 0 || ref.index >= splitLines.length) return this;
        final GeoSegment? moved = _movedSegment(
          splitLines[ref.index],
          ref.end,
          to,
        );
        if (moved == null) return this;
        return copyWith(
          splitLines: <GeoSegment>[
            for (int i = 0; i < splitLines.length; i++)
              if (i == ref.index) moved else splitLines[i],
          ],
        );
    }
  }

  /// Removes the selected mark. Selecting a post removes the whole line: half
  /// a start line times nothing, and a lone post reads as a mark placed on
  /// purpose.
  LayoutDraft deleteSelected() {
    final MarkRef? ref = selection;
    if (ref == null) return this;

    switch (ref.kind) {
      case MarkKind.start:
        return copyWith(clearStartLine: true, clearSelection: true);
      case MarkKind.finish:
        return copyWith(clearFinishLine: true, clearSelection: true);
      case MarkKind.split:
        if (ref.index < 0 || ref.index >= splitLines.length) return this;
        return copyWith(
          splitLines: <GeoSegment>[
            for (int i = 0; i < splitLines.length; i++)
              if (i != ref.index) splitLines[i],
          ],
          clearSelection: true,
        );
    }
  }

  static GeoSegment? _movedSegment(GeoSegment? segment, int? end, GeoPoint to) {
    if (segment == null) return null;
    return switch (end) {
      0 => GeoSegment(a: to, b: segment.b),
      1 => GeoSegment(a: segment.a, b: to),
      // A whole-line reference, which the rail produces. Dragging one is not
      // offered, so there is nothing sensible to move.
      _ => null,
    };
  }

  LayoutDraft copyWith({
    GeoSegment? startLine,
    GeoSegment? finishLine,
    List<GeoSegment>? splitLines,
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
          listEquals(other.splitLines, splitLines);

  @override
  int get hashCode => Object.hash(
    startLine,
    finishLine,
    pendingPost,
    selection,
    Object.hashAll(splitLines),
  );
}
