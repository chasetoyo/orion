import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measured_acceleration.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/recording_store.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_collector.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../settings/application/end_when_parked_controller.dart';
import 'derived_acceleration.dart';
import 'drive_trail.dart';
import 'lap_crossing_detector.dart';
import 'lap_prediction.dart';
import 'lap_timer_state.dart';
import 'live_delta.dart';
import 'personal_best.dart';
import 'session_minimum.dart';
import 'standstill_detector.dart';

/// Everything the recorder needs to know about where it is, and what is being
/// driven there.
///
/// Two shapes, and the discipline decides which. A circuit session has a line
/// to time against and usually bounds to notice the car leaving through; the
/// other three have neither, and the difference is not a degenerate case of
/// the first — a hill climb with no start line is not a circuit session that
/// is missing one.
@immutable
class LapTimerSetup {
  /// A timed circuit session: a start line to cross, and a layout to file it
  /// under.
  ///
  /// Unnamed because it is the overwhelmingly common one, and because every
  /// caller that existed before the other disciplines did meant exactly this.
  const LapTimerSetup({
    required String this.trackConfigId,
    required GeoSegment this.startLine,
    this.bounds,
  }) : sessionType = SessionType.circuit;

  /// A session with no lap timing: free drive, hill climb or drag.
  ///
  /// [trackConfigId] stays optional rather than forbidden. Perseus keeps the
  /// two independent, and a hill climb run at a venue Orion knows is worth
  /// filing under it even though nothing will be timed — what makes the
  /// session untimed is the absence of a start line, not of a track.
  const LapTimerSetup.untimed({required this.sessionType, this.trackConfigId})
    : startLine = null,
      bounds = null;

  /// The discipline, chosen before recording started and sent verbatim to the
  /// server. Never inferred from the fields below.
  final SessionType sessionType;

  /// Null on an untimed session that wasn't run at a known layout.
  final String? trackConfigId;

  /// Null on every untimed session — there is nothing to trigger against, so
  /// the crossing detector is never armed and every sample stays on lap 0.
  final GeoSegment? startLine;

  /// Null when the track's geometry doesn't locate it well enough to tell
  /// when the car has left, and always null without a track. Sessions then
  /// simply run until stopped by hand.
  final GeoBounds? bounds;

  /// Whether this session has laps to time. The recorder's one branch.
  bool get timesLaps => startLine != null;

  /// Whether [session] was meant to have laps, recorded something, and never
  /// reached the start line.
  bool endedWithoutLaps(LapTimerState session) =>
      timesLaps && session.sampleCount > 0 && session.currentLapNumber == 0;
}

/// A crossing, as the two laps it touches: the one it ended and the one it
/// began. Lifted out of [SessionRecorder._applyCrossing] so the state change
/// stays synchronous and the disk write happens after the screen has been
/// told — a lap boundary is one event, and writing it as two independent
/// updates would let a crash land between them.
typedef _LapBoundary = ({int closed, DateTime from, DateTime at, int opened});

/// Records a session and times its laps.
///
/// Headless on purpose: it owns no widgets, holds no `BuildContext`, and
/// nothing about it assumes a phone screen. A CarPlay or Android Auto surface
/// would attach to this same state rather than needing a second
/// implementation.
class SessionRecorder extends Notifier<LapTimerState> {
  /// Samples buffered before a write. At 10 Hz this is ten seconds of data,
  /// which bounds what a crash costs without keeping the disk busy for a
  /// whole session.
  static const int flushSampleThreshold = 100;

  /// …and a time limit for the same, so a 1 Hz receiver doesn't hold a
  /// hundred seconds of driving in memory.
  static const Duration flushInterval = Duration(seconds: 5);

  /// How long the car must be continuously outside the track's bounds before
  /// the session ends itself. Long enough to survive a wrong turn, a stray
  /// fix or a lap that runs wide onto the grass; short enough that driving
  /// home doesn't record the journey.
  static const Duration boundsExitGrace = Duration(seconds: 90);

  /// How long the car has to stand before the driver is asked whether they are
  /// done. Long enough that a spin or a short stop passes without a question.
  static const Duration parkedGrace = Duration(seconds: 30);

  /// How long that question waits before the session ends itself. A session
  /// ended too soon loses the laps after it, and one ended late only holds a
  /// parked car.
  static const Duration parkedAnswerTime = Duration(minutes: 2);

  /// How often the crossing detector's verdict is logged while it keeps
  /// saying the same thing. Debug builds only — see [_logCrossingReport].
  static const Duration crossingLogInterval = Duration(seconds: 1);

  /// The smallest `elapsed_s` the backend will accept. Go's
  /// `binding:"required"` on a float64 rejects an exact `0.0` and fails the
  /// entire upload with an opaque 400, so the first sample of every session
  /// is floored to this.
  static const double minimumElapsedSeconds = 0.001;

  /// How far past the last real fix [projectedDelta] will extrapolate. A
  /// phone at ~1 Hz leaves under a second of genuine gap to cover; this is
  /// slack for a slow tick, not licence to dead-reckon through a dropped
  /// receiver.
  static const Duration _maxProjection = Duration(milliseconds: 1500);

  /// How often the predicted lap changes on screen. A 25 Hz receiver would
  /// otherwise flicker its last digit faster than it can be read.
  static const Duration predictionInterval = Duration(milliseconds: 500);

  static const double metresPerSecondPerMph = 0.44704;

  /// How long to leave a source that ended before asking for it again.
  ///
  /// Short because of the lock screen: iOS allows a few seconds after a link
  /// drops before it suspends the app, and the reconnect has to be under way
  /// by then.
  static const Duration sourceRetryDelay = Duration(seconds: 2);

  /// How long before Start a fix can be stamped and still show the receiver is
  /// working.
  ///
  /// The hand-over from the pre-start preview restarts the phone's receiver.
  /// iOS answers with its last fix, from just before the session, and can send
  /// nothing more until the phone moves.
  static const Duration recentFixAge = Duration(seconds: 5);

