import 'package:flutter/foundation.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurements.dart';
import '../../../services/obd/obd_collector.dart';
import 'lap_crossing_detector.dart';

/// Where a session is in its life.
enum LapTimerPhase {
  /// Nothing running.
  idle,

  /// The getting-ready screen is up: receivers open, nothing recorded.
  preparing,

  /// Armed, but no usable fix yet. The GPS radio has just been woken and can
  /// take a few seconds to produce anything.
  awaitingFix,

  /// Recording the out-lap. Timing has not started — that waits for the first
  /// crossing of the start line.
  armed,

  /// Timing laps.
  running,

  /// Stopped, and the recording is closed.
  finished;

  bool get isRecording =>
      this == LapTimerPhase.awaitingFix ||
      this == LapTimerPhase.armed ||
      this == LapTimerPhase.running;

  /// Whether the recorder has the GPS source and the adapter, so previews must
  /// leave them alone.
  bool get holdsReceivers => isRecording || this == LapTimerPhase.preparing;
}

/// Whether fixes are actually arriving.
///
/// Separate from [LapTimerPhase] because it is a different question. The phase
/// says what the session is doing; this says whether the receiver behind it is
/// still talking. A RaceBox that drops at the far end of the circuit leaves the
/// phase exactly where it was — running, timing a lap that will never close —
/// and before this existed nothing on the screen said so.
enum GpsLinkState {
  /// Opened, nothing through it yet. The getting-ready screen waits this out,
  /// so a session opens on a receiver that is already reporting.
  acquiring,

  live,

  /// The source ended. The recorder keeps asking for it, so this can go back
  /// to [live].
  lost,
}

/// What the lap timer knows right now.
///
/// **Deliberately holds instants, not durations.** `sessionStartedAt` and
/// `currentLapStartedAt` are fixed points; the running clock is computed by
/// the widget against them, once per frame, from its own [Ticker]. Putting a
/// ticking `Duration` in here would rebuild the whole provider graph sixty
/// times a second, and value equality could not help — a stopwatch genuinely
/// changes every frame. This way the state only changes when something
/// actually happens: a lap completes, a phase changes, a new fix arrives.
@immutable
class LapTimerState {
  const LapTimerState({
    this.phase = LapTimerPhase.idle,
    this.recordingId,
    this.sessionStartedAt,
    this.currentLapStartedAt,
    this.currentLapNumber = 0,
    this.lastLap,
    this.bestLap,
    this.liveDelta,
    this.liveDeltaAllTime,
    this.predictedLap,
    this.sessionBestSetAt,
    this.sampleCount = 0,
    this.isOutsideBounds = false,
    this.pausedAt,
    this.pausedFor = Duration.zero,
    this.position,
    this.speed,
    this.distance = const Distance.fromMetres(0),
    this.gpsLink = GpsLinkState.acquiring,
    this.obdLink = ObdLinkState.off,
    this.crossingReport,
    this.lastAcceptedCrossing,
    this.crossingCount = 0,
    this.failure,
  });

  final LapTimerPhase phase;

  /// The local recording this session is being written to.
  final String? recordingId;

  final DateTime? sessionStartedAt;

  /// The interpolated instant the current lap began — a line crossing, not a
  /// fix timestamp, so the lap clock is as precise as the crossing was.
  final DateTime? currentLapStartedAt;

  /// `0` is the out-lap, matching Perseus' own convention.
  final int currentLapNumber;

  final LapTime? lastLap;
  final LapTime? bestLap;

  /// Gap to the session's best lap at the point the car has reached. Negative
  /// is ahead. Null when there is nothing honest to compare against yet — no
  /// lap completed, or the current one has not moved far enough to place
  /// itself on the reference.
  final Duration? liveDelta;

  /// Gap to the all-time best lap on this track configuration, on the same
  /// terms as [liveDelta]. Null whenever that is — no all-time reference
  /// cached for this configuration, or nothing to place on it yet.
  final Duration? liveDeltaAllTime;

  /// What the lap being driven is on course to take, to the tenth. Null until
  /// there is a lap to go by, and at the very start of each one.
  final LapTime? predictedLap;

  /// When the current best lap was set. Equal to [currentLapStartedAt] while the
  /// lap just finished is the best, which is how the screen knows to flash.
  final DateTime? sessionBestSetAt;

  final int sampleCount;

  /// True while the car is outside the track's bounds. Sustained, this ends
  /// the session on its own.
  final bool isOutsideBounds;

  /// When the session paused because the car stopped. Null while it records.
  ///
  /// Not a [LapTimerPhase]: a paused session is still armed or running, and
  /// goes back to being exactly that.
  final DateTime? pausedAt;

  /// How long the pauses already over lasted, which [sessionLength] leaves out.
  final Duration pausedFor;

  /// Where the car is, and how fast it is going, as of the last fix.
  final GeoPoint? position;
  final Speed? speed;

  /// How far this session has gone.
  final Distance distance;

  /// Whether the source this session opened is still producing fixes.
  final GpsLinkState gpsLink;

  /// Where the OBD-II adapter is, if there is one.
  ///
  /// Deliberately separate from [failure]. Engine data rides along with a lap
  /// timer; an adapter that is missing or has stopped answering is worth
  /// showing, but it is never a reason to interrupt the driver or to stop
  /// recording the drive.
  final ObdLinkState obdLink;

  /// What the crossing detector made of the last fix.
  ///
  /// **Debug scaffolding.** Written only in debug builds, so it is null in
  /// release and the state changes exactly as often as it used to. Nothing in
  /// the timing path reads it; it exists because "I drove past the line and
  /// the clock didn't move" is unanswerable from a screen that only shows the
  /// clock.
  final LapCrossingReport? crossingReport;

