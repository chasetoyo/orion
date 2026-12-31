import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/position_fix.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/api/models/track_requests.dart';
import '../../../services/api/tracks_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/location/location_providers.dart';
import 'driving_line_backfill.dart';
import 'outline_trace.dart';
import 'track_sync_controller.dart';

/// What the wizard is authoring, and where it will be saved.
///
/// Value equality is load-bearing: the controller is a provider family keyed
/// on this, and the edit screen and the step screens it pushes must share one
/// draft.
@immutable
sealed class TrackWizardTarget {
  const TrackWizardTarget();

  String? get trackId;

  /// A brand-new track asks for the track's own name and vehicle; anything
  /// else is a layout on a track that already has them.
  bool get asksForTrack => false;

  /// Everything but renaming a track also carries a layout.
  bool get asksForLayout => true;
}

/// Only a track's own name and vehicle — no layout is touched.
class EditTrackWizard extends TrackWizardTarget {
  const EditTrackWizard(this.trackId);

  @override
  final String trackId;

  @override
  bool get asksForTrack => true;

  @override
  bool get asksForLayout => false;

  @override
  bool operator ==(Object other) =>
      other is EditTrackWizard && other.trackId == trackId;

  @override
  int get hashCode => Object.hash(EditTrackWizard, trackId);
}

/// A track and its first layout.
class NewTrackWizard extends TrackWizardTarget {
  const NewTrackWizard();

  @override
  String? get trackId => null;

  @override
  bool get asksForTrack => true;

  @override
  bool operator ==(Object other) => other is NewTrackWizard;

  @override
  int get hashCode => (NewTrackWizard).hashCode;
}

/// Another layout on a track that exists — the driver's own, or a seeded
/// circuit that does not carry the layout they run.
class NewLayoutWizard extends TrackWizardTarget {
  const NewLayoutWizard(this.trackId);

  @override
  final String trackId;

  @override
  bool operator ==(Object other) =>
      other is NewLayoutWizard && other.trackId == trackId;

  @override
  int get hashCode => Object.hash(NewLayoutWizard, trackId);
}

/// Editing a layout nobody has timed on yet. Saved over the original.
class EditLayoutWizard extends TrackWizardTarget {
  const EditLayoutWizard(this.trackId, this.configId);

  @override
  final String trackId;
  final String configId;

  @override
  bool operator ==(Object other) =>
      other is EditLayoutWizard &&
      other.trackId == trackId &&
      other.configId == configId;

  @override
  int get hashCode => Object.hash(EditLayoutWizard, trackId, configId);
}

/// A locked layout, copied so the copy can be changed. Seeded from the
/// original and saved as a new layout beside it; the original, and every lap
/// timed on it, is untouched.
class CopyLayoutWizard extends TrackWizardTarget {
  const CopyLayoutWizard(this.trackId, this.configId);

  @override
  final String trackId;
  final String configId;

  @override
  bool operator ==(Object other) =>
      other is CopyLayoutWizard &&
      other.trackId == trackId &&
      other.configId == configId;

  @override
  int get hashCode => Object.hash(CopyLayoutWizard, trackId, configId);
}

/// A lap that ends where it began, or a road from one place to another.
enum TrackShape { circuit, pointToPoint }

/// How the outline was made, which the edit screen reports.
enum OutlineMethod { driven, drawn }

/// Where the driver is in the five-step flow. Drive and draw are the two
/// halves of step 2.
enum TrackWizardStep {
  basics,
  outline,
  drive,
  draw,
  start,
  sectors,
  review;

  /// 1-based, for "2 of 5".
  int get number => switch (this) {
    basics => 1,
    outline || drive || draw => 2,
    start => 3,
    sectors => 4,
    review => 5,
  };

  static const int count = 5;

  /// Whether the map is the thing being worked on.
  bool get usesMap => this == drive || this == draw || index >= start.index;
}