  /// When the getting-ready screen opened, which fixes are aged against until
  /// there is a session.
  DateTime? _preparedAt;

  /// Counts requests for the source, so one that was slow to answer can tell it
  /// has been replaced.
  int _gpsRequest = 0;

  Timer? _sourceRetry;
  StreamSubscription<PositionFix>? _subscription;
  LapCrossingDetector? _detector;
  LapTimerSetup? _setup;
  ObdCollector? _obd;

  /// A gap between fixes long enough to be worth a line in the log.
  static const Duration _notableGap = Duration(seconds: 5);

  /// Running totals for the log, reset with each session.
  int _samples = 0;
  int _obdSamples = 0;
  int _staleFixes = 0;
  DateTime? _lastTotalsLogAt;

  final List<RecordedSample> _pending = <RecordedSample>[];
  DateTime? _lastFlushAt;
  bool _isFlushing = false;

  PositionFix? _previousFix;
  DateTime? _lastInsideAt;

  /// Null for a session that never asks: an untimed one, or any with the
  /// setting off.
  StandstillDetector? _standstill;

  /// Keeps time for a parked car whose receiver has nothing more to say. A
  /// phone can go quiet until it moves, and then no fix arrives to notice.
  Timer? _parkedTimer;

  /// Whether the driver has said, at this stop, that they are carrying on.
  bool _isStaying = false;

  DateTime? _lastCrossingLogAt;
  LapCrossingOutcome? _lastLoggedOutcome;

  /// The lap the live delta is measured against: the quickest one driven so
  /// far this session, not the one just finished.
  ///
  /// The previous lap used to hold this job, which made the delta a comment on
  /// whatever happened last — a scruffy lap reset the bar and the next one read
  /// green all the way round for matching it. The best lap is the only
  /// reference a driver is actually chasing, and it is what the tile above the
  /// readout names.
  LapTrace? _bestLapTrace;

  /// The fastest lap ever driven on this track configuration, seeded from
  /// [personalBestReferenceProvider] when the session starts. Fixed for the
  /// whole session — unlike [_bestLapTrace] it does not move when today beats
  /// it, because the point of this reference is the record itself.
  LapTrace? _personalBestTrace;
  LapTrace _currentLap = LapTrace();

  LapPredictor _predictor = LapPredictor();
  DateTime? _lastPredictionAt;

  /// The wall-clock instant and speed of the last fix folded into
  /// [_currentLap], used only to dead-reckon [projectedDelta] between fixes —
  /// never written into [LapTimerState] itself.
  DateTime? _lastFixAt;
  double? _lastFixSpeedMps;

  DriveTrail _trail = DriveTrail();

  /// The way a session with no laps has gone so far, for its map to draw.
  /// Empty where there are laps.
  List<GeoPoint> get route =>
      (_setup?.timesLaps ?? false) && state.currentLapNumber > 0
      ? const <GeoPoint>[]
      : _trail.points;

  /// When the session that just stopped ended, if it was too short to keep.
  DateTime? _tooShortEndedAt;

  /// Whether the session that just stopped is waiting for [keepShortSession]
  /// or [discardShortSession].
  ///
  /// Its recording is still open, so nothing uploads it meanwhile, and the next
  /// launch drops it if the app dies before the driver answers.
  bool get isTooShort => _tooShortEndedAt != null;

  /// The teardown in flight, or the last one to finish.
  Future<void>? _stopping;

  bool _disposed = false;

  RecordingStore get _store => ref.read(recordingStoreProvider);

  TelemetrySource get _source => ref.read(telemetrySourceProvider);

  @override
  LapTimerState build() {
    ref.onDispose(() {
      _disposed = true;
      _sourceRetry?.cancel();
      _parkedTimer?.cancel();
      unawaited(_subscription?.cancel());
      unawaited(_obd?.stop());
    });
    return const LapTimerState();
  }

  /// Opens the OBD link, if there is one to open.
  ///
  /// Deliberately not awaited by [start] and deliberately unable to fail it.
  /// Finding and initialising an adapter takes seconds, and holding a driver
  /// at the start line for engine data — or refusing to record their laps
  /// because they left the dongle at home — would be the wrong trade every
  /// time. Whatever happens shows up as [LapTimerState.obdLink] and nowhere
  /// else.
  void _startObd() {
    final String? adapter = ref.read(pairedObdAdapterProvider);
    final List<ObdChannel> channels = ref.read(obdChannelsProvider);
    if (!canCollectObd(adapter, channels)) {
      debugPrint(
        'Orion: no OBD this session '
        '(adapter: $adapter, channels: ${channels.length})',
      );
      return;
    }

    late final ObdCollector collector;
    collector = ObdCollector(
      open: () =>
          ref.read(bluetoothServiceProvider).obdReadings(adapter!, channels),
      onStateChanged: (ObdLinkState state) {
        // A collector closes in its own time, and must not report over the one
        // that replaced it.
        if (identical(_obd, collector)) {
          _set(this.state.copyWith(obdLink: state));
        }
      },
    );
    _obd = collector;
    collector.start();
  }

  /// Writes down which channels the car refused, for the editor to explain
  /// itself with.
  ///
  /// A session is the only time anything actually asks the car, and an empty
  /// column in an exported file is the worst possible place to discover the
  /// answer. Best-effort: a session that ended is not worth failing over a
  /// preference write.
  Future<void> _recordRetiredObdChannels() async {
    final ObdCollector? collector = _obd;
    if (collector == null) return;
    try {
      await rememberRetiredObdChannels(
        ref.read(keyValueStoreProvider),
        collector.retired,
      );
    } catch (error) {
      debugPrint('Orion: could not record the retired OBD channels: $error');
    }
  }