  /// The report from the last accepted crossing, which persists after the one
  /// fix [crossingReport] described has gone by. Debug scaffolding, on the same
  /// terms.
  final LapCrossingReport? lastAcceptedCrossing;

  /// Crossings the detector has accepted this session. Debug scaffolding, on
  /// the same terms as [crossingReport] — [currentLapNumber] is the number the
  /// driver should be reading.
  final int crossingCount;

  final AppFailure? failure;

  bool get isPaused => pausedAt != null;

  /// How long the session has been going, without its pauses. Null before one
  /// has started.
  Duration? sessionLength(DateTime now) {
    final DateTime? start = sessionStartedAt;
    if (start == null) return null;
    return (pausedAt ?? now).difference(start) - pausedFor;
  }

  bool get hasStartedTiming => phase == LapTimerPhase.running;

  /// Racing laps completed. The out-lap is not one.
  int get completedLaps => currentLapNumber > 0 ? currentLapNumber - 1 : 0;

  LapTimerState copyWith({
    LapTimerPhase? phase,
    String? recordingId,
    DateTime? sessionStartedAt,
    DateTime? currentLapStartedAt,
    int? currentLapNumber,
    LapTime? lastLap,
    LapTime? bestLap,
    Duration? liveDelta,
    Duration? liveDeltaAllTime,
    LapTime? predictedLap,
    DateTime? sessionBestSetAt,
    int? sampleCount,
    bool? isOutsideBounds,
    DateTime? pausedAt,
    Duration? pausedFor,
    GeoPoint? position,
    Speed? speed,
    Distance? distance,
    GpsLinkState? gpsLink,
    ObdLinkState? obdLink,
    LapCrossingReport? crossingReport,
    LapCrossingReport? lastAcceptedCrossing,
    int? crossingCount,
    AppFailure? failure,
    bool clearFailure = false,
    bool clearPausedAt = false,
    bool clearLiveDelta = false,
    bool clearLiveDeltaAllTime = false,
    bool clearPredictedLap = false,
  }) {
    return LapTimerState(
      phase: phase ?? this.phase,
      recordingId: recordingId ?? this.recordingId,
      sessionStartedAt: sessionStartedAt ?? this.sessionStartedAt,
      currentLapStartedAt: currentLapStartedAt ?? this.currentLapStartedAt,
      currentLapNumber: currentLapNumber ?? this.currentLapNumber,
      lastLap: lastLap ?? this.lastLap,
      bestLap: bestLap ?? this.bestLap,
      liveDelta: clearLiveDelta ? null : liveDelta ?? this.liveDelta,
      liveDeltaAllTime: clearLiveDeltaAllTime
          ? null
          : liveDeltaAllTime ?? this.liveDeltaAllTime,
      predictedLap: clearPredictedLap
          ? null
          : predictedLap ?? this.predictedLap,
      sessionBestSetAt: sessionBestSetAt ?? this.sessionBestSetAt,
      sampleCount: sampleCount ?? this.sampleCount,
      isOutsideBounds: isOutsideBounds ?? this.isOutsideBounds,
      pausedAt: clearPausedAt ? null : pausedAt ?? this.pausedAt,
      pausedFor: pausedFor ?? this.pausedFor,
      position: position ?? this.position,
      speed: speed ?? this.speed,
      distance: distance ?? this.distance,
      gpsLink: gpsLink ?? this.gpsLink,
      obdLink: obdLink ?? this.obdLink,
      crossingReport: crossingReport ?? this.crossingReport,
      lastAcceptedCrossing: lastAcceptedCrossing ?? this.lastAcceptedCrossing,
      crossingCount: crossingCount ?? this.crossingCount,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }

  // Value equality so a fix that changes nothing observable — a sample
  // recorded mid-lap with the delta unmoved — doesn't wake the screen.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LapTimerState &&
          other.phase == phase &&
          other.recordingId == recordingId &&
          other.sessionStartedAt == sessionStartedAt &&
          other.currentLapStartedAt == currentLapStartedAt &&
          other.currentLapNumber == currentLapNumber &&
          other.lastLap == lastLap &&
          other.bestLap == bestLap &&
          other.liveDelta == liveDelta &&
          other.liveDeltaAllTime == liveDeltaAllTime &&
          other.predictedLap == predictedLap &&
          other.sessionBestSetAt == sessionBestSetAt &&
          other.sampleCount == sampleCount &&
          other.isOutsideBounds == isOutsideBounds &&
          other.pausedAt == pausedAt &&
          other.pausedFor == pausedFor &&
          other.position == position &&
          other.speed == speed &&
          other.distance == distance &&
          other.gpsLink == gpsLink &&
          other.obdLink == obdLink &&
          other.crossingReport == crossingReport &&
          other.lastAcceptedCrossing == lastAcceptedCrossing &&
          other.crossingCount == crossingCount &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(
    phase,
    recordingId,
    sessionStartedAt,
    currentLapStartedAt,
    currentLapNumber,
    lastLap,
    bestLap,
    liveDelta,
    liveDeltaAllTime,
    predictedLap,
    sessionBestSetAt,
    sampleCount,
    Object.hash(
      isOutsideBounds,
      pausedAt,
      pausedFor,
      position,
      speed,
      distance,
    ),
    gpsLink,
    obdLink,
    Object.hash(crossingReport, lastAcceptedCrossing, crossingCount, failure),
  );
}
