import 'package:flutter/foundation.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/obd/obd_collector.dart';

/// Where a session is in its life.
enum LapTimerPhase {
  /// Nothing running.
  idle,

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
    this.sessionBestSetAt,
    this.sampleCount = 0,
    this.isOutsideBounds = false,
    this.obdLink = ObdLinkState.off,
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

  /// Gap to the previous lap at the point the car has reached. Negative is
  /// ahead. Null when there is nothing honest to compare against yet.
  final Duration? liveDelta;

  /// When the current best lap was set, so the screen can flash and then stop
  /// flashing. Not a bool: a flag would need clearing on a timer, and this
  /// lets the widget decide how long "just now" means.
  final DateTime? sessionBestSetAt;

  final int sampleCount;

  /// True while the car is outside the track's bounds. Sustained, this ends
  /// the session on its own.
  final bool isOutsideBounds;

  /// Where the OBD-II adapter is, if there is one.
  ///
  /// Deliberately separate from [failure]. Engine data rides along with a lap
  /// timer; an adapter that is missing or has stopped answering is worth
  /// showing, but it is never a reason to interrupt the driver or to stop
  /// recording the drive.
  final ObdLinkState obdLink;

  final AppFailure? failure;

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
    DateTime? sessionBestSetAt,
    int? sampleCount,
    bool? isOutsideBounds,
    ObdLinkState? obdLink,
    AppFailure? failure,
    bool clearFailure = false,
    bool clearLiveDelta = false,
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
      sessionBestSetAt: sessionBestSetAt ?? this.sessionBestSetAt,
      sampleCount: sampleCount ?? this.sampleCount,
      isOutsideBounds: isOutsideBounds ?? this.isOutsideBounds,
      obdLink: obdLink ?? this.obdLink,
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
          other.sessionBestSetAt == sessionBestSetAt &&
          other.sampleCount == sampleCount &&
          other.isOutsideBounds == isOutsideBounds &&
          other.obdLink == obdLink &&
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
    sessionBestSetAt,
    sampleCount,
    isOutsideBounds,
    obdLink,
    failure,
  );
}
