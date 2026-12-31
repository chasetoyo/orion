import 'dart:async';
import 'dart:convert';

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
  final Map<String, Map<String, SavedResponse>> _saved =
      <String, Map<String, SavedResponse>>{};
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
    _saved.remove(id);
    _controller.add(_sessions);
  }

  @override
  Future<void> clear() async {
    _sessions.clear();
    _saved.clear();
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
      summaryStatus: switch (existing.summaryStatus) {
        SummaryStatus.pending ||
        SummaryStatus.processing => SummaryStatus.ready,
        final SummaryStatus? other => other,
      },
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
  Future<SavedResponse?> savedResponse(String ownerId, String key) async =>
      _saved[ownerId]?[key];

  @override
  Future<Map<String, DateTime?>> savedKeys(String ownerId) async =>
      <String, DateTime?>{
        for (final MapEntry<String, SavedResponse> entry
            in (_saved[ownerId] ?? const <String, SavedResponse>{}).entries)
          entry.key: entry.value.computedAt,
      };

  @override
  Future<void> saveResponse(
    String ownerId,
    String key,
    Object? body, {
    DateTime? computedAt,
  }) async {
    // Through JSON and back, as a real store does.
    (_saved[ownerId] ??= <String, SavedResponse>{})[key] = (
      body: jsonDecode(jsonEncode(body)),
      computedAt: computedAt,
    );
  }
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
