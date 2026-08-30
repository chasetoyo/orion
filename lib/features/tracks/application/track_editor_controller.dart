import 'dart:async';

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
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_track.dart';
import 'layout_draft.dart';
import 'track_editor_target.dart';
import 'track_sync_controller.dart';

@immutable
class TrackEditorState {
  const TrackEditorState({
    required this.target,
    this.draft = const LayoutDraft(),
    this.step = TrackEditorStep.start,
    this.name = '',
    this.layoutName = '',
    this.types = const <TrackType>[TrackType.car],
    this.isSaving = false,
    this.failure,
    this.createdTrackId,
    this.savedTrackId,
    this.historyDepth = 0,
    this.finishArmed = false,
  });

  final TrackEditorTarget target;
  final LayoutDraft draft;
  final TrackEditorStep step;
  final String name;
  final String layoutName;
  final List<TrackType> types;
  final bool isSaving;
  final AppFailure? failure;

  /// How many steps back the editor can go. Mirrored out of the controller's
  /// snapshot stack so the undo control rebuilds when it empties — the stack
  /// itself stays out of the state, where comparing two of them on every tap
  /// would cost more than the feature.
  final int historyDepth;

  /// Whether step 2 has been told a finish line is actually wanted.
  ///
  /// Step 2's resting state is a question, not a tool: most circuits finish
  /// where they start, and a driver who taps the map there before answering it
  /// would otherwise draw a finish line they never meant to have. Placing only
  /// starts once "Place a line" says so — or once there is already a line,
  /// which is the case an edit is seeded into.
  final bool finishArmed;

  bool get isPlacingFinish => finishArmed || draft.finishLine != null;

  bool get canUndo => historyDepth > 0;

  /// What a tap on the map means right now. Null on the two steps that are
  /// not drawn on, where the map is a backdrop, and on an unanswered step 2.
  TrackEditorTool? get tool =>
      step == TrackEditorStep.finish && !isPlacingFinish ? null : step.tool;

  /// Whether the current step has anything of its own to throw away — what
  /// the header's restart control acts on. Review owns nothing: it only shows
  /// what the four steps before it produced.
  bool get canRestartStep => switch (step) {
    TrackEditorStep.start =>
      draft.startLine != null || draft.pendingPost != null,
    TrackEditorStep.finish =>
      draft.finishLine != null || draft.pendingPost != null || finishArmed,
    TrackEditorStep.sectors =>
      draft.splitLines.isNotEmpty || draft.pendingPost != null,
    TrackEditorStep.details => name.isNotEmpty || layoutName.isNotEmpty,
    TrackEditorStep.review => false,
  };

  /// Whether the step is finished enough to move on from.
  ///
  /// Only two steps gate anything. A start line is what a lap is measured
  /// between, so nothing can proceed without one; a track needs a name before
  /// it can be saved, and the dead button is the whole message. Finish and
  /// sectors are both legitimately empty — most circuits finish where they
  /// start, and a layout with no splits still times laps.
  bool get canAdvance => switch (step) {
    TrackEditorStep.start => !target.needsMap || draft.startLine != null,
    TrackEditorStep.details => !target.needsTrackName || name.trim().isNotEmpty,
    TrackEditorStep.finish ||
    TrackEditorStep.sectors ||
    TrackEditorStep.review => true,
  };

  /// Set when a [NewTrack] save created the track but the layout request then
  /// failed. Retrying sends only the layout, so the driver does not end up
  /// with two tracks of the same name.
  final String? createdTrackId;

  /// Set once the server has everything, and the screen's cue to leave.
  final String? savedTrackId;

  /// A start line is the one thing a lap timer cannot work without: it is what
  /// a lap is measured between. A finish line and splits are both optional —
  /// most circuits finish where they start, and a layout with no splits still
  /// times laps.
  bool get canSave {
    if (isSaving) return false;
    if (target.needsTrackName && name.trim().isEmpty) return false;
    if (target.needsMap && draft.startLine == null) return false;
    return true;
  }

