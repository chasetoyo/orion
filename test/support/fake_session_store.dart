import 'dart:async';

import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';

/// An in-memory [SessionStore], for widget tests — same reasoning as
/// [FakeTrackStore]: the point of the interface is that the UI never knows
/// which engine is behind it.
///
/// A real [DriftSessionStore] against a real database is deliberately not
/// used in widget tests: disposing a drift query stream schedules a
/// zero-duration timer as part of its own cleanup, and a widget test's
/// implicit teardown never pumps a frame afterward to let it fire, which
/// trips flutter_test's "pending timer" invariant. Provider-level tests
/// (no widget tree, no implicit teardown) don't hit this and use the real
/// store — see `session_summary_providers_test.dart`.
class FakeSessionStore implements SessionStore {
  FakeSessionStore([List<StoredSession> initial = const <StoredSession>[]])
    : _sessions = List<StoredSession>.of(initial) {
    _controller.add(_sessions);
  }

  final List<StoredSession> _sessions;
  final Map<String, List<StoredLap>> _laps = <String, List<StoredLap>>{};
  final Map<String, Map<int, List<StoredSample>>> _samples =
      <String, Map<int, List<StoredSample>>>{};
  final StreamController<List<StoredSession>> _controller =
      StreamController<List<StoredSession>>.broadcast();

  @override
  Stream<List<StoredSession>> watchSessions() async* {
    yield _sessions;
    yield* _controller.stream;
  }