@immutable
class TrackWizardState {
  const TrackWizardState({
    required this.target,
    this.step = TrackWizardStep.basics,
    this.trackName = '',
    this.layoutName = '',
    this.types = const <TrackType>[TrackType.car],
    this.shape = TrackShape.circuit,
    this.method = OutlineMethod.driven,
    this.outline,
    this.outlineMethod,
    this.taps = const <GeoPoint>[],
    this.loopClosed = false,
    this.trace = const <GeoPoint>[],
    this.isTracing = false,
    this.start,
    this.finish,
    this.placingFinish = false,
    this.splits = const <double>[],
    this.isSeeded = true,
    this.isSaving = false,
    this.failure,
    this.savedTrackId,
  });

  final TrackWizardTarget target;
  final TrackWizardStep step;
  final String trackName;
  final String layoutName;
  final List<TrackType> types;
  final TrackShape shape;

  /// Which of the two ways to trace an outline is picked on step 2.
  final OutlineMethod method;

  /// The finished outline — driven, drawn, or seeded from the layout being
  /// edited. Null until there is one, which is what gates step 3.
  final OutlineTrace? outline;
  final OutlineMethod? outlineMethod;

  /// Points tapped on the map in "Draw on the map", in order.
  final List<GeoPoint> taps;
  final bool loopClosed;

  /// Fixes collected so far in "Drive a lap".
  final List<GeoPoint> trace;
  final bool isTracing;

  /// The start (and, on a circuit, finish) line, as metres along [outline].
  final double? start;

  /// A point-to-point road's finish line, as metres along [outline].
  final double? finish;

  /// On a point-to-point road, whether the next tap on step 3 places the
  /// finish rather than the start.
  final bool placingFinish;

  /// Splits, as metres along [outline]. Kept in lap order.
  final List<double> splits;

  /// False while an edit or a copy is still reading the layout it starts from.
  final bool isSeeded;

  final bool isSaving;
  final AppFailure? failure;

  /// Set once the server has everything — the screen's cue to leave.
  final String? savedTrackId;

  bool get isCircuit => shape == TrackShape.circuit;

  /// The driven distance of the lap, start to finish.
  double? get lapLength {
    final OutlineTrace? o = outline;
    final double? from = start;
    if (o == null) return null;
    if (isCircuit) return o.length;
    final double? to = finish;
    if (from == null || to == null) return null;
    return o.forward(from, to).abs();
  }

  /// What is actually saved as splits. None placed means Orion uses equal
  /// thirds, as step 4 promises, so a review that says "3 sectors" is true.
  List<double> get effectiveSplits {
    if (splits.isNotEmpty) return splits;
    final double? from = start;
    final double? length = lapLength;
    if (from == null || length == null || length <= 0) return const <double>[];
    return <double>[from + length / 3, from + length * 2 / 3];
  }

  int get sectorCount => effectiveSplits.length + 1;

  bool get canAdvance => switch (step) {
    TrackWizardStep.basics =>
      (!target.asksForTrack ||
          (trackName.trim().isNotEmpty && types.isNotEmpty)),
    TrackWizardStep.outline => true,
    TrackWizardStep.drive => trace.length >= 3 && !isSaving,
    TrackWizardStep.draw => taps.length >= 3,
    TrackWizardStep.start =>
      outline != null && start != null && (isCircuit || finish != null),
    TrackWizardStep.sectors => true,
    TrackWizardStep.review => canSave,
  };

  bool get canSave =>
      !isSaving &&
      isSeeded &&
      (target.asksForLayout ? _layoutReady : _trackReady);

  bool get _trackReady => trackName.trim().isNotEmpty && types.isNotEmpty;

  bool get _layoutReady =>
      outline != null &&
      start != null &&
      (isCircuit || finish != null) &&
      (!target.asksForTrack ||
          (trackName.trim().isNotEmpty && types.isNotEmpty));

