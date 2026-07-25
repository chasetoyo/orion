import 'dart:async';

import 'package:raceline/services/api/models/api_session.dart';
import 'package:raceline/services/database/session_store.dart';
import 'package:raceline/services/database/stored_session.dart';

/// An in-memory [SessionStore], for widget tests — same reasoning as
/// [FakeTrackStore]: the point of the interface is that the UI never knows
/// which engine is behind it.
class FakeSessionStore implements SessionStore {
  FakeSessionStore([List<StoredSession> initial = const <StoredSession>[]])
    : _sessions = List<StoredSession>.of(initial) {
    _controller.add(_sessions);
  }

  final List<StoredSession> _sessions;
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
  Future<void> clear() async {
    _sessions.clear();
    _controller.add(_sessions);
  }

  @override
  Future<void> upsertSessions(List<ApiSession> sessions) async {}

  @override
  Future<void> replaceAll(List<ApiSession> sessions) async {}

  @override
  Future<void> upsertSummary(String sessionId, ApiSessionSummary summary) async {}

  @override
  Future<void> upsertLaps(String sessionId, List<ApiLap> laps) async {}

  @override
  Future<void> upsertSamples(
    String sessionId,
    int lapNumber,
    List<ApiTelemetrySample> samples,
  ) async {}

  @override
  Future<List<StoredLap>> lapsFor(String sessionId) async => const <StoredLap>[];

  @override
  Future<List<StoredSample>> samplesFor(String sessionId, int lapNumber) async =>
      const <StoredSample>[];

  @override
  Future<Set<String>> sessionIdsMissingSummary() async => const <String>{};
}

/// Builds a [StoredSession] without going through the API models.
StoredSession storedSession({
  required String id,
  String? trackName = 'Summit Point',
  String? configName = 'Club',
  DateTime? startedAt,
  SessionStatus? status = SessionStatus.closed,
  StoredSessionSummary? summary,
}) {
  return StoredSession(
    id: id,
    userId: 'user-1',
    trackName: trackName,
    configName: configName,
    startedAt: startedAt,
    status: status,
    summary: summary,
  );
}