  @override
  Future<StoredSession?> sessionById(String id) async {
    for (final StoredSession session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  @override
  Future<int> count() async => _sessions.length;

  @override
  Future<void> deleteSession(String id) async {
    _sessions.removeWhere((StoredSession session) => session.id == id);
    _laps.remove(id);
    _samples.remove(id);
    _controller.add(_sessions);
  }

  @override
  Future<void> clear() async {
    _sessions.clear();
    _controller.add(_sessions);
  }

  @override
  Future<void> upsertSessions(List<ApiSession> sessions) async {}

  @override
  Future<void> replaceAll(List<ApiSession> sessions) async {}

  @override
  Future<void> applyChanges(
    List<ApiSession> upserts,
    List<String> deletedIds,
  ) async {
    for (final String id in deletedIds) {
      await deleteSession(id);
    }
  }

  @override
  Future<void> upsertSummary(
    String sessionId,
    ApiSessionSummary summary,
  ) async {
    final int index = _sessions.indexWhere(
      (StoredSession session) => session.id == sessionId,
    );
    if (index == -1) return;
    final StoredSession existing = _sessions[index];
    _sessions[index] = StoredSession(
      id: existing.id,
      userId: existing.userId,
      trackConfigId: existing.trackConfigId,
      status: existing.status,
      sessionType: existing.sessionType,
      isPersonalBest: existing.isPersonalBest,
      summaryStatus: existing.summaryStatus,
      summaryAttempts: existing.summaryAttempts,
      startedAt: existing.startedAt,
      endedAt: existing.endedAt,
      createdAt: existing.createdAt,
      updatedAt: existing.updatedAt,
      trackName: existing.trackName,
      configName: existing.configName,
      summary: StoredSessionSummary(
        isDetailed: true,
        bestLapMs: summary.bestLapMs,
        avgLapMs: summary.avgLapMs,
        lapCount: summary.lapCount,
        totalTimeMs: summary.totalTimeMs,
        topSpeedMph: summary.topSpeedMph,
        topAccelG: summary.topAccelG,
        totalDistanceM: summary.totalDistanceM,
        durationMs: summary.durationMs,
        avgSpeedMph: summary.avgSpeedMph,
        maxLatG: summary.maxLatG,
        maxLongG: summary.maxLongG,
        peakG: summary.peakG,
        scoreVersion: summary.scoreVersion,
        scorePace: summary.scorePace,
        scoreConsistency: summary.scoreConsistency,
        scoreControl: summary.scoreControl,
        controlGripScore: summary.controlGripScore,
        controlSmoothScore: summary.controlSmoothScore,
        scoreExecution: summary.scoreExecution,
        scoreImprovement: summary.scoreImprovement,
        scoreOverall: summary.scoreOverall,
        scoreConfidence: summary.scoreConfidence,
        scoreReasons: summary.scoreReasons,
        paceReferenceMs: summary.paceReferenceMs,
        paceReferenceSource: summary.paceReferenceSource,
        theoreticalBestMs: summary.theoreticalBestMs,
        cleanLapCount: summary.cleanLapCount,
        segmentCount: summary.segmentCount,
        segmentSource: summary.segmentSource,
        cornerCount: summary.cornerCount,
        traceChannels: summary.traceChannels,
        computedAt: summary.computedAt,
      ),
    );
    _controller.add(_sessions);
  }

  @override
  Future<void> upsertLaps(String sessionId, List<ApiLap> laps) async {
    _laps[sessionId] = <StoredLap>[
      for (final ApiLap lap in laps)
        StoredLap(
          id: lap.id,
          sessionId: sessionId,
          lapNumber: lap.lapNumber,
          quality: lap.quality,
          qualityReason: lap.qualityReason,
          startedAt: lap.startedAt,
          endedAt: lap.endedAt,
          durationMs: lap.durationMs,
          createdAt: lap.createdAt,
        ),
    ]..sort((StoredLap a, StoredLap b) => a.lapNumber.compareTo(b.lapNumber));
  }

  @override
  Future<void> upsertSamples(
    String sessionId,
    int lapNumber,
    List<ApiTelemetrySample> samples,
  ) async {
    final Map<int, List<StoredSample>> forSession = _samples.putIfAbsent(
      sessionId,
      () => <int, List<StoredSample>>{},
    );
    forSession[lapNumber] =
        <StoredSample>[
          for (final ApiTelemetrySample sample in samples)
            StoredSample(
              id: sample.id,
              sessionId: sessionId,
              lapId: sample.lapId,
              lapNumber: sample.lapNumber,
              elapsedS: sample.elapsedS,
              gpsUpdate: sample.gpsUpdate,
              gpsDelaySeconds: sample.gpsDelaySeconds,
              accuracyM: sample.accuracyM,
              lat: sample.lat,
              lng: sample.lng,
              altitudeM: sample.altitudeM,
              speedMph: sample.speedMph,
              heading: sample.heading,
              accelX: sample.accelX,
              accelY: sample.accelY,
              accelZ: sample.accelZ,
              obdUpdate: sample.obdUpdate,
              obd: sample.obd.isEmpty
                  ? null
                  : <String, double>{
                      for (final MapEntry<String, Object?> e
                          in sample.obd.entries)
                        if (e.value is num) e.key: (e.value! as num).toDouble(),
                    },
              recordedAt: sample.recordedAt,
            ),
        ]..sort(
          (StoredSample a, StoredSample b) => a.elapsedS.compareTo(b.elapsedS),
        );
  }

  @override
  Future<List<StoredLap>> lapsFor(String sessionId) async =>
      _laps[sessionId] ?? const <StoredLap>[];

  @override
  Future<List<StoredSample>> samplesFor(
    String sessionId,
    int lapNumber,
  ) async => _samples[sessionId]?[lapNumber] ?? const <StoredSample>[];
}

/// Builds a [StoredSession] without going through the API models.
StoredSession storedSession({
  required String id,
  String? trackName = 'Summit Point',
  String? configName = 'Club',
  String? trackConfigId,
  DateTime? startedAt,
  DateTime? endedAt,
  DateTime? updatedAt,
  SessionStatus? status = SessionStatus.closed,
  SessionType? sessionType,
  bool isPersonalBest = false,
  SummaryStatus? summaryStatus,
  int? summaryAttempts,
  StoredSessionSummary? summary,
}) {
  return StoredSession(
    id: id,
    userId: 'user-1',
    trackName: trackName,
    configName: configName,
    trackConfigId: trackConfigId,
    startedAt: startedAt,
    endedAt: endedAt,
    updatedAt: updatedAt,
    status: status,
    sessionType: sessionType,
    isPersonalBest: isPersonalBest,
    summaryStatus: summaryStatus,
    summaryAttempts: summaryAttempts,
    summary: summary,
  );
}