  TrackWizardState copyWith({
    TrackWizardStep? step,
    String? trackName,
    String? layoutName,
    List<TrackType>? types,
    TrackShape? shape,
    OutlineMethod? method,
    OutlineTrace? outline,
    OutlineMethod? outlineMethod,
    List<GeoPoint>? taps,
    bool? loopClosed,
    List<GeoPoint>? trace,
    bool? isTracing,
    double? start,
    double? finish,
    bool? placingFinish,
    List<double>? splits,
    bool? isSeeded,
    bool? isSaving,
    AppFailure? failure,
    String? savedTrackId,
    bool clearFinish = false,
    bool clearStart = false,
    bool clearFailure = false,
  }) {
    return TrackWizardState(
      target: target,
      step: step ?? this.step,
      trackName: trackName ?? this.trackName,
      layoutName: layoutName ?? this.layoutName,
      types: types ?? this.types,
      shape: shape ?? this.shape,
      method: method ?? this.method,
      outline: outline ?? this.outline,
      outlineMethod: outlineMethod ?? this.outlineMethod,
      taps: taps ?? this.taps,
      loopClosed: loopClosed ?? this.loopClosed,
      trace: trace ?? this.trace,
      isTracing: isTracing ?? this.isTracing,
      start: clearStart ? null : (start ?? this.start),
      finish: clearFinish ? null : (finish ?? this.finish),
      placingFinish: placingFinish ?? this.placingFinish,
      splits: splits ?? this.splits,
      isSeeded: isSeeded ?? this.isSeeded,
      isSaving: isSaving ?? this.isSaving,
      failure: clearFailure ? null : (failure ?? this.failure),
      savedTrackId: savedTrackId ?? this.savedTrackId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackWizardState &&
          other.target == target &&
          other.step == step &&
          other.trackName == trackName &&
          other.layoutName == layoutName &&
          listEquals(other.types, types) &&
          other.shape == shape &&
          other.method == method &&
          other.outline == outline &&
          other.outlineMethod == outlineMethod &&
          listEquals(other.taps, taps) &&
          other.loopClosed == loopClosed &&
          listEquals(other.trace, trace) &&
          other.isTracing == isTracing &&
          other.start == start &&
          other.finish == finish &&
          other.placingFinish == placingFinish &&
          listEquals(other.splits, splits) &&
          other.isSeeded == isSeeded &&
          other.isSaving == isSaving &&
          other.failure == failure &&
          other.savedTrackId == savedTrackId;

  @override
  int get hashCode => Object.hashAll(<Object?>[
    target,
    step,
    trackName,
    layoutName,
    Object.hashAll(types),
    shape,
    method,
    outline,
    outlineMethod,
    Object.hashAll(taps),
    loopClosed,
    Object.hashAll(trace),
    isTracing,
    start,
    finish,
    placingFinish,
    Object.hashAll(splits),
    isSeeded,
    isSaving,
    failure,
    savedTrackId,
  ]);
}

/// Authoring a layout: basics, an outline, a start line, splits, a review.
///
/// **The outline comes first now.** Every timing line is placed by tapping
/// the outline, and stood square across the track where the tap lands, so a
/// driver says roughly where and the outline says exactly where and which way
/// across. The outline is saved as the layout's driving line, which is also
/// what draws it everywhere else in the app and points the start line's
/// arrow.
class TrackWizardController
    extends AutoDisposeFamilyNotifier<TrackWizardState, TrackWizardTarget> {
  TracksApi get _api => ref.read(tracksApiProvider);

  StreamSubscription<PositionFix>? _fixes;

  /// Completes once an edit or a copy has been seeded. Tests await it.
  Future<void> get ready => _ready;
  Future<void> _ready = Future<void>.value();

  /// Below this, consecutive fixes add nothing to the outline but bytes.
  static const double _traceSpacingMetres = 3;

  /// A driven lap closes itself once the car is back within this of where it
  /// started, having gone at least [_minLapMetres] first.
  static const double _closeWithinMetres = 20;
  static const double _minLapMetres = 200;

  @override
  TrackWizardState build(TrackWizardTarget arg) {
    ref.onDispose(() => _fixes?.cancel());
    switch (arg) {
      case NewTrackWizard():
        return TrackWizardState(target: arg);
      case NewLayoutWizard(:final String trackId) ||
          EditTrackWizard(:final String trackId):
        _ready = _seedNewLayout(trackId);
        return TrackWizardState(target: arg);
      case EditLayoutWizard(:final String trackId, :final String configId):
        _ready = _seedFrom(trackId, configId, copy: false);
        return TrackWizardState(target: arg, isSeeded: false);
      case CopyLayoutWizard(:final String trackId, :final String configId):
        _ready = _seedFrom(trackId, configId, copy: true);
        return TrackWizardState(target: arg, isSeeded: false);
    }
  }

  Future<void> _seedNewLayout(String trackId) async {
    final StoredTrack? track = await ref
        .read(trackStoreProvider)
        .trackById(trackId);
    if (track == null) return;
    state = state.copyWith(trackName: track.name, types: track.allTypes);
  }

  Future<void> _seedFrom(
    String trackId,
    String configId, {
    required bool copy,
  }) async {
    final StoredTrack? track = await ref
        .read(trackStoreProvider)
        .trackById(trackId);
    final StoredTrackConfig? config = track?.configs
        .where((StoredTrackConfig c) => c.id == configId)
        .firstOrNull;
    if (track == null || config == null) {
      state = state.copyWith(isSeeded: true);
      return;
    }

    final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
    final OutlineTrace? outline = path == null
        ? null
        : OutlineTrace.fromPath(path);
    final GeoSegment? startLine = TrackGeometry.parseSegment(config.startLine);
    final GeoSegment? finishLine = TrackGeometry.parseSegment(
      config.finishLine,
    );
    final bool pointToPoint =
        finishLine != null && startLine != null && finishLine != startLine;

    double? along(GeoSegment? line) => line == null || outline == null
        ? null
        : outline.nearest(line.midpoint).at;

    state = state.copyWith(
      isSeeded: true,
      trackName: track.name,
      types: track.allTypes,
      layoutName: copy ? '${config.name} 2' : config.name,
      shape: pointToPoint ? TrackShape.pointToPoint : TrackShape.circuit,
      outline: outline,
      outlineMethod: outline == null ? null : OutlineMethod.driven,
      start: along(startLine ?? finishLine),
      finish: pointToPoint ? along(finishLine) : null,
      splits: _ordered(outline, along(startLine ?? finishLine), <double>[
        for (final GeoSegment split in TrackGeometry.parseSegments(
          config.splitLines,
        ))
          ?along(split),
      ]),
    );
  }

  void setTrackName(String value) => state = state.copyWith(trackName: value);

  void setLayoutName(String value) => state = state.copyWith(layoutName: value);

  void setTypes(List<TrackType> types) => state = state.copyWith(types: types);

  /// Changing the shape after lines are down invalidates the finish: a
  /// circuit has none of its own, and a road needs one placed on purpose.
  void setShape(TrackShape shape) {
    if (shape == state.shape) return;
    state = state.copyWith(
      shape: shape,
      clearFinish: true,
      placingFinish: false,
      loopClosed: false,
    );
  }

  void chooseMethod(OutlineMethod method) =>
      state = state.copyWith(method: method);

  void goTo(TrackWizardStep step) {
    if (step == state.step) return;
    if (state.step == TrackWizardStep.drive) stopTracing();
    state = state.copyWith(step: step, clearFailure: true);
    if (step == TrackWizardStep.drive) startTracing();
  }

  /// The step button. What it means depends on the step: on the outline
  /// choice it opens the picked method, on drive and draw it turns the trace
  /// into the outline.
  void advance() {
    if (!state.canAdvance) return;
    switch (state.step) {
      case TrackWizardStep.basics:
        goTo(TrackWizardStep.outline);
      case TrackWizardStep.outline:
        goTo(
          state.method == OutlineMethod.driven
              ? TrackWizardStep.drive
              : TrackWizardStep.draw,
        );
      case TrackWizardStep.drive:
        useTrace();
      case TrackWizardStep.draw:
        useDrawing();
      case TrackWizardStep.start:
        goTo(TrackWizardStep.sectors);
      case TrackWizardStep.sectors:
        goTo(TrackWizardStep.review);
      case TrackWizardStep.review:
        break;
    }
  }

  /// Where Back goes from each step, or null when Back leaves the flow.
  TrackWizardStep? get previous => switch (state.step) {
    TrackWizardStep.basics => null,
    TrackWizardStep.outline => TrackWizardStep.basics,
    TrackWizardStep.drive || TrackWizardStep.draw => TrackWizardStep.outline,
    TrackWizardStep.start => TrackWizardStep.outline,
    TrackWizardStep.sectors => TrackWizardStep.start,
    TrackWizardStep.review => TrackWizardStep.sectors,
  };

  // ── Drive a lap ────────────────────────────────────────────────────────

  void startTracing() {
    _fixes?.cancel();
    state = state.copyWith(trace: const <GeoPoint>[], isTracing: true);
    _fixes = ref.read(locationServiceProvider).watch().listen(_onFix);
  }

  void stopTracing() {
    _fixes?.cancel();
    _fixes = null;
    if (state.isTracing) state = state.copyWith(isTracing: false);
  }

  void _onFix(PositionFix fix) {
    if (!state.isTracing) return;
    final List<GeoPoint> trace = state.trace;
    final GeoPoint here = fix.position;
    if (trace.isNotEmpty &&
        haversineBetween(trace.last, here).metres < _traceSpacingMetres) {
      return;
    }
    final List<GeoPoint> next = <GeoPoint>[...trace, here];
    state = state.copyWith(trace: next);

    // "It finishes on its own when you get back to where you started." Only a
    // circuit comes back; a road is finished by the driver.
    if (state.isCircuit &&
        next.length > 10 &&
        tracedMetres(next) > _minLapMetres &&
        haversineBetween(next.first, here).metres < _closeWithinMetres) {
      useTrace();
    }
  }

  /// Metres driven so far, for the live readout.
  static double tracedMetres(List<GeoPoint> trace) {
    double total = 0;
    for (int i = 1; i < trace.length; i++) {
      total += haversineBetween(trace[i - 1], trace[i]).metres;
    }
    return total;
  }

  /// "Stop and use this": the trace so far becomes the outline.
  void useTrace() {
    stopTracing();
    if (state.trace.length < 3) return;
    _setOutline(
      OutlineTrace(state.trace, closed: state.isCircuit),
      OutlineMethod.driven,
    );
  }

  // ── Draw on the map ────────────────────────────────────────────────────

  void addTap(GeoPoint point) => state = state.copyWith(
    taps: <GeoPoint>[...state.taps, point],
    loopClosed: false,
  );

  void undoTap() {
    if (state.loopClosed) {
      state = state.copyWith(loopClosed: false);
      return;
    }
    if (state.taps.isEmpty) return;
    state = state.copyWith(taps: state.taps.sublist(0, state.taps.length - 1));
  }

  void closeLoop() {
    if (state.taps.length < 3) return;
    state = state.copyWith(loopClosed: true);
  }

  void useDrawing() {
    if (state.taps.length < 3) return;
    // A circuit is closed whether or not "Close the loop" was pressed: a lap
    // that does not come back to the line is not a circuit.
    _setOutline(
      OutlineTrace.smoothed(state.taps, closed: state.isCircuit),
      OutlineMethod.drawn,
    );
  }

  /// A new outline keeps whatever lines were already placed, moved to the
  /// nearest point of the new shape — re-tracing a layout must not throw away
  /// its splits.
  void _setOutline(OutlineTrace outline, OutlineMethod method) {
    final OutlineTrace? old = state.outline;
    double? carry(double? at) =>
        at == null || old == null ? null : outline.nearest(old.pointAt(at)).at;

    final double? start = carry(state.start);
    state = state.copyWith(
      outline: outline,
      outlineMethod: method,
      start: start,
      clearStart: start == null,
      finish: carry(state.finish),
      clearFinish: state.finish == null || old == null,
      splits: _ordered(outline, start, <double>[
        for (final double s in state.splits) ?carry(s),
      ]),
      step: TrackWizardStep.start,
    );
  }

  // ── Start/finish and sectors ───────────────────────────────────────────

  /// A tap on the map, on step 3 or 4. [toleranceMetres] is a finger's
  /// width at the current zoom.
  void tapOutline(GeoPoint point, {required double toleranceMetres}) {
    final OutlineTrace? outline = state.outline;
    if (outline == null) return;
    final ({double at, double metres}) hit = outline.nearest(point);
    // Generous: the line snaps, so the tap only has to say which stretch.
    if (hit.metres > toleranceMetres * 3) return;

    switch (state.step) {
      case TrackWizardStep.start:
        if (!state.isCircuit && state.placingFinish) {
          state = state.copyWith(finish: hit.at, placingFinish: false);
        } else {
          state = state.copyWith(
            start: hit.at,
            splits: _ordered(outline, hit.at, state.splits),
            // A road's next tap places the finish, until it has one.
            placingFinish: !state.isCircuit && state.finish == null,
          );
        }
      case TrackWizardStep.sectors:
        _toggleSplit(outline, hit.at, toleranceMetres);
      case TrackWizardStep.basics ||
          TrackWizardStep.outline ||
          TrackWizardStep.drive ||
          TrackWizardStep.draw ||
          TrackWizardStep.review:
        break;
    }
  }

  void placeFinishNext(bool finish) =>
      state = state.copyWith(placingFinish: finish);

  /// Tap a split to remove it; tap anywhere else on the outline to add one.
  void _toggleSplit(OutlineTrace outline, double at, double tolerance) {
    final List<double> splits = state.splits;
    for (int i = 0; i < splits.length; i++) {
      final double gap = outline.forward(splits[i], at).abs();
      final double around = outline.closed
          ? (outline.length - gap).abs()
          : double.infinity;
      if (gap < tolerance || around < tolerance) {
        state = state.copyWith(
          splits: <double>[
            for (int j = 0; j < splits.length; j++)
              if (j != i) splits[j],
          ],
        );
        return;
      }
    }
    state = state.copyWith(
      splits: _ordered(outline, state.start, <double>[...splits, at]),
    );
  }

  void clearSplits() => state = state.copyWith(splits: const <double>[]);

  /// Runs the lap the other way. Every placed line keeps its spot on the
  /// ground; only "along the outline" is re-measured from the other end.
  void reverse() {
    final OutlineTrace? outline = state.outline;
    if (outline == null) return;
    final double length = outline.length;
    final OutlineTrace flipped = outline.reversed();
    double? flip(double? at) => at == null ? null : flipped.wrap(length - at);

    // On a road, reversing swaps which end is the start.
    final double? start = state.isCircuit
        ? flip(state.start)
        : flip(state.finish);
    final double? finish = state.isCircuit ? null : flip(state.start);
    state = state.copyWith(
      outline: flipped,
      start: start,
      clearStart: start == null,
      finish: finish,
      clearFinish: finish == null,
      splits: _ordered(flipped, start, <double>[
        for (final double s in state.splits) ?flip(s),
      ]),
    );
  }

  static List<double> _ordered(
    OutlineTrace? outline,
    double? start,
    List<double> splits,
  ) {
    if (outline == null) return splits;
    final double origin = start ?? 0;
    return <double>[for (final double s in splits) outline.wrap(s)]..sort(
      (double a, double b) =>
          outline.forward(origin, a).compareTo(outline.forward(origin, b)),
    );
  }

  // ── Save ───────────────────────────────────────────────────────────────

  /// Sends whatever this target means by "save". Returns the track id the
  /// screen should go to, or null when the request was refused — reported
  /// inline from [TrackWizardState.failure].
  Future<String?> save() async {
    if (!state.canSave) return null;
    state = state.copyWith(isSaving: true, clearFailure: true);
    try {
      final String? trackId = switch (state.target) {
        EditTrackWizard(:final String trackId) => await _updateTrack(trackId),
        NewTrackWizard() => await _createTrackAndLayout(),
        NewLayoutWizard(:final String trackId) ||
        CopyLayoutWizard(:final String trackId) => await _createLayout(trackId),
        EditLayoutWizard(:final String trackId, :final String configId) =>
          await _updateLayout(trackId, configId),
      };
      if (trackId == null) return null;
      switch (state.target) {
        case NewTrackWizard():
          ref.read(analyticsProvider).log(const AnalyticsEvent.trackCreated());
        case NewLayoutWizard() || CopyLayoutWizard():
          ref.read(analyticsProvider).log(const AnalyticsEvent.layoutCreated());
        case EditTrackWizard() || EditLayoutWizard():
          break;
      }
      // The list and the detail screen read the local catalog; without this
      // the driver comes back to a screen that does not show what they made.
      await ref.read(trackSyncControllerProvider.notifier).sync();
      state = state.copyWith(isSaving: false, savedTrackId: trackId);
      return trackId;
    } finally {
      if (state.isSaving) state = state.copyWith(isSaving: false);
    }
  }

  Future<String?> _updateTrack(String trackId) async {
    final Result<ApiTrack> updated = await _api.updateTrack(
      trackId,
      UpdateTrackRequest(name: state.trackName.trim(), types: state.types),
    );
    return switch (updated) {
      Err<ApiTrack>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrack>() => trackId,
    };
  }

  Future<String?> _createTrackAndLayout() async {
    final OutlineTrace outline = state.outline!;
    final GeoBounds? bounds = outline.bounds;
    final Result<ApiTrack> created = await _api.createTrack(
      CreateTrackRequest(
        name: state.trackName.trim(),
        center: _startLine?.midpoint,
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
        return _createLayout(value.id, isDefault: true);
    }
  }

  Future<String?> _createLayout(String trackId, {bool? isDefault}) async {
    final Result<ApiTrackConfig> created = await _api.createTrackConfig(
      trackId,
      CreateTrackConfigRequest(
        name: _layoutName,
        isDefault: isDefault,
        hillClimb: state.isCircuit ? null : true,
        lengthM: state.lapLength,
        startLine: _startLine,
        finishLine: _finishLine,
        splitLines: _splitLines,
        sampleDrivingLine: _drivingLine,
      ),
    );
    return switch (created) {
      Err<ApiTrackConfig>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrackConfig>() => trackId,
    };
  }

  Future<String?> _updateLayout(String trackId, String configId) async {
    final Result<ApiTrackConfig> updated = await _api.updateTrackConfig(
      trackId,
      configId,
      UpdateTrackConfigRequest(
        name: _layoutName,
        hillClimb: !state.isCircuit,
        lengthM: state.lapLength,
        startLine: _startLine,
        finishLine: _finishLine,
        splitLines: _splitLines,
        sampleDrivingLine: _drivingLine,
      ),
    );
    return switch (updated) {
      Err<ApiTrackConfig>(:final AppFailure failure) => _fail(failure),
      Ok<ApiTrackConfig>() => trackId,
    };
  }

  GeoSegment? get _startLine {
    final double? at = state.start;
    return at == null ? null : state.outline?.lineAcross(at);
  }

  GeoSegment? get _finishLine {
    final double? at = state.finish;
    if (state.isCircuit || at == null) return null;
    return state.outline?.lineAcross(at);
  }

  List<GeoSegment> get _splitLines => <GeoSegment>[
    for (final double at in state.effectiveSplits)
      state.outline!.lineAcross(at),
  ];

  /// The outline as the layout's driving line, starting at the start line so
  /// the drawing begins where a lap does.
  TrackPath? get _drivingLine {
    final OutlineTrace outline = state.outline!;
    final List<GeoPoint> points = outline.closed
        ? outline.slice(state.start ?? 0, (state.start ?? 0) + outline.length)
        : outline.points;
    return DrivingLineBackfill.pathFrom(points, closed: outline.closed);
  }

  /// "Main" when left blank: most custom tracks have one layout, and making a
  /// driver type a name to get past a field would be ceremony.
  String get _layoutName =>
      state.layoutName.trim().isEmpty ? 'Main' : state.layoutName.trim();

  String? _fail(AppFailure failure) {
    state = state.copyWith(isSaving: false, failure: failure);
    return null;
  }
}

final AutoDisposeNotifierProviderFamily<
  TrackWizardController,
  TrackWizardState,
  TrackWizardTarget
>
trackWizardProvider =
    AutoDisposeNotifierProviderFamily<
      TrackWizardController,
      TrackWizardState,
      TrackWizardTarget
    >(TrackWizardController.new, name: 'trackWizard');
