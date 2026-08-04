import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/api/models/track_requests.dart';
import '../../../services/api/tracks_api.dart';
import 'track_sync_controller.dart';

/// What a tap on the map means right now.
///
/// A modal tool rather than three separate steps. Placing a track is not
/// linear — a driver walking the paddock remembers a corner they missed after
/// they have marked the splits — and a wizard that only goes forwards would
/// make that a restart.
enum TrackEditorTool {
  /// Two taps: the two posts of the start/finish line.
  start,

  /// One tap per apex.
  corners,

  /// Two taps each, one pair per sector split.
  sectors,
}

/// A track being drawn, before it exists anywhere.
@immutable
class TrackDraft {
  const TrackDraft({
    this.name = '',
    this.layoutName = '',
    this.tool = TrackEditorTool.start,
    this.startLine,
    this.corners = const <GeoPoint>[],
    this.splitLines = const <GeoSegment>[],
    this.pendingPost,
  });

  final String name;
  final String layoutName;
  final TrackEditorTool tool;

  final GeoSegment? startLine;
  final List<GeoPoint> corners;
  final List<GeoSegment> splitLines;

  /// The first post of a two-tap line, waiting for its partner. Held on the
  /// draft rather than in the screen so a rebuild — a rotation, a keyboard
  /// opening under the name field — cannot lose half a line.
  final GeoPoint? pendingPost;

  /// Everything placed so far, for framing the map and for the track's bounds.
  List<GeoPoint> get allPoints => <GeoPoint>[
    if (startLine != null) ...<GeoPoint>[startLine!.a, startLine!.b],
    ...corners,
    for (final GeoSegment split in splitLines) ...<GeoPoint>[split.a, split.b],
    if (pendingPost != null) pendingPost!,
  ];

  /// A start line is the one thing a lap timer cannot work without: it is what
  /// a lap is measured between. Corners and splits are analysis, and a layout
  /// is still useful with neither.
  bool get canPublish => name.trim().isNotEmpty && startLine != null;

