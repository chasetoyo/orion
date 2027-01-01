import 'dart:async';

import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/recording_store.dart';

/// Pure in-memory [RecordingStore], for widget tests.
///
/// `DriftRecordingStore` works fine directly, but its `watchRecordings()` is
/// a real drift `.watch()` query: under `testWidgets`, disposing a widget
/// that's still subscribed to one leaves a `Timer` behind that
/// `flutter_test`'s teardown check trips on, no matter how many extra pumps
/// follow. Every other service gets a hand-written fake for exactly this
/// reason — this one is no different, and `recording_store_test.dart` /
/// `recording_upload_test.dart` already exercise the real implementation
/// outside a widget tree.
class FakeRecordingStore implements RecordingStore {
  final Map<String, RecordedSession> _sessions = <String, RecordedSession>{};
  final Map<String, List<RecordedSample>> _samples =
      <String, List<RecordedSample>>{};

  /// Laps by recording, keyed by lap number so re-opening one replaces it
  /// rather than adding a duplicate, as the primary key does in drift.
  final Map<String, Map<int, RecordedLap>> _laps =
      <String, Map<int, RecordedLap>>{};
  final StreamController<List<RecordedSession>> _recordings =
      StreamController<List<RecordedSession>>.broadcast();

  List<RecordedSession> _snapshot() {
    return _sessions.values.toList()
      ..sort((RecordedSession a, RecordedSession b) {
        return b.startedAt.compareTo(a.startedAt);
      });
  }

  void _emit() => _recordings.add(_snapshot());

  @override
  Future<String> startRecording({
    required String id,
    required String? trackConfigId,
    required SessionType sessionType,
    required DateTime startedAt,
  }) async {
    _sessions[id] = RecordedSession(
      id: id,
      trackConfigId: trackConfigId,
      sessionType: sessionType,
      startedAt: startedAt,
      uploadState: RecordingUploadState.recording,
      createdAt: startedAt,
    );
    _samples[id] = <RecordedSample>[];
    _emit();
    return id;
  }

  @override
  Future<void> appendSamples(
    String recordingId,
    List<RecordedSample> samples,
  ) async {
    _samples.putIfAbsent(recordingId, () => <RecordedSample>[]).addAll(samples);
    _touch(recordingId);
    _emit();
  }

  @override
  Future<void> openLap(
    String recordingId, {
    required int lapNumber,
    required DateTime startedAt,
  }) async {
    final Map<int, RecordedLap> laps = _laps.putIfAbsent(
      recordingId,
      () => <int, RecordedLap>{},
    );
    final RecordedLap? existing = laps[lapNumber];
    laps[lapNumber] = RecordedLap(
      lapNumber: lapNumber,
      startedAt: startedAt,
      endedAt: existing?.endedAt,
      durationMs: existing?.durationMs,
    );
  }

  @override
  Future<void> closeLap(
    String recordingId, {
    required int lapNumber,
    required DateTime endedAt,
    required int durationMs,
  }) async {
    final RecordedLap? existing = _laps[recordingId]?[lapNumber];
    if (existing == null) return;
    _laps[recordingId]![lapNumber] = RecordedLap(
      lapNumber: lapNumber,
      startedAt: existing.startedAt,
      endedAt: endedAt,
      durationMs: durationMs,
    );
  }

  @override
  Future<List<RecordedLap>> lapsFor(String recordingId) async {
    final List<RecordedLap> laps = (_laps[recordingId] ?? <int, RecordedLap>{})
        .values
        .toList();
    return laps
      ..sort((RecordedLap a, RecordedLap b) => a.lapNumber - b.lapNumber);
  }

  @override
  Future<void> finishRecording(String recordingId, DateTime endedAt) async {
    final RecordedSession? existing = _sessions[recordingId];
    if (existing == null) return;
    _sessions[recordingId] = _withCounts(
      RecordedSession(
        id: existing.id,
        trackConfigId: existing.trackConfigId,
        sessionType: existing.sessionType,
        startedAt: existing.startedAt,
        endedAt: endedAt,
        uploadState: RecordingUploadState.pending,
        remoteSessionId: existing.remoteSessionId,
        failureMessage: existing.failureMessage,
        createdAt: existing.createdAt,
      ),
      recordingId,
    );
    _emit();
  }

