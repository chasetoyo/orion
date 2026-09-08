import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
import 'models/api_session.dart';
import 'models/backfill_request.dart';
import 'models/driver_history.dart';
import 'models/json.dart';
import 'models/session_analysis.dart';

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
  /// Each session arrives with the card projection embedded, so a list screen
  /// renders from this one call rather than one `/summary` per row.
  ///
  /// [updatedAfter] switches the call to incremental sync, and changes the
  /// ordering server-side from `started_at DESC` to `updated_at ASC` so page
  /// boundaries line up with the watermark it returns. It covers analysis as
  /// well as edits: a summary write touches its session's `updated_at` in the
  /// same transaction, so a re-scored session appears in the delta.
  Future<Result<ApiSessionPage>> listSessions({
    DateTime? updatedAfter,
    int limit = pageSize,
    int offset = 0,
  }) {
    return _http.get<ApiSessionPage>(
      ApiEndpoints.sessions,
      query: <String, Object?>{
        'limit': limit,
        'offset': offset,
        'updated_after': updatedAfter?.toUtc().toIso8601String(),
      },
      // A hundred sessions per page, and a full rebuild walks every one of
      // them. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.object<ApiSessionPage>(ApiSessionPage.fromJson),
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

  /// `GET /api/v1/sessions/{id}/opportunities` — where the time is.
  ///
  /// Never fails on an empty track: a configuration with no segment geometry
  /// answers `200` with an empty list and no source, which is *"not available
  /// at this track"* and is modelled as a successful, empty
  /// [ApiSessionOpportunities] rather than as an error.
  Future<Result<ApiSessionOpportunities>> opportunities(String sessionId) {
    return _analysis<ApiSessionOpportunities>(
      ApiEndpoints.sessionOpportunities(sessionId),
      Decode.object<ApiSessionOpportunities>(ApiSessionOpportunities.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/segments` — the lap × segment matrix.
  Future<Result<ApiSessionSegments>> segments(String sessionId) {
    return _analysis<ApiSessionSegments>(
      ApiEndpoints.sessionSegments(sessionId),
      Decode.object<ApiSessionSegments>(ApiSessionSegments.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/corners` — the lap × corner matrix and the
  /// per-corner ranking, ordered by speed left on the table.
  Future<Result<ApiSessionCorners>> corners(String sessionId) {
    return _analysis<ApiSessionCorners>(
      ApiEndpoints.sessionCorners(sessionId),
      Decode.object<ApiSessionCorners>(ApiSessionCorners.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/delta` — one lap against a reference, on a
  /// shared distance grid.
  ///
  /// **The defaults are load-bearing and are left to the server.** Omitting
  /// [lap] asks for the session's last clean lap — the driving that just
  /// happened — and omitting [reference] gets `session_best`. Sending the best
  /// lap explicitly alongside the default reference would compare a lap
  /// against itself and draw a flat line, which is why nothing here fills in a
  /// lap number the caller didn't ask for.
  ///
  /// [referenceLap] names a lap outright, and is mutually exclusive with
  /// [reference]: when it is set the `reference` parameter carries the lap
  /// number, which is the wire form Perseus expects.
  Future<Result<ApiSessionDelta>> delta(
    String sessionId, {
    int? lap,
    DeltaSource? reference,
    int? referenceLap,
    int? points,
  }) {
    assert(
      reference == null || referenceLap == null,
      'reference and referenceLap both name the other side of the comparison',
    );
    assert(
      referenceLap == null || lap == null || referenceLap != lap,
      'a lap compared against itself draws a flat line',
    );

    return _analysis<ApiSessionDelta>(
      ApiEndpoints.sessionDelta(sessionId),
      Decode.object<ApiSessionDelta>(ApiSessionDelta.fromJson),
      query: <String, Object?>{
        'lap': lap,
        'reference': referenceLap?.toString() ?? reference?.apiValue,
        'points': points,
      },
    );
  }

  /// `GET /api/v1/sessions/{id}/analysis/gg` — the friction circle.
  Future<Result<ApiSessionGg>> gg(String sessionId) {
    return _analysis<ApiSessionGg>(
      ApiEndpoints.sessionGg(sessionId),
      Decode.object<ApiSessionGg>(ApiSessionGg.fromJson),
    );
  }

  /// `GET /api/v1/sessions/{id}/analysis/trace` — a downsampled GPS trace
  /// coloured by one channel.
  ///
  /// Omitting [lap] traces the whole session, which is the endpoint's own
  /// default and the right one for a session-level heatmap.
  Future<Result<ApiSessionTrace>> trace(
    String sessionId, {
    TraceChannel channel = TraceChannel.speed,
    int? lap,
    int? points,
  }) {
    return _analysis<ApiSessionTrace>(
      ApiEndpoints.sessionTrace(sessionId),
      Decode.object<ApiSessionTrace>(ApiSessionTrace.fromJson),
      query: <String, Object?>{
        'channel': channel.apiValue,
        'lap': lap,
        'points': points,
      },
    );
  }

  /// `GET /api/v1/me/bests` — the driver's whole shelf, newest first.
  Future<Result<List<ApiPersonalBest>>> personalBests() {
    return _http.get<List<ApiPersonalBest>>(
      ApiEndpoints.myBests,
      timeout: ApiTimeouts.bulk,
      decode: Decode.listAt<ApiPersonalBest>('bests', ApiPersonalBest.fromJson),
    );
  }

  /// `GET /api/v1/me/progress` — one point per session at a configuration.
  ///
  /// [vehicleId] is optional and **omitting it is a different query from
  /// sending it empty**: absent means every vehicle, empty means the sessions
  /// recorded without one. Nothing here ever sends an empty string by
  /// accident, so a null argument omits the parameter entirely.
  Future<Result<ApiProgress>> progress({
    required String trackConfigId,
    String? vehicleId,
  }) {
    return _analysis<ApiProgress>(
      ApiEndpoints.myProgress,
      Decode.object<ApiProgress>(ApiProgress.fromJson),
      query: <String, Object?>{
        'track_config_id': trackConfigId,
        'vehicle_id': vehicleId,
      },
    );
  }

  /// Runs an analysis request and maps its refusals onto [AnalysisFailure].
  ///
  /// The four outcomes a screen has to tell apart are a 400 (the comparison
  /// cannot be made), a 404 (no clean lap to make it with), a 501 (the server
  /// has the route but not the machinery) and everything else, which stays a
  /// transport failure and reads as one. Perseus flattens *every* bad-request
  /// cause on these routes to one opaque body, so the 400 arrives here as
  /// [AnalysisFailureReason.invalidComparison] and only a caller that knows
  /// the configuration's geometry can sharpen it to `noRacingLine` — see
  /// `SessionDeltaController`, which checks the driving line locally and never
  /// makes the request at all when there isn't one.
  Future<Result<T>> _analysis<T>(
    String path,
    ResponseDecoder<T> decode, {
    Map<String, Object?>? query,
  }) async {
    final Result<T> result = await _http.get<T>(
      path,
      query: query,
      timeout: ApiTimeouts.bulk,
      decode: decode,
    );

    return switch (result) {
      Ok<T>() => result,
      Err<T>(:final AppFailure failure) => Err<T>(_asAnalysisFailure(failure)),
    };
  }

  static AppFailure _asAnalysisFailure(AppFailure failure) => switch (failure) {
    NotFoundFailure() => AnalysisFailure(
      AnalysisFailureReason.noCleanLaps,
      cause: failure,
    ),
    ServerFailure(statusCode: 400) => AnalysisFailure(
      AnalysisFailureReason.invalidComparison,
      cause: failure,
    ),
    ServerFailure(statusCode: 501) => AnalysisFailure(
      AnalysisFailureReason.notAvailable,
      cause: failure,
    ),
    // A 500, a dropped socket or a timeout is a failure of the request, not a
    // statement about the session. Left alone so it reads as one.
    _ => failure,
  };

  /// A `202` body has none of a real summary's fields — checking for one of
  /// its own is cheaper and more explicit than parsing it as a summary and
  /// catching the failure.
  ///
  /// Two keys are checked because the body carries two vocabularies now.
  /// `summary_status` is the real one; `status: computing` is kept on the wire
  /// for compatibility and **says "computing" even when analysis has failed**,
  /// which is why nothing branches on it to decide what to tell a driver. Here
  /// the question is only *is this a summary*, and for that either key answers
  /// — but the newer one is asked first, so a future Perseus that drops the
  /// compatibility field needs no change.
  static ApiSessionSummary? _decodeSummary(Object? body) {
    if (body is Map<Object?, Object?> &&
        (body.containsKey('summary_status') || body['status'] == 'computing')) {
      return null;
    }
    return Decode.object<ApiSessionSummary>(ApiSessionSummary.fromJson)(body);
  }
}

/// One page of `GET /api/v1/sessions`, and the watermark to sync from next.
@immutable
class ApiSessionPage {
  const ApiSessionPage({required this.sessions, this.syncedThrough});

  factory ApiSessionPage.fromJson(Map<String, Object?> json) {
    return ApiSessionPage(
      sessions: json.objectList('sessions', ApiSession.fromJson),
      syncedThrough: json.dateTimeOrNull('synced_through'),
    );
  }

  final List<ApiSession> sessions;

  /// Where this response leaves the sync, to be sent back as `updated_after`.
  /// Null unless the request carried one — a full listing has no watermark to
  /// offer, since it made no claim about a starting point.
  ///
  /// **This is the only acceptable source of the next `updated_after`.**
  /// Perseus builds it from the rows it actually returned, less a two-second
  /// overlap, because `updated_at` is assigned at transaction start: a write
  /// that commits after this read can carry a timestamp before the newest row
  /// in it, and a watermark taken from the device clock or from the newest
  /// `updated_at` seen would step straight over that write and lose it for
  /// good. The overlap's price is that each sync re-delivers a row or two
  /// already held, which an upsert by id absorbs without noticing.
  final DateTime? syncedThrough;
}

final Provider<SessionsApi> sessionsApiProvider = Provider<SessionsApi>(
  (Ref ref) => SessionsApi(ref.watch(httpServiceProvider)),
  name: 'sessionsApi',
);