  /// Opens the GPS source and the adapter without recording anything, so the
  /// getting-ready screen can wait for real data and [start] can take over the
  /// same connections.
  ///
  /// Called again while preparing, it reopens GPS on the source now chosen.
  Future<void> prepare({DateTime? now}) async {
    if (state.phase.isRecording) return;
    if (state.phase != LapTimerPhase.preparing) {
      _preparedAt = now ?? DateTime.now().toUtc();
      // The stopwatch draws the route before start(), so the last drive's line
      // has to go here.
      _trail = DriveTrail();
      _set(const LapTimerState(phase: LapTimerPhase.preparing));
      _startObd();
    }
    _releaseGps();
    _set(state.copyWith(gpsLink: GpsLinkState.acquiring, clearFailure: true));
    await _openPreparedGps(++_gpsRequest);
  }

  Future<void> _openPreparedGps(int request) async {
    final TelemetrySource source = _source;
    final AppFailure? notReady = await source.checkReady();
    if (_disposed ||
        request != _gpsRequest ||
        state.phase != LapTimerPhase.preparing) {
      return;
    }
    if (notReady == null) {
      _listenTo(source);
      return;
    }
    // A permission or a radio the driver can switch on from the screen, and
    // nothing says when they have.
    _sourceRetry = Timer(sourceRetryDelay, () => _openPreparedGps(request));
  }

  /// Closes what [prepare] opened. Does nothing once a session is recording.
  void cancelPreparation() {
    if (state.phase != LapTimerPhase.preparing) return;
    _releaseGps();
    final ObdCollector? obd = _obd;
    _obd = null;
    unawaited(obd?.stop());
    _set(const LapTimerState());
  }

  /// The phone standing in for a GPS device is one session's choice.
  void _endSessionGps() =>
      ref.read(gpsSourcePreferenceProvider.notifier).endSession();