  @override
  Future<void> setSessionType(String recordingId, SessionType type) async {
    final RecordedSession? existing = _sessions[recordingId];
    if (existing == null) return;
    _sessions[recordingId] = _withCounts(
      RecordedSession(
        id: existing.id,
        trackConfigId: existing.trackConfigId,
        sessionType: type,
        startedAt: existing.startedAt,
        endedAt: existing.endedAt,
        uploadState: existing.uploadState,
        remoteSessionId: existing.remoteSessionId,
        failureMessage: existing.failureMessage,
        createdAt: existing.createdAt,
      ),
      recordingId,
    );
    _emit();
  }

  @override
  Future<void> setUploadState(
    String recordingId,
    RecordingUploadState state, {
    String? remoteSessionId,
    String? failureMessage,
  }) async {
    final RecordedSession? existing = _sessions[recordingId];
    if (existing == null) return;
    _sessions[recordingId] = _withCounts(
      RecordedSession(
        id: existing.id,
        trackConfigId: existing.trackConfigId,
        sessionType: existing.sessionType,
        startedAt: existing.startedAt,
        endedAt: existing.endedAt,
        uploadState: state,
        remoteSessionId: remoteSessionId,
        failureMessage: failureMessage,
        createdAt: existing.createdAt,
      ),
      recordingId,
    );
    _emit();
  }

  @override
  Stream<List<RecordedSession>> watchRecordings() {
    // A broadcast controller alone would only reach listeners that were
    // already subscribed at the moment of `_emit` — real drift `.watch()`
    // queries run fresh on every new listener instead, and a screen that
    // mounts after the store was seeded (the normal case: seed, then pump)
    // needs that same current snapshot rather than nothing until the next
    // mutation.
    return Stream<List<RecordedSession>>.multi((
      MultiStreamController<List<RecordedSession>> controller,
    ) {
      controller.add(_snapshot());
      final StreamSubscription<List<RecordedSession>> subscription = _recordings
          .stream
          .listen(controller.add);
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<RecordedSession?> recordingById(String id) async => _sessions[id];

  @override
  Future<RecordedSession?> nextPendingUpload() async {
    for (final RecordedSession session in _sessions.values) {
      if (session.uploadState == RecordingUploadState.pending) return session;
    }
    return null;
  }

  @override
  Future<List<RecordedSample>> samplesFor(String recordingId) async {
    return List<RecordedSample>.of(
      _samples[recordingId] ?? const <RecordedSample>[],
    );
  }

  @override
  Future<void> deleteRecording(String recordingId) async {
    _sessions.remove(recordingId);
    _samples.remove(recordingId);
    _laps.remove(recordingId);
    _emit();
  }

  @override
  Future<List<RecordedSession>> interruptedRecordings() async {
    return _sessions.values
        .where((RecordedSession session) => session.isInterrupted)
        .toList();
  }

  @override
  Future<List<RecordedSession>> stalledUploads() async {
    return _sessions.values
        .where(
          (RecordedSession session) =>
              session.uploadState == RecordingUploadState.uploading,
        )
        .toList();
  }

  void _touch(String recordingId) {
    final RecordedSession? existing = _sessions[recordingId];
    if (existing == null) return;
    _sessions[recordingId] = _withCounts(existing, recordingId);
  }

  RecordedSession _withCounts(RecordedSession session, String recordingId) {
    final List<RecordedSample> samples =
        _samples[recordingId] ?? const <RecordedSample>[];
    final int lapCount = samples
        .map((RecordedSample s) => s.lapNumber)
        .where((int lap) => lap > 0)
        .toSet()
        .length;
    return RecordedSession(
      id: session.id,
      trackConfigId: session.trackConfigId,
      sessionType: session.sessionType,
      startedAt: session.startedAt,
      endedAt: session.endedAt,
      uploadState: session.uploadState,
      remoteSessionId: session.remoteSessionId,
      failureMessage: session.failureMessage,
      createdAt: session.createdAt,
      sampleCount: samples.length,
      lapCount: lapCount,
    );
  }
}
