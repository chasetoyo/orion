import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
import 'models/api_session.dart';
import 'models/backfill_request.dart';

/// Typed access to recorded sessions, laps and telemetry.
class SessionsApi {
  const SessionsApi(this._http);

  /// The server caps `limit` at 100 for sessions, same as tracks.
  static const int pageSize = 100;

  /// Samples are capped harder — 1000 per page — because a session can carry
  /// tens of thousands of them at ~10 Hz.
  static const int samplePageSize = 1000;

  /// Ceiling on [allSamples], as a guard rather than an expectation.
  ///
  /// A two-hour session at 25 Hz is around 180 000 samples, so this leaves
  /// generous headroom for a RaceBox; it exists only so a session that is
  /// somehow far larger fails a bounded fetch instead of paging until the app
  /// runs out of memory.
  static const int maxExportSamples = 500000;

  final HttpService _http;

  /// `GET /api/v1/sessions`.
  ///
  /// Unlike tracks, there is no `updated_after` here — Perseus doesn't expose
  /// one for sessions — so every sync pages the full list.
  Future<Result<List<ApiSession>>> listSessions({
    int limit = pageSize,
    int offset = 0,
  }) {
    return _http.get<List<ApiSession>>(
      ApiEndpoints.sessions,
      query: <String, Object?>{'limit': limit, 'offset': offset},
      // A hundred sessions per page, and every sync pages the whole list
      // because there is no `updated_after` here. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.listAt<ApiSession>('sessions', ApiSession.fromJson),
    );
  }

  /// `DELETE /api/v1/sessions/{id}` — 204, empty body.
  ///
  /// Perseus cascades the laps, samples and summary, so nothing else has to be
  /// cleaned up server-side.
  Future<Result<void>> deleteSession(String sessionId) {
    return _http.delete<void>(
      ApiEndpoints.session(sessionId),
      decode: Decode.nothing,
    );
  }

  /// `GET /api/v1/sessions/{id}/summary`.
  ///
  /// A summary that isn't ready is a *state*, not a failure, so both a `202`
  /// ("computing") and the "not yet closed" `404` come back as `Ok(null)`
  /// rather than an [Err] — a caller checking `result.valueOrNull == null`
  /// can't tell those two apart, and by the time this is called the session id
  /// came from our own list, so a genuine "not found" 404 is functionally the
  /// same outcome: nothing to show yet.
  Future<Result<ApiSessionSummary?>> summary(String sessionId) async {
    final Result<ApiSessionSummary?> result = await _http
        .get<ApiSessionSummary?>(
          ApiEndpoints.sessionSummary(sessionId),
          decode: _decodeSummary,
        );
    return switch (result) {
      Ok<ApiSessionSummary?>() => result,
      Err<ApiSessionSummary?>(:final AppFailure failure) =>
        failure is NotFoundFailure
            ? const Ok<ApiSessionSummary?>(null)
            : result,
    };
  }

  /// How long to allow a backfill upload.
  ///
  /// Generous because the request still carries every sample of a session — a
  /// twenty-minute run at 10 Hz is around twelve thousand rows, and the server
  /// inserts them all before responding. It no longer waits on scoring, which
  /// happens in the background, so this is more headroom than it needs; the
  /// cost of being wrong is a session parked for one retry, so it stays.
  static const Duration backfillTimeout = Duration(minutes: 5);

  /// `POST /api/v1/sessions/backfill` — uploads a session recorded offline.
  ///
  /// Returns the created session. A `201` means a new `historical` session; a
  /// `200` means the samples were appended to an existing overlapping session
  /// the server already knew about, which both come back the same way here.
  ///
  /// **Idempotent, given a [BackfillRequest.uploadId].** The server keys that
  /// id per user, so a repeat after a timeout returns the session it already
  /// created rather than recording the drive twice — which is what makes an
  /// automatic retry safe. Without one it falls back to matching overlapping
  /// time ranges, and that check cannot see `historical` sessions.
  ///
  /// The returned session usually has **no summary yet**: scoring runs in the
  /// background. `SessionSyncController` fills it in on a later sync.
  Future<Result<ApiSession>> backfill(BackfillRequest request) {
    return _http.post<ApiSession>(
      ApiEndpoints.sessionBackfill,
      body: request.toJson(),
      timeout: backfillTimeout,
      decode: Decode.object<ApiSession>(ApiSession.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/laps` — a bare JSON array, unpaginated.
  Future<Result<List<ApiLap>>> laps(String sessionId) {
    return _http.get<List<ApiLap>>(
      ApiEndpoints.sessionLaps(sessionId),
      timeout: ApiTimeouts.bulk,
      decode: Decode.list<ApiLap>(ApiLap.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/samples`.
  ///
  /// [lap] scopes the fetch to one lap's samples via `?lap=N` — the normal
  /// case, since nothing should ever pull a whole session's samples eagerly.
  Future<Result<List<ApiTelemetrySample>>> samples(
    String sessionId, {
    int? lap,
    int limit = samplePageSize,
    int offset = 0,
  }) {
    return _http.get<List<ApiTelemetrySample>>(
      ApiEndpoints.sessionSamples(sessionId),
      query: <String, Object?>{'lap': lap, 'limit': limit, 'offset': offset},
      // A thousand telemetry rows a page, and an export walks every page of
      // them. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.listAt<ApiTelemetrySample>(
        'samples',
        ApiTelemetrySample.fromJson,
      ),
    );
  }

  /// Every sample in a session, walked page by page.
  ///
  /// The deliberate exception to [samples]' rule that nothing pulls a whole
  /// session eagerly: an export has to, because a data file with a gap in the
  /// middle is worse than no file. Bounded by [maxExportSamples] so a runaway
  /// session cannot exhaust memory mid-fetch.
  ///
  /// Stops when a page comes back short, which is the only signal the endpoint
  /// gives that the last page has been reached — the same technique
  /// `TrackSyncController` uses for the track catalog.
  Future<Result<List<ApiTelemetrySample>>> allSamples(
    String sessionId, {
    void Function(int fetched)? onProgress,
  }) async {
    final List<ApiTelemetrySample> collected = <ApiTelemetrySample>[];

    while (collected.length < maxExportSamples) {
      final Result<List<ApiTelemetrySample>> page = await samples(
        sessionId,
        offset: collected.length,
      );

      switch (page) {
        case Err<List<ApiTelemetrySample>>(:final AppFailure failure):
          // A partial export is a broken export, so one bad page fails the
          // whole fetch rather than returning what it managed to collect.
          return Err<List<ApiTelemetrySample>>(failure);

        case Ok<List<ApiTelemetrySample>>(
          :final List<ApiTelemetrySample> value,
        ):
          collected.addAll(value);
          onProgress?.call(collected.length);
          if (value.length < samplePageSize) {
            return Ok<List<ApiTelemetrySample>>(collected);
          }
      }
    }

    return Ok<List<ApiTelemetrySample>>(collected);
  }

  /// A `202` body is `{"status": "computing"}`, which has none of a real
  /// summary's fields — checking for that key is cheaper and more explicit
  /// than trying to parse it as a summary and catching the failure.
  static ApiSessionSummary? _decodeSummary(Object? body) {
    if (body is Map && body['status'] == 'computing') return null;
    return Decode.object<ApiSessionSummary>(ApiSessionSummary.fromJson)(body);
  }
}

final Provider<SessionsApi> sessionsApiProvider = Provider<SessionsApi>(
  (Ref ref) => SessionsApi(ref.watch(httpServiceProvider)),
  name: 'sessionsApi',
);