  TrackEditorState copyWith({
    LayoutDraft? draft,
    TrackEditorStep? step,
    String? name,
    String? layoutName,
    List<TrackType>? types,
    bool? isSaving,
    AppFailure? failure,
    String? createdTrackId,
    String? savedTrackId,
    int? historyDepth,
    bool? finishArmed,
    bool clearFailure = false,
  }) {
    return TrackEditorState(
      target: target,
      draft: draft ?? this.draft,
      step: step ?? this.step,
      name: name ?? this.name,
      layoutName: layoutName ?? this.layoutName,
      types: types ?? this.types,
      isSaving: isSaving ?? this.isSaving,
      failure: clearFailure ? null : (failure ?? this.failure),
      createdTrackId: createdTrackId ?? this.createdTrackId,
      savedTrackId: savedTrackId ?? this.savedTrackId,
      historyDepth: historyDepth ?? this.historyDepth,
      finishArmed: finishArmed ?? this.finishArmed,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackEditorState &&
          other.target == target &&
          other.draft == draft &&
          other.step == step &&
          other.name == name &&
          other.layoutName == layoutName &&
          other.isSaving == isSaving &&
          other.failure == failure &&
          other.createdTrackId == createdTrackId &&
          other.savedTrackId == savedTrackId &&
          other.historyDepth == historyDepth &&
          other.finishArmed == finishArmed &&
          listEquals(other.types, types);

  @override
  int get hashCode => Object.hash(
    target,
    draft,
    step,
    name,
    layoutName,
    isSaving,
    failure,
    createdTrackId,
    savedTrackId,
    historyDepth,
    finishArmed,
    Object.hashAll(types),
  );
}

/// Drawing a layout and saving it, wherever it belongs.
///
/// One controller for four write paths — a new track, a new layout on an
/// existing one, an edit of a published layout, and an edit of a track's own
/// name — because they differ only in which requests [save] sends. The target
/// carries the ids each path needs, so there is no mode with a missing id.
class TrackEditorController
    extends AutoDisposeFamilyNotifier<TrackEditorState, TrackEditorTarget> {
  TracksApi get _api => ref.read(tracksApiProvider);

  /// Completes once the draft has been seeded from the local catalog, or
  /// immediately when there is nothing to seed. Tests await it; the screen
  /// simply rebuilds when the state lands.
  Future<void> get ready => _ready;
  Future<void> _ready = Future<void>.value();

  @override
  TrackEditorState build(TrackEditorTarget arg) {
    final TrackEditorState empty = TrackEditorState(target: arg);
    final String? trackId = arg.trackId;
    if (trackId == null) return empty;

    // Seeded from the local catalog rather than a fetch: the driver reached
    // this screen from a list that is already backed by it, and a spinner over
    // data we hold would be ceremony. Read once rather than watched, because
    // the sync [save] runs afterwards would otherwise reach in and overwrite
    // whatever the driver has since typed.
    _ready = _seed(arg, trackId);
    return empty;
  }

  Future<void> _seed(TrackEditorTarget target, String trackId) async {
    final StoredTrack? track = await ref
        .read(trackStoreProvider)
        .trackById(trackId);
    if (track == null) return;

    switch (target) {
      case EditTrack():
        state = state.copyWith(name: track.name, types: track.allTypes);
      case EditConfig(:final String configId):
        StoredTrackConfig? config;
        for (final StoredTrackConfig candidate in track.configs) {
          if (candidate.id == configId) config = candidate;
        }
        if (config == null) return;
        state = state.copyWith(
          layoutName: config.name,
          draft: LayoutDraft(
            startLine: TrackGeometry.parseSegment(config.startLine),
            finishLine: TrackGeometry.parseSegment(config.finishLine),
            splitLines: TrackGeometry.parseSegments(config.splitLines),
          ),
        );
      case NewTrack():
      case NewConfig():
        break;
    }
  }

  void setName(String name) => state = state.copyWith(name: name);

  void setLayoutName(String name) => state = state.copyWith(layoutName: name);

  void setTypes(List<TrackType> types) => state = state.copyWith(types: types);

  /// Moves to [step].
  ///
  /// Abandons a half-placed line and the selection rather than carrying them
  /// over — the next tap means something different now, and pairing it with
  /// the previous step's post would draw a line the driver never asked for.
  /// Everything finished stays: the step list is how a driver goes back to fix
  /// a start line after marking the splits, and it would be worthless if
  /// arriving somewhere emptied it.
  void setStep(TrackEditorStep step) {
    if (step == state.step) return;
    state = state.copyWith(
      step: step,
      draft: state.draft.copyWith(clearPendingPost: true, clearSelection: true),
    );
  }

  /// Says a finish line is wanted after all, which is what makes step 2's
  /// taps place one.
  void armFinish() => state = state.copyWith(finishArmed: true);

  /// The way forward. A no-op on the last step and whenever the current one is
  /// not finished, so the button can be wired to it unconditionally.
  void advance() {
    if (!state.canAdvance) return;
    final TrackEditorStep? next = state.step.next;
    if (next != null) setStep(next);
  }

  /// Throws away what the current step placed, and nothing else.
  ///
  /// Snapshotted first, so it is one undo away — a restart hit by mistake at
  /// the end of step 3 is otherwise a lot of taps to redo.
  void restartStep() {
    if (!state.canRestartStep) return;
    _remember();

    switch (state.step) {
      case TrackEditorStep.start:
        _update(
          state.draft.copyWith(
            clearStartLine: true,
            clearPendingPost: true,
            clearSelection: true,
          ),
        );
      case TrackEditorStep.finish:
        state = state.copyWith(finishArmed: false);
        _update(
          state.draft.copyWith(
            clearFinishLine: true,
            clearPendingPost: true,
            clearSelection: true,
          ),
        );
      case TrackEditorStep.sectors:
        _update(
          state.draft.copyWith(
            splitLines: const <GeoSegment>[],
            clearPendingPost: true,
            clearSelection: true,
          ),
        );
      case TrackEditorStep.details:
        state = state.copyWith(
          name: '',
          layoutName: '',
          types: const <TrackType>[TrackType.car],
          historyDepth: _history.length,
          clearFailure: true,
        );
      case TrackEditorStep.review:
        break;
    }
  }

  /// A tap on the map.
  ///
  /// Lands on a mark and it selects; lands in open ground and it places. The
  /// two used to be different gestures in different places — taps only ever
  /// placed, and the only way to reach a mark you had already put down was to
  /// open the rail and find its row. Which mark a finger is over is not
  /// ambiguous, so making the tap mean both is not a guess.
  ///
  /// [toleranceMetres] comes from the camera rather than being fixed: forty
  /// metres is an unmissable target zoomed in and covers half the circuit
  /// zoomed out, so the caller converts a finger's width at the current zoom.
  void tapAt(GeoPoint point, {required double toleranceMetres}) {
    // The two steps that are not drawn on leave the map alone entirely: a
    // stray tap behind the review panel must not place a split.
    final TrackEditorTool? tool = state.tool;
    if (tool == null) return;

    final LayoutDraft hit = state.draft.selectAt(
      point,
      toleranceMetres: toleranceMetres,
    );
    if (hit.selection != null) {
      _update(hit);
      return;
    }

    _remember();
    _update(state.draft.placeAt(point, tool));
  }

  /// A tap in open ground places, so the only way to place a mark deliberately
  /// close to another one is to say so.
  void placeAt(GeoPoint point) {
    final TrackEditorTool? tool = state.tool;
    if (tool == null) return;
    _remember();
    _update(state.draft.placeAt(point, tool));
  }

  void selectAt(GeoPoint point, {double toleranceMetres = 25}) =>
      _update(state.draft.selectAt(point, toleranceMetres: toleranceMetres));

  /// Takes hold of whatever mark is under [point] so the drag that follows
  /// moves it. Returns whether anything was caught.
  bool grabAt(GeoPoint point, {required double toleranceMetres}) {
    final LayoutDraft hit = state.draft.selectAt(
      point,
      toleranceMetres: toleranceMetres,
    );
    if (hit.selection == null) return false;

    // One snapshot for the whole drag. Taking one per frame would fill the
    // stack with a hundred indistinguishable positions and make undo useless.
    _remember();
    _update(hit);
    return true;
  }

  void moveSelected(GeoPoint to) => _update(state.draft.moveSelected(to));

  void deleteSelected() {
    if (state.draft.selection == null) return;
    _remember();
    _update(state.draft.deleteSelected());
  }

  void select(MarkRef? ref) => _update(
    ref == null
        ? state.draft.copyWith(clearSelection: true)
        : state.draft.copyWith(selection: ref),
  );

  /// Steps the draft back one edit.
  void undo() {
    if (_history.isEmpty) return;
    final LayoutDraft previous = _history.removeLast();
    state = state.copyWith(
      draft: previous,
      historyDepth: _history.length,
      clearFailure: true,
    );
  }

  /// Snapshots taken before each edit. Bounded because a driver reaching for
  /// undo wants the last few taps back, and keeping every state a forty-corner
  /// circuit passed through is a lot of geometry to hold for nobody.
  final List<LayoutDraft> _history = <LayoutDraft>[];
  static const int _historyLimit = 40;

  void _remember() {
    _history.add(state.draft);
    if (_history.length > _historyLimit) _history.removeAt(0);
  }

  /// Sends whatever this target means by "save".
  ///
  /// Returns the track id the screen should return to, or null when a request
  /// was refused.
  Future<String?> save() async {
    if (!state.canSave) return null;
    state = state.copyWith(isSaving: true, clearFailure: true);

    try {
      final String? trackId = switch (state.target) {
        EditTrack(:final String trackId) => await _saveTrack(trackId),
        EditConfig(:final String trackId, :final String configId) =>
          await _saveConfig(trackId, configId),
        NewConfig(:final String trackId) => await _createConfig(trackId),
        NewTrack() => await _createTrackAndConfig(),
      };

      if (trackId != null) {
        // Pull it straight into the local catalog: the list reads from there,
        // so without this the driver returns to a screen that does not yet
        // show what they just made.
        await ref.read(trackSyncControllerProvider.notifier).sync();
        state = state.copyWith(isSaving: false, savedTrackId: trackId);
      }
      return trackId;
    } finally {
      if (state.isSaving) state = state.copyWith(isSaving: false);
    }
  }

  Future<String?> _saveTrack(String trackId) async {
    final Result<ApiTrack> updated = await _api.updateTrack(
      trackId,
      UpdateTrackRequest(name: state.name.trim(), types: state.types),
    );
    return switch (updated) {
      Err<ApiTrack>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrack>() => trackId,
    };
  }

  Future<String?> _saveConfig(String trackId, String configId) async {
    final Result<ApiTrackConfig> updated = await _api.updateTrackConfig(
      trackId,
      configId,
      UpdateTrackConfigRequest(
        name: _layoutName,
        startLine: state.draft.startLine,
        finishLine: state.draft.finishLine,
        splitLines: state.draft.splitLines.isEmpty
            ? null
            : state.draft.splitLines,
      ),
    );
    return switch (updated) {
      Err<ApiTrackConfig>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrackConfig>() => trackId,
    };
  }

  /// `is_default` is deliberately omitted: a layout the driver adds to a
  /// circuit they do not own must not reorder it for everybody else, and the
  /// server refuses to set it anyway.
  Future<String?> _createConfig(String trackId) async {
    final Result<ApiTrackConfig> created = await _api.createTrackConfig(
      trackId,
      _createConfigBody(),
    );
    return switch (created) {
      Err<ApiTrackConfig>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrackConfig>() => trackId,
    };
  }

  /// Creates the track, then its first layout.
  ///
  /// Two requests, in order: they are separate rows on the server and there is
  /// no combined endpoint, so a failure between them leaves a named track with
  /// no layout. That is recoverable in that direction and not the other, and
  /// the id is kept so a retry sends only the layout.
  Future<String?> _createTrackAndConfig() async {
    String? trackId = state.createdTrackId;

    if (trackId == null) {
      final GeoBounds? bounds = state.draft.bounds;

      // `official` is deliberately not sent. It is the server's word for
      // "this is catalog data", and a client that could claim it would make
      // the flag meaningless.
      //
      // `length_m` is not sent either. There is nothing to measure yet: a
      // track authored here is a handful of timing lines, and the shape it
      // gets its length from arrives later, backfilled from a driven lap.
      // A length served as fact is worse than the null it replaced.
      final Result<ApiTrack> created = await _api.createTrack(
        CreateTrackRequest(
          name: state.name.trim(),
          center: state.draft.startLine?.midpoint,
          bounds: bounds == null
              ? null
              : TrackBounds(
                  north: bounds.north,
                  east: bounds.east,
                  south: bounds.south,
                  west: bounds.west,
                ),
          types: state.types,
        ),
      );

      switch (created) {
        case Err<ApiTrack>(:final AppFailure failure):
          return _fail(failure);
        case Ok<ApiTrack>(:final ApiTrack value):
          trackId = value.id;
          state = state.copyWith(createdTrackId: trackId);
      }
    }

    // The first layout on a brand-new track is the one to time against.
    final Result<ApiTrackConfig> config = await _api.createTrackConfig(
      trackId,
      _createConfigBody(isDefault: true),
    );
    return switch (config) {
      Err<ApiTrackConfig>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrackConfig>() => trackId,
    };
  }

  CreateTrackConfigRequest _createConfigBody({bool? isDefault}) =>
      CreateTrackConfigRequest(
        name: _layoutName,
        isDefault: isDefault,
        startLine: state.draft.startLine,
        finishLine: state.draft.finishLine,
        splitLines: state.draft.splitLines.isEmpty
            ? null
            : state.draft.splitLines,
      );

  /// Most custom tracks have exactly one layout, and making the driver type
  /// "Main" to get past a required field would be ceremony.
  String get _layoutName => state.layoutName.trim().isEmpty
      ? _defaultLayoutName
      : state.layoutName.trim();

  static const String _defaultLayoutName = 'Main';

  String? _fail(AppFailure failure) {
    state = state.copyWith(isSaving: false, failure: failure);
    return null;
  }

  void _update(LayoutDraft draft) => state = state.copyWith(
    draft: draft,
    historyDepth: _history.length,
    clearFailure: true,
  );
}

final AutoDisposeNotifierProviderFamily<
  TrackEditorController,
  TrackEditorState,
  TrackEditorTarget
>
trackEditorControllerProvider =
    AutoDisposeNotifierProviderFamily<
      TrackEditorController,
      TrackEditorState,
      TrackEditorTarget
    >(TrackEditorController.new, name: 'trackEditor');