  TrackDraft copyWith({
    String? name,
    String? layoutName,
    TrackEditorTool? tool,
    GeoSegment? startLine,
    List<GeoPoint>? corners,
    List<GeoSegment>? splitLines,
    GeoPoint? pendingPost,
    bool clearPendingPost = false,
  }) {
    return TrackDraft(
      name: name ?? this.name,
      layoutName: layoutName ?? this.layoutName,
      tool: tool ?? this.tool,
      startLine: startLine ?? this.startLine,
      corners: corners ?? this.corners,
      splitLines: splitLines ?? this.splitLines,
      pendingPost: clearPendingPost ? null : (pendingPost ?? this.pendingPost),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackDraft &&
          other.name == name &&
          other.layoutName == layoutName &&
          other.tool == tool &&
          other.startLine == startLine &&
          other.pendingPost == pendingPost &&
          listEquals(other.corners, corners) &&
          listEquals(other.splitLines, splitLines);

  @override
  int get hashCode => Object.hash(
    name,
    layoutName,
    tool,
    startLine,
    pendingPost,
    Object.hashAll(corners),
    Object.hashAll(splitLines),
  );
}

@immutable
class TrackEditorState {
  const TrackEditorState({
    this.draft = const TrackDraft(),
    this.isPublishing = false,
    this.failure,
    this.publishedTrackId,
  });

  final TrackDraft draft;
  final bool isPublishing;
  final AppFailure? failure;

  /// Set once Perseus has the track, and the screen's cue to leave.
  final String? publishedTrackId;

  TrackEditorState copyWith({
    TrackDraft? draft,
    bool? isPublishing,
    AppFailure? failure,
    String? publishedTrackId,
    bool clearFailure = false,
  }) {
    return TrackEditorState(
      draft: draft ?? this.draft,
      isPublishing: isPublishing ?? this.isPublishing,
      failure: clearFailure ? null : (failure ?? this.failure),
      publishedTrackId: publishedTrackId ?? this.publishedTrackId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackEditorState &&
          other.draft == draft &&
          other.isPublishing == isPublishing &&
          other.failure == failure &&
          other.publishedTrackId == publishedTrackId;

  @override
  int get hashCode =>
      Object.hash(draft, isPublishing, failure, publishedTrackId);
}

/// Drawing a track and publishing it.
///
/// Two requests, in order: the track, then its first configuration. They are
/// separate rows on the server and there is no combined endpoint, so a failure
/// between them leaves a named track with no layout — which is recoverable
/// (the track exists and can be given one) where the reverse would not be.
class TrackEditorController extends AutoDisposeNotifier<TrackEditorState> {
  TracksApi get _api => ref.read(tracksApiProvider);

  @override
  TrackEditorState build() => const TrackEditorState();

  void setName(String name) =>
      state = state.copyWith(draft: state.draft.copyWith(name: name));

  void setLayoutName(String name) =>
      state = state.copyWith(draft: state.draft.copyWith(layoutName: name));

  /// Switching tools abandons a half-placed line rather than carrying it over
  /// — the next tap means something different now, and pairing it with the
  /// previous tool's post would draw a line the driver never asked for.
  void setTool(TrackEditorTool tool) {
    state = state.copyWith(
      draft: state.draft.copyWith(tool: tool, clearPendingPost: true),
    );
  }

  /// A tap on the map, in the terms of whichever tool is active.
  void placeAt(GeoPoint point) {
    final TrackDraft draft = state.draft;

    switch (draft.tool) {
      case TrackEditorTool.corners:
        _update(draft.copyWith(corners: <GeoPoint>[...draft.corners, point]));

      case TrackEditorTool.start:
        final GeoPoint? first = draft.pendingPost;
        if (first == null) {
          _update(draft.copyWith(pendingPost: point));
          return;
        }
        // Replaces rather than appends: there is exactly one start line, and
        // drawing a second one means the first was wrong.
        _update(
          draft.copyWith(
            startLine: GeoSegment(a: first, b: point),
            clearPendingPost: true,
          ),
        );

      case TrackEditorTool.sectors:
        final GeoPoint? first = draft.pendingPost;
        if (first == null) {
          _update(draft.copyWith(pendingPost: point));
          return;
        }
        _update(
          draft.copyWith(
            splitLines: <GeoSegment>[
              ...draft.splitLines,
              GeoSegment(a: first, b: point),
            ],
            clearPendingPost: true,
          ),
        );
    }
  }

  /// Takes back the last thing the active tool placed.
  ///
  /// Scoped to the tool on purpose: undo on a screen with three kinds of mark
  /// has to be predictable, and "the last thing you did" across all of them
  /// would remove a corner while the driver is looking at the splits.
  void undo() {
    final TrackDraft draft = state.draft;
    if (draft.pendingPost != null) {
      _update(draft.copyWith(clearPendingPost: true));
      return;
    }

    switch (draft.tool) {
      case TrackEditorTool.start:
        if (draft.startLine == null) return;
        _update(
          TrackDraft(
            name: draft.name,
            layoutName: draft.layoutName,
            tool: draft.tool,
            corners: draft.corners,
            splitLines: draft.splitLines,
          ),
        );
      case TrackEditorTool.corners:
        if (draft.corners.isEmpty) return;
        _update(
          draft.copyWith(
            corners: draft.corners.sublist(0, draft.corners.length - 1),
          ),
        );
      case TrackEditorTool.sectors:
        if (draft.splitLines.isEmpty) return;
        _update(
          draft.copyWith(
            splitLines: draft.splitLines.sublist(
              0,
              draft.splitLines.length - 1,
            ),
          ),
        );
    }
  }

  /// Creates the track, then its layout.
  ///
  /// Returns the new track's id, or null when either request was refused.
  Future<String?> publish() async {
    final TrackDraft draft = state.draft;
    if (!draft.canPublish || state.isPublishing) return null;

    state = state.copyWith(isPublishing: true, clearFailure: true);
    try {
      final GeoBounds? bounds = GeoBounds.fromPoints(draft.allPoints);

      // `official` is deliberately not sent. It is the server's word for
      // "this is catalog data", and a client that could claim it would make
      // the flag meaningless.
      //
      // `length_m` is not sent either. It could be guessed from the corners,
      // but corners are apexes rather than a driven line, so the number would
      // be short by however much of the circuit sits between them — and a
      // length served as fact is worse than the null it replaced.
      final Result<ApiTrack> created = await _api.createTrack(
        CreateTrackRequest(
          name: draft.name.trim(),
          center: draft.startLine?.midpoint,
          bounds: bounds == null
              ? null
              : TrackBounds(
                  north: bounds.north,
                  east: bounds.east,
                  south: bounds.south,
                  west: bounds.west,
                ),
          types: const <TrackType>[TrackType.car],
        ),
      );

      final ApiTrack track;
      switch (created) {
        case Err<ApiTrack>(:final AppFailure failure):
          state = state.copyWith(isPublishing: false, failure: failure);
          return null;
        case Ok<ApiTrack>(:final ApiTrack value):
          track = value;
      }

      final Result<ApiTrackConfig> config = await _api.createTrackConfig(
        track.id,
        CreateTrackConfigRequest(
          name: draft.layoutName.trim().isEmpty
              ? _defaultLayoutName
              : draft.layoutName.trim(),
          isDefault: true,
          startLine: draft.startLine,
          splitLines: draft.splitLines.isEmpty ? null : draft.splitLines,
          corners: draft.corners.isEmpty ? null : draft.corners,
        ),
      );

      switch (config) {
        case Err<ApiTrackConfig>(:final AppFailure failure):
          state = state.copyWith(isPublishing: false, failure: failure);
          return null;
        case Ok<ApiTrackConfig>():
          // Pull it straight into the local catalog: the list reads from
          // there, so without this the driver is sent back to a screen that
          // does not yet show what they just made.
          await ref.read(trackSyncControllerProvider.notifier).sync();
          state = state.copyWith(
            isPublishing: false,
            publishedTrackId: track.id,
          );
          return track.id;
      }
    } finally {
      if (state.isPublishing) {
        state = state.copyWith(isPublishing: false);
      }
    }
  }

  /// What a layout is called when the driver did not name it. Most custom
  /// tracks have exactly one, and making them type "Main" to get past a
  /// required field would be ceremony.
  static const String _defaultLayoutName = 'Main';

  void _update(TrackDraft draft) =>
      state = state.copyWith(draft: draft, clearFailure: true);
}

final AutoDisposeNotifierProvider<TrackEditorController, TrackEditorState>
trackEditorControllerProvider =
    AutoDisposeNotifierProvider<TrackEditorController, TrackEditorState>(
      TrackEditorController.new,
      name: 'trackEditor',
    );