  /// Not awaited: a device stream still connecting only cancels once that ends.
  void _releaseGps() {
    _gpsRequest++;
    _sourceRetry?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  /// Arms the timer and begins recording the out-lap.
  ///
  /// Timing does not start here — that waits for the first crossing of the
  /// start line, which is what makes the out-lap lap 0 and the first timed
  /// lap lap 1, exactly as the backend expects.
  /// [now] is injectable for the same reason as on the sync controllers: a
  /// test needs the session's start instant to sit in the same timeline as
  /// the fixes it feeds in, and a real clock puts them decades apart.
  Future<void> start(LapTimerSetup setup, {DateTime? now}) async {
    if (state.phase.isRecording) return;

    if (_subscription == null) cancelPreparation();
    final bool isPrepared = state.phase == LapTimerPhase.preparing;
    if (!isPrepared) {
      final AppFailure? notReady = await _source.checkReady();
      if (notReady != null) {
        debugPrint('Orion: session refused, GPS source not ready: $notReady');
        _endSessionGps();
        _set(state.copyWith(phase: LapTimerPhase.idle, failure: notReady));
        return;
      }
    }

    final DateTime startedAt = now ?? DateTime.now().toUtc();
    final String id = _generateRecordingId(startedAt);

    try {
      await _store.startRecording(
        id: id,
        trackConfigId: setup.trackConfigId,
        sessionType: setup.sessionType,
        startedAt: startedAt,
      );
    } catch (error, stackTrace) {
      debugPrint('Orion: could not open a recording: $error');
      debugPrintStack(stackTrace: stackTrace);
      cancelPreparation();
      _endSessionGps();
      _set(state.copyWith(failure: const StorageFailure()));
      return;
    }

    // The out-lap opens with the session. It is lap 0 and the server excludes
    // it from analysis, but it still needs its timing sent: the alternative is
    // the server deriving it from sample bounds, which is the lossy answer
    // every lap here exists to replace.
    await _openLap(id, lapNumber: 0, startedAt: startedAt);

    _setup = setup;
    // **Left null for an untimed session, and that is the whole mechanism.**
    // With no detector `_applyCrossing` never fires, the phase never leaves
    // `armed`, and every sample is written at `lapNumber == 0` — which is
    // exactly what the summary and playback screens already expect from an
    // out-lap, so a free drive needs nothing further from either of them.
    final GeoSegment? startLine = setup.startLine;
    _detector = startLine == null
        ? null
        : LapCrossingDetector(startLine: startLine);
    if (kDebugMode && startLine != null) {
      // Where the line actually is, once per session. A start line seeded a
      // few hundred metres from where the driver expects it looks exactly like
      // a detector that never fires, and only this tells them apart.
      debugPrint(
        'Orion/crossing: armed on ${setup.trackConfigId} · '
        'start line ${startLine.a} → ${startLine.b}',
      );
    }
    debugPrint(
      'Orion: session $id started (${setup.sessionType.name}, '
      'GPS from ${_source.kind.name})',
    );
    ref
        .read(analyticsProvider)
        .log(
          AnalyticsEvent.sessionStarted(
            sessionType: setup.sessionType.name,
            gpsSource: _source.kind.name,
          ),
        );
    _samples = 0;
    _obdSamples = 0;
    _staleFixes = 0;
    _lastTotalsLogAt = startedAt;
    _pending.clear();
    _lastFlushAt = startedAt;
    _previousFix = null;
    _lastInsideAt = startedAt;
    _standstill = setup.timesLaps && ref.read(endWhenParkedProvider)
        ? StandstillDetector()
        : null;
    _isStaying = false;
    _lastCrossingLogAt = null;
    _lastLoggedOutcome = null;
    _bestLapTrace = null;
    _currentLap = LapTrace();
    _trail = DriveTrail();
    _tooShortEndedAt = null;
    _lastFixAt = null;
    _lastFixSpeedMps = null;

    // Whatever the pre-start screen already warmed sitting in the cache —
    // never a fetch of its own. `ref.exists` is the guard for that: reading
    // the provider outright would create and run it right here if nothing
    // had, which is exactly the fetch this is meant to avoid. A session
    // whose reference isn't warm yet simply starts with none, same as a
    // first-ever visit to a track.
    // …and nothing at all for an untimed session, which has no laps to
    // compare and may not even name a layout to look one up by.
    final String? configId = setup.timesLaps ? setup.trackConfigId : null;
    final AutoDisposeFutureProviderFamily<LapTrace?, String> reference =
        personalBestReferenceProvider;
    _personalBestTrace = configId != null && ref.exists(reference(configId))
        ? ref.read(reference(configId)).valueOrNull
        : null;
    final AutoDisposeFutureProviderFamily<DrivenLap?, String> bestLap =
        personalBestDrivenLapProvider;
    _predictor = LapPredictor(
      personalBest: configId != null && ref.exists(bestLap(configId))
          ? ref.read(bestLap(configId)).valueOrNull
          : null,
    );
    _lastPredictionAt = null;

    _set(
      LapTimerState(
        // A phone that is standing still may not send another fix until it
        // moves, so what the getting-ready screen saw still counts.
        phase: isPrepared && state.gpsLink == GpsLinkState.live
            ? LapTimerPhase.armed
            : LapTimerPhase.awaitingFix,
        recordingId: id,
        sessionStartedAt: startedAt,
        currentLapStartedAt: startedAt,
        // For the map to open on, before the session's own first fix.
        position: isPrepared ? state.position : null,
        speed: isPrepared ? state.speed : null,
        gpsLink: isPrepared ? state.gpsLink : GpsLinkState.acquiring,
        obdLink: isPrepared ? state.obdLink : ObdLinkState.off,
      ),
    );

    if (isPrepared) {
      // Read before the session began.
      _obd?.take();
      return;
    }

    _listenTo(_source);

    // Last, and off the critical path: the timer is already recording by the
    // time the adapter is even looked for.
    _startObd();
  }

  /// Records from [source] until the session stops, asking for it again each
  /// time it ends.
  ///
  /// The source is held rather than re-read, so a session never changes
  /// receiver part way through.
  void _listenTo(TelemetrySource source) {
    _subscription = source.watch().listen(
      _onFix,
      onError: (Object error) {
        debugPrint('Orion: position stream failed: $error');
        // A source's own failure carries copy the driver can act on — "turn
        // Bluetooth on" rather than a shrug.
        _set(
          state.copyWith(
            gpsLink: GpsLinkState.lost,
            failure: error is AppFailure ? error : const UnknownFailure(),
          ),
        );
      },
      // Said out loud as well as retried: a logger that went flat on the back
      // straight is not coming back, and the driver should know.
      onDone: () {
        if (!state.phase.holdsReceivers) return;
        debugPrint('Orion: position stream ended');
        _set(state.copyWith(gpsLink: GpsLinkState.lost));
        _detector?.breakTrace();
        _sourceRetry = Timer(sourceRetryDelay, () => _listenTo(source));
      },
    );
  }

  /// Ends the session, flushes what's left and closes the recording.
  ///
  /// Called again while a stop is under way, it waits for that one. The phase
  /// turns [LapTimerPhase.finished] before the recording is closed, and until
  /// it is closed there is nothing to upload.
  Future<void> stop({DateTime? now}) async {
    if (!state.phase.isRecording) return _stopping;

    // Set before the phase changes: a listener calls back in synchronously.
    final Completer<void> stopped = Completer<void>();
    _stopping = stopped.future;
    try {
      await _stop(now);
    } finally {
      stopped.complete();
    }
  }

  Future<void> _stop(DateTime? now) async {
    // Phase first, and the source let go without waiting on it.
    //
    // Awaiting the cancel is what made "End session" hang. A RaceBox stream
    // that has not produced a fix yet is still inside its connect — a scan
    // window is twelve seconds, and an absent device never finishes at all —
    // and `cancel()` does not complete until that does. The screen sat there,
    // the driver pressed End again, and each queued attempt eventually popped
    // a route that was no longer there.
    //
    // Nothing is lost by not waiting: [_onFix] ignores everything once the
    // phase is no longer recording, so a late fix arriving mid-teardown is
    // already dropped.
    final StreamSubscription<PositionFix>? fixes = _subscription;
    _subscription = null;
    _sourceRetry?.cancel();
    _parkedTimer?.cancel();
    final String? id = state.recordingId;
    _set(state.copyWith(phase: LapTimerPhase.finished));
    unawaited(fixes?.cancel());
    _logTotals('session $id stopped');
    _countFinished();

    await _recordRetiredObdChannels();
    unawaited(_obd?.stop());
    _obd = null;

    if (id == null) return;

    await _flush(force: true);
    if (_setup?.endedWithoutLaps(state) ?? false) await _keepAsFreeDrive(id);
    // The last fix's time, not the wall clock: a session that ended because
    // the car left the track ended when it left, not when the grace period
    // happened to expire.
    final DateTime endedAt =
        now ?? _previousFix?.timestamp ?? DateTime.now().toUtc();
    if (_endedTooShort(endedAt)) {
      debugPrint('Orion: session $id is too short to keep without asking');
      _tooShortEndedAt = endedAt;
      return;
    }
    await _close(id, endedAt);
  }

  /// A circuit session that never reached the start line has nothing to time,
  /// but it is still a drive. Kept as one rather than thrown away.
  Future<void> _keepAsFreeDrive(String id) async {
    try {
      await _store.setSessionType(id, SessionType.freeDrive);
    } catch (error) {
      // The upload files it again before sending it.
      debugPrint('Orion: could not keep $id as a free drive: $error');
    }
  }

  Future<void> _close(String id, DateTime endedAt) async {
    try {
      await _store.finishRecording(id, endedAt);
    } catch (error) {
      debugPrint('Orion: could not close the recording: $error');
      _set(state.copyWith(failure: const StorageFailure()));
    }
  }

  /// A recording with no samples is closed as usual: the upload queue drops it
  /// by itself, so offering to save it would be a promise the queue breaks.
  bool _endedTooShort(DateTime endedAt) {
    final LapTimerSetup? setup = _setup;
    final DateTime? from = state.sessionStartedAt;
    if (setup == null || from == null || state.failure is StorageFailure) {
      return false;
    }
    if (state.sampleCount == 0) return false;
    return isTooShortToKeep(
      type: setup.sessionType,
      completedLaps: state.completedLaps,
      length: endedAt.difference(from),
      distance: _trail.distance,
    );
  }

  /// Closes a session that [isTooShort] after all, which queues its upload.
  Future<void> keepShortSession() async {
    final String? id = state.recordingId;
    final DateTime? endedAt = _tooShortEndedAt;
    _tooShortEndedAt = null;
    if (id != null && endedAt != null) await _close(id, endedAt);
  }

  /// Deletes a session that [isTooShort].
  Future<void> discardShortSession() async {
    final String? id = state.recordingId;
    if (id == null || !isTooShort) return;
    _tooShortEndedAt = null;
    try {
      await _store.deleteRecording(id);
    } catch (error) {
      // Still open, so the next launch drops it.
      debugPrint('Orion: could not delete the recording: $error');
    }
  }

  void _countFinished() {
    final LapTimerSetup? setup = _setup;
    final DateTime? from = state.sessionStartedAt;
    if (setup == null || from == null) return;
    ref
        .read(analyticsProvider)
        .log(
          AnalyticsEvent.sessionFinished(
            sessionType: setup.sessionType.name,
            gpsSource: _source.kind.name,
            laps: state.completedLaps,
            length: (_previousFix?.timestamp ?? from).difference(from),
            hadObd: _obdSamples > 0,
          ),
        );
  }

  /// Returns to idle once the driver has seen the finished session.
  void reset() {
    _endSessionGps();
    if (state.phase == LapTimerPhase.idle) return;
    _set(const LapTimerState());
  }

  Future<void> _onFix(PositionFix fix) async {
    if (_disposed) return;
    if (state.phase == LapTimerPhase.preparing) {
      // An old cached position says nothing about GPS now.
      if (_preparedAt!.difference(fix.timestamp) <= recentFixAge) {
        _set(_placedAt(fix, _withLiveGps(state)));
      }
      return;
    }
    if (!state.phase.isRecording) return;

    final DateTime? sessionStart = state.sessionStartedAt;
    if (sessionStart == null) return;

    // A cached fix delivered after the stream opens can predate the session.
    // Recording it would give the sample a negative elapsed_s, which the
    // backend rejects outright.
    if (fix.timestamp.isBefore(sessionStart)) {
      _staleFixes++;
      // Once, not per fix: a receiver whose clock runs behind the phone's
      // sends twenty-five of these a second.
      if (_staleFixes == 1) {
        debugPrint(
          'Orion: skipping fixes stamped before the session, first is '
          '${sessionStart.difference(fix.timestamp).inMilliseconds} ms early',
        );
      }
      // Not recorded, but the driver is no longer waiting for GPS.
      // Its place is still where the car is, and a parked phone may send no
      // other for a while.
      if (sessionStart.difference(fix.timestamp) <= recentFixAge) {
        _set(_placedAt(fix, _withLiveGps(state)));
      }
      return;
    }
    _logGap(fix, sessionStart);

    LapTimerState next = _withLiveGps(state);

    final DateTime? crossing = _detector?.offer(fix);
    // Captured before the state moves on, because closing a lap needs the
    // start [_applyCrossing] is about to overwrite.
    _LapBoundary? boundary;
    if (crossing != null) {
      final int closed = next.currentLapNumber;
      final DateTime? from = next.currentLapStartedAt;
      next = _applyCrossing(next, crossing);
      if (from != null) {
        boundary = (
          closed: closed,
          from: from,
          at: crossing,
          opened: next.currentLapNumber,
        );
      }
    }
    next = _applyCrossingDebug(next);

    next = _applyBounds(next, fix);
    _recordSample(fix, sessionStart, next.currentLapNumber);

    final ({Duration? sessionDelta, Duration? allTimeDelta}) deltas =
        _updateTraces(fix, next);
    _trail.add(fix);
    next = _placedAt(fix, next).copyWith(
      sampleCount: next.sampleCount + 1,
      distance: _trail.distance,
      liveDelta: deltas.sessionDelta,
      clearLiveDelta: deltas.sessionDelta == null,
      liveDeltaAllTime: deltas.allTimeDelta,
      clearLiveDeltaAllTime: deltas.allTimeDelta == null,
    );
    next = _updatePrediction(fix, next);

    _set(next);
    if (boundary != null) await _recordLapBoundary(boundary);
    await _flush();

    if (next.isOutsideBounds && _hasLeftForGood(fix.timestamp)) {
      await stop();
      return;
    }
    await _watchParking(fix);
  }

  /// Notices the car being parked, and driving off again.
  ///
  /// Only once a lap has begun. Before that the car may be waiting on the grid,
  /// and ending the session there would lose the whole drive.
  Future<void> _watchParking(PositionFix fix) async {
    final StandstillDetector? standstill = _standstill;
    if (standstill == null || !state.phase.isRecording) return;
    standstill.add(fix);
    _parkedTimer?.cancel();

    if (standstill.isMoving) {
      _isStaying = false;
      _set(state.copyWith(clearParkedAt: true));
      return;
    }
    if (state.phase != LapTimerPhase.running) return;
    await _checkParked(fix.timestamp);
  }

  Future<void> _checkParked(DateTime now) async {
    if (_isStaying) return;

    DateTime? parkedAt = state.parkedAt;
    if (parkedAt == null) {
      final DateTime? since = _standstill?.standingSince;
      if (since == null) return;
      final DateTime due = since.add(parkedGrace);
      if (now.isBefore(due)) {
        // Without a receiver there is no telling what the car is doing.
        _checkParkedAt(
          due,
          now,
          onlyIf: () => state.gpsLink == GpsLinkState.live,
        );
        return;
      }
      debugPrint('Orion: the car is parked, asking whether to end');
      parkedAt = now;
      _set(state.copyWith(parkedAt: now));
    }

    final DateTime end = parkedAt.add(parkedAnswerTime);
    if (now.isBefore(end)) {
      // Whatever the receiver does: a parked driver switches it off.
      _checkParkedAt(end, now, onlyIf: () => true);
      return;
    }
    debugPrint('Orion: ending, the car stayed parked');
    await stop();
  }

  void _checkParkedAt(
    DateTime due,
    DateTime now, {
    required bool Function() onlyIf,
  }) {
    _parkedTimer?.cancel();
    _parkedTimer = Timer(due.difference(now), () {
      if (state.phase.isRecording && onlyIf()) unawaited(_checkParked(due));
    });
  }

  /// The driver is carrying on, so this stop is not asked about again.
  void keepDriving() {
    if (!state.isParked) return;
    _parkedTimer?.cancel();
    _isStaying = true;
    _set(state.copyWith(clearParkedAt: true));
  }

  static LapTimerState _placedAt(PositionFix fix, LapTimerState current) =>
      current.copyWith(
        position: fix.position,
        speed: fix.speedMph == null ? null : Speed.fromMph(fix.speedMph!),
      );

  LapTimerState _withLiveGps(LapTimerState current) {
    LapTimerState next = current;
    if (next.phase == LapTimerPhase.awaitingFix) {
      next = next.copyWith(phase: LapTimerPhase.armed, clearFailure: true);
    }
    // A fix after a drop is the link coming back, so stop saying it is gone.
    // A storage failure is not about the link and stays.
    if (next.gpsLink != GpsLinkState.live) {
      next = next.copyWith(
        gpsLink: GpsLinkState.live,
        clearFailure: next.failure is! StorageFailure,
      );
    }
    return next;
  }

  void _logGap(PositionFix fix, DateTime sessionStart) {
    final DateTime? previous = _previousFix?.timestamp;
    final Duration gap = fix.timestamp.difference(previous ?? sessionStart);
    if (previous == null) {
      debugPrint('Orion: first fix ${gap.inMilliseconds} ms into the session');
    } else if (gap >= _notableGap) {
      debugPrint('Orion: ${gap.inSeconds} s without a fix');
    }
  }

  void _logTotals(String what) => debugPrint(
    'Orion: $what: $_samples samples, $_obdSamples with OBD, '
    '$_staleFixes skipped',
  );

  /// Writes a crossing down: the lap it finished, and the one it started.
  ///
  /// The duration is the same subtraction [_applyCrossing] shows the driver,
  /// so the number Perseus stores is the number that was on the phone. It is
  /// deliberately not left for the server to recompute from the two
  /// timestamps: those cross a device clock, and this does not.
  Future<void> _recordLapBoundary(_LapBoundary boundary) async {
    final String? id = state.recordingId;
    if (id == null) return;

    // A lap cannot have taken no time, and the server rejects the whole
    // upload over one that claims to. Only ever reachable on the out-lap:
    // every later crossing is held off by `minimumLapInterval`, but the first
    // has no floor, so a driver who arms the timer while already on the line
    // can close lap 0 in under a millisecond.
    final int measured = boundary.at.difference(boundary.from).inMilliseconds;
    try {
      await _store.closeLap(
        id,
        lapNumber: boundary.closed,
        endedAt: boundary.at,
        durationMs: math.max(1, measured),
      );
    } catch (error) {
      debugPrint('Orion: could not close lap ${boundary.closed}: $error');
    }
    await _openLap(id, lapNumber: boundary.opened, startedAt: boundary.at);
  }

  /// Opens a lap, and treats failing to as a bad day rather than a disaster.
  ///
  /// A lap that never reaches the table simply isn't sent, and Perseus falls
  /// back to sample-derived bounds for that one lap. Losing a drive over a
  /// failed write to a table that only improves the drive's timing would be
  /// the wrong trade by a mile.
  Future<void> _openLap(
    String recordingId, {
    required int lapNumber,
    required DateTime startedAt,
  }) async {
    try {
      await _store.openLap(
        recordingId,
        lapNumber: lapNumber,
        startedAt: startedAt,
      );
    } catch (error) {
      debugPrint('Orion: could not open lap $lapNumber: $error');
    }
  }

  /// Closes the lap that was running and opens the next one.
  LapTimerState _applyCrossing(LapTimerState current, DateTime crossing) {
    final DateTime? lapStart = current.currentLapStartedAt;

    final GeoPoint? at = _detector?.lastAcceptedReport?.crossingPoint;
    _lastPredictionAt = null;

    // The out-lap has no time worth reporting — it started when the driver
    // pressed go, not at a line — so crossing out of it only starts the clock.
    if (current.phase != LapTimerPhase.running || lapStart == null) {
      _bestLapTrace = null;
      _currentLap = LapTrace();
      _predictor.startLap(at);
      return current.copyWith(
        phase: LapTimerPhase.running,
        currentLapNumber: 1,
        currentLapStartedAt: crossing,
        clearLiveDelta: true,
        clearLiveDeltaAllTime: true,
        clearPredictedLap: true,
      );
    }

    final LapTime lap = LapTime.fromMilliseconds(
      crossing.difference(lapStart).inMilliseconds,
    );
    final LapTime? best = current.bestLap;
    final bool isBest = best == null || lap.milliseconds < best.milliseconds;

    // Only a best lap becomes the reference; anything slower is driven past
    // and forgotten.
    if (isBest) _bestLapTrace = _currentLap;
    _currentLap = LapTrace();
    _predictor
      ..finishLap(at, lap.duration)
      ..startLap(at);

    return current.copyWith(
      currentLapNumber: current.currentLapNumber + 1,
      currentLapStartedAt: crossing,
      lastLap: lap,
      bestLap: isBest ? lap : best,
      sessionBestSetAt: isBest ? crossing : current.sessionBestSetAt,
      clearLiveDelta: true,
      clearLiveDeltaAllTime: true,
      clearPredictedLap: true,
    );
  }

  /// Publishes and logs the detector's account of the fix just offered.
  ///
  /// Debug builds only, on both counts. In release this returns [current]
  /// untouched, so the state changes exactly as often as it did before any of
  /// this existed and a 25 Hz receiver isn't waking the screen with a distance
  /// that moves every fix.
  LapTimerState _applyCrossingDebug(LapTimerState current) {
    if (!kDebugMode) return current;

    final LapCrossingReport? report = _detector?.lastReport;
    if (report == null) return current;

    _logCrossingReport(report, current);
    return current.copyWith(
      crossingReport: report,
      lastAcceptedCrossing: _detector?.lastAcceptedReport,
      crossingCount: _detector?.crossingCount,
    );
  }

  /// One line a second, plus every line that says something new.
  ///
  /// A RaceBox delivers twenty-five fixes a second and `debugPrint` throttles
  /// its own output, so logging all of them would push the one interesting
  /// line — the verdict changing, or a crossing landing — off the end of the
  /// buffer before anyone read it.
  void _logCrossingReport(LapCrossingReport report, LapTimerState current) {
    final DateTime? lastLog = _lastCrossingLogAt;
    final bool notable =
        report.outcome != _lastLoggedOutcome ||
        report.outcome == LapCrossingOutcome.crossed;
    final bool due =
        lastLog == null || report.at.difference(lastLog) >= crossingLogInterval;
    if (!notable && !due) return;

    _lastCrossingLogAt = report.at;
    _lastLoggedOutcome = report.outcome;

    final String? stride = report.stride == null
        ? null
        : '${report.stride!.metres.toStringAsFixed(1)} m in '
              '${(report.interval!.inMilliseconds / 1000).toStringAsFixed(2)} s';

    debugPrint(
      'Orion/crossing: ${report.outcome.name} · '
      '${report.distanceToLine.metres.toStringAsFixed(1)} m to line '
      '(was ${report.previousDistanceToLine?.metres.toStringAsFixed(1) ?? '?'}) · '
      '${report.speedMph?.toStringAsFixed(0) ?? '?'} mph · '
      '±${report.accuracyM?.toStringAsFixed(0) ?? '?'} m · '
      'moved ${stride ?? '?'} · '
      'lap ${current.currentLapNumber} · '
      'crossings ${_detector?.crossingCount ?? 0} · '
      '${report.at.toIso8601String()}',
    );

    // The crossing point on its own line, so it can be lifted out of the log
    // and dropped straight into a map. This is where the *stored* line lies on
    // the ground, which is the only way to check it against where it was meant
    // to go.
    if (report.crossingPoint case final GeoPoint point) {
      debugPrint(
        'Orion/crossing: crossed at '
        '${point.latitude.toStringAsFixed(7)},'
        '${point.longitude.toStringAsFixed(7)} '
        // The interpolated instant, which is what the lap clock starts from.
        // `report.at` above is the fix that revealed the crossing, and is
        // later by up to one sample interval.
        'at ${report.crossedAt?.toIso8601String() ?? '?'}',
      );
    }
  }

  LapTimerState _applyBounds(LapTimerState current, PositionFix fix) {
    final GeoBounds? bounds = _setup?.bounds;
    if (bounds == null) return current;

    final bool inside = bounds.contains(fix.position);
    if (inside) _lastInsideAt = fix.timestamp;
    return current.copyWith(isOutsideBounds: !inside);
  }

  bool _hasLeftForGood(DateTime now) {
    final DateTime? lastInside = _lastInsideAt;
    if (lastInside == null) return false;
    return now.difference(lastInside) >= boundsExitGrace;
  }

  void _recordSample(PositionFix fix, DateTime sessionStart, int lapNumber) {
    final PositionFix? previous = _previousFix;
    _previousFix = fix;

    // A source with its own accelerometer wins outright. Differentiating a
    // position that arrived alongside a measured value would be strictly
    // worse: it lags, it smooths, and it cannot see a kerb strike at all.
    final MeasuredAcceleration? measured = fix.acceleration;
    final DerivedAcceleration derived = measured != null || previous == null
        ? DerivedAcceleration.zero
        : derivedAcceleration(previous: previous, current: fix);

    final double elapsed = math.max(
      minimumElapsedSeconds,
      fix.timestamp.difference(sessionStart).inMicroseconds / 1e6,
    );

    // Non-null on the first sample after a reading arrives, and null on every
    // sample after that. An ELM327 manages a few readings a second across all
    // its channels while a RaceBox produces 25 fixes, so stamping the last
    // known values onto every sample would repeat each channel name 25 times a
    // second on disk to say nothing new — and would make `obd_update` a
    // constant rather than a fact. A sparse column is also what RaceRender's
    // ` *OBD` suffix is for: it interpolates those channels itself.
    final Map<String, double>? obd = _obd?.take();

    _samples++;
    if (obd != null) _obdSamples++;
    // Once a minute, so an adapter that goes quiet without dropping its link
    // shows up as a total that stops moving.
    final DateTime? lastTotals = _lastTotalsLogAt;
    if (lastTotals == null ||
        fix.timestamp.difference(lastTotals) >= const Duration(minutes: 1)) {
      _lastTotalsLogAt = fix.timestamp;
      _logTotals('recording');
    }

    _pending.add(
      RecordedSample(
        lapNumber: lapNumber,
        elapsedS: elapsed,
        lat: fix.latitude,
        lng: fix.longitude,
        accuracyM: fix.accuracyM ?? 0,
        altitudeM: fix.altitudeM ?? 0,
        speedMph: fix.speedMph ?? 0,
        heading: fix.heading ?? 0,
        accelX: measured?.longitudinalG ?? derived.longitudinalG,
        accelY: measured?.lateralG ?? derived.lateralG,
        // Without an accelerometer the vertical axis keeps its default of 1:
        // gravity and nothing else, because nothing measured it.
        accelZ: measured?.verticalG ?? 1,
        obd: obd,
        obdUpdate: obd != null,
        recordedAt: fix.timestamp,
      ),
    );
  }

  /// Extends the current lap's trace and returns the live gap to the session's
  /// best lap, or null while there is nothing honest to compare against.
  ({Duration? sessionDelta, Duration? allTimeDelta}) _updateTraces(
    PositionFix fix,
    LapTimerState current,
  ) {
    _lastFixAt = fix.timestamp;
    _lastFixSpeedMps = fix.speedMph == null
        ? null
        : fix.speedMph! * metresPerSecondPerMph;

    final DateTime? lapStart = current.currentLapStartedAt;
    if (lapStart == null) return (sessionDelta: null, allTimeDelta: null);

    _currentLap.add(fix.position, fix.timestamp.difference(lapStart));
    if (current.phase != LapTimerPhase.running) {
      return (sessionDelta: null, allTimeDelta: null);
    }

    return (
      sessionDelta: liveDelta(reference: _bestLapTrace, current: _currentLap),
      allTimeDelta: liveDelta(
        reference: _personalBestTrace,
        current: _currentLap,
      ),
    );
  }

  /// Extends the predictor's lap, and shows what it says every
  /// [predictionInterval].
  LapTimerState _updatePrediction(PositionFix fix, LapTimerState current) {
    final DateTime? lapStart = current.currentLapStartedAt;
    if (current.phase != LapTimerPhase.running || lapStart == null) {
      return current;
    }
    _predictor.addFix(fix.position, fix.timestamp.difference(lapStart));

    final DateTime? last = _lastPredictionAt;
    if (last != null && fix.timestamp.difference(last) < predictionInterval) {
      return current;
    }
    _lastPredictionAt = fix.timestamp;

    final Duration? predicted = _predictor.predict();
    if (predicted == null) return current.copyWith(clearPredictedLap: true);
    // To the tenth, because the third and second digits would be made up.
    return current.copyWith(
      predictedLap: LapTime.fromMilliseconds(
        (predicted.inMilliseconds / 100).round() * 100,
      ),
    );
  }

  /// A dead-reckoned account of the live delta as of [now], projected forward
  /// from the last GPS fix at its own last known speed.
  ///
  /// The GPS updates roughly once a second; the screen ticks every frame. Left
  /// alone, the delta would visibly step once a second next to a lap clock
  /// that moves continuously. This is display-only — nothing here is stored,
  /// and the next real fix always wins outright.
  ///
  /// Capped at [_maxProjection]: past that a fix has gone stale rather than
  /// merely late, and projecting further would invent distance the car may
  /// never have covered — braking for a corner the last fix didn't see coming.
  Duration? projectedDelta({
    required DateTime now,
    required bool useAllTimeBest,
  }) {
    if (state.phase != LapTimerPhase.running) return null;
    if (!_currentLap.isUsable) return null;

    final LapTrace? reference = useAllTimeBest
        ? _personalBestTrace
        : _bestLapTrace;
    if (reference == null || !reference.isUsable) return null;

    final DateTime? lastFixAt = _lastFixAt;
    if (lastFixAt == null) return null;

    final Duration sinceLastFix = now.difference(lastFixAt);
    final Duration projection = sinceLastFix < Duration.zero
        ? Duration.zero
        : sinceLastFix > _maxProjection
        ? _maxProjection
        : sinceLastFix;

    final double speedMps = _lastFixSpeedMps ?? 0;
    final double projectedDistance =
        _currentLap.distanceMetres + speedMps * projection.inMicroseconds / 1e6;

    final Duration? referenceTime = reference.timeAtDistance(projectedDistance);
    if (referenceTime == null) return null;

    return (_currentLap.elapsed + projection) - referenceTime;
  }

  Future<void> _flush({bool force = false}) async {
    if (_isFlushing || _pending.isEmpty) return;

    final DateTime newest = _pending.last.recordedAt;
    final DateTime? lastFlush = _lastFlushAt;
    final bool dueByTime =
        lastFlush == null || newest.difference(lastFlush) >= flushInterval;
    if (!force && _pending.length < flushSampleThreshold && !dueByTime) {
      return;
    }

    final String? id = state.recordingId;
    if (id == null) return;

    final List<RecordedSample> batch = List<RecordedSample>.of(_pending);
    _pending.clear();
    _lastFlushAt = newest;
    _isFlushing = true;
    try {
      await _store.appendSamples(id, batch);
    } catch (error) {
      debugPrint('Orion: could not flush samples: $error');
      // Put them back rather than losing the driving. The next flush tries
      // again, and a full disk surfaces as a failure the screen can show.
      _pending.insertAll(0, batch);
      _set(state.copyWith(failure: const StorageFailure()));
    } finally {
      _isFlushing = false;
    }
  }

  /// Riverpod throws on a write after disposal, and a fix can land in that
  /// window. The equality check keeps an unchanged tick from waking the
  /// screen.
  void _set(LapTimerState next) {
    if (_disposed || next == state) return;
    state = next;
  }

  /// Unique enough without pulling in a UUID package: the start instant to
  /// the microsecond, plus randomness in case two sessions somehow begin in
  /// the same one.
  static String _generateRecordingId(DateTime startedAt) {
    final int suffix = math.Random().nextInt(0xFFFFFF);
    return 'rec-${startedAt.microsecondsSinceEpoch}-'
        '${suffix.toRadixString(16).padLeft(6, '0')}';
  }
}

final NotifierProvider<SessionRecorder, LapTimerState> sessionRecorderProvider =
    NotifierProvider<SessionRecorder, LapTimerState>(
      SessionRecorder.new,
      name: 'sessionRecorder',
    );
