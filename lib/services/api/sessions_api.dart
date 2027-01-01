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
import 'models/import_result.dart';
import 'models/json.dart';
import 'models/session_analysis.dart';

/// Handed the decoded JSON of an answer that parsed, for a caller that saves
/// it.
typedef BodySink = void Function(Object? body);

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
  /// **The endpoint's `updated_after` delta is deliberately not offered.** It
  /// can only add or change rows — every response hard-filters `deleted =
  /// false` — so a client syncing incrementally cannot see a deletion at all.
  /// `SessionSyncController` lists the catalog in full for exactly that reason.
  Future<Result<ApiSessionPage>> listSessions({
    int limit = pageSize,
    int offset = 0,
  }) {
    return _http.get<ApiSessionPage>(
      ApiEndpoints.sessions,
      query: <String, Object?>{'limit': limit, 'offset': offset},
      // A hundred sessions per page, and a full rebuild walks every one of
      // them. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.object<ApiSessionPage>(ApiSessionPage.fromJson),
    );
  }

  /// `GET /api/v1/sessions/changes` — what changed since [since].
  ///
  /// [since] is the `server_time` of the previous response, handed back as it
  /// came. Null asks for a delta the server cannot give, which is how a device
  /// with nothing stored learns it must rebuild and gets the time to resume
  /// from.
  ///
  /// A walk may take several pages: while a response carries a `next_cursor`,
  /// ask again with the same [since] and that [cursor].
  Future<Result<ApiSessionChanges>> sessionChanges({
    DateTime? since,
    String? cursor,
  }) {
    return _http.get<ApiSessionChanges>(
      ApiEndpoints.sessionChanges,
      query: <String, Object?>{
        'since': since?.toUtc().toIso8601String(),
        'cursor': cursor,
      },
      decode: Decode.object<ApiSessionChanges>(ApiSessionChanges.fromJson),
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
  /// A `202` is a *state*, not a failure — the server is computing the summary
  /// and it will arrive — so it comes back as `Ok(null)`, which is the one
  /// outcome worth asking about again shortly.
  ///
  /// **A `404` is not folded into that.** It used to be, on the reasoning that
  /// the id came from our own list so "not found" could only mean "not yet
  /// closed". Soft deletion breaks that: a session deleted here or on another
  /// device answers 404 on this route for good, and dressed up as "still
  /// computing" it bought a poll that could never succeed. It stays an [Err]
  /// and the caller decides what it means — see `SessionSummaryFetchController`,
  /// which reads the stored session's status to tell an open session from a
  /// gone one, and retries neither.
  Future<Result<ApiSessionSummary?>> summary(String sessionId) {
    return _http.get<ApiSessionSummary?>(
      ApiEndpoints.sessionSummary(sessionId),
      decode: _decodeSummary,
    );
  }

  /// `POST /api/v1/sessions/{id}/summary/retry`: scores a session again after
  /// the server gave up on it. Harmless on any other session.
  Future<Result<void>> retrySummary(String sessionId) {
    return _http.post<void>(
      ApiEndpoints.sessionSummaryRetry(sessionId),
      decode: Decode.nothing,
    );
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
  ///
  /// **Sent gzipped, then once more as plain JSON if that is refused.** A
  /// Perseus from before it took gzip cannot read the body and answers 400,
  /// the same as for a bad payload. Without the second try, an app released
  /// ahead of the server would park every drive as failed.
  Future<Result<ApiSession>> backfill(
    BackfillRequest request, {
    SendProgress? onSendProgress,
  }) async {
    final Map<String, Object?> body = request.toJson();
    Future<Result<ApiSession>> send({required bool gzipBody}) =>
        _http.post<ApiSession>(
          ApiEndpoints.sessionBackfill,
          body: body,
          timeout: backfillTimeout,
          onSendProgress: onSendProgress,
          gzipBody: gzipBody,
          decode: Decode.object<ApiSession>(ApiSession.fromJson),
        );

    final Result<ApiSession> result = await send(gzipBody: true);
    return switch (result) {
      Err<ApiSession>(failure: ServerFailure(statusCode: 400 || 415)) => send(
        gzipBody: false,
      ),
      _ => result,
    };
  }

  /// The largest file the server takes, `ImportMaxBodyBytes`.
  static const int maxImportBytes = 64 * 1024 * 1024;

  /// `POST /api/v1/sessions/import` — a logger's file as the raw body.
  ///
  /// RaceRender CSV or VBO; the server tells them apart. [fileName] matters
  /// because some files are dated only by their name.
  ///
  /// Uploading the same file twice returns the first session with
  /// `alreadyImported`. [dryRun] writes nothing and reports what would happen.
  /// The summary is computed in the background, so poll for it afterwards.
  Future<Result<ImportResult>> importFile(
    Uint8List bytes, {
    required String fileName,
    String? trackConfigId,
    String? vehicleId,
    String? trackName,
    String? layoutName,
    SessionType? sessionType,
    bool dryRun = false,
  }) async {
    final Result<ImportResult> result = await _http.post<ImportResult>(
      ApiEndpoints.sessionImport,
      body: bytes,
      contentType: 'application/octet-stream',
      query: <String, Object?>{
        'filename': fileName,
        'track_config_id': ?trackConfigId,
        'vehicle_id': ?vehicleId,
        'track_name': ?trackName,
        'layout_name': ?layoutName,
        'session_type': ?sessionType?.apiValue,
        if (dryRun) 'dry_run': true,
      },
      timeout: backfillTimeout,
      decode: Decode.object<ImportResult>(ImportResult.fromJson),
    );
    return switch (result) {
      Err<ImportResult>(
        failure: ServerFailure(:final int statusCode) && final AppFailure cause,
      )
          when statusCode == 400 || statusCode == 413 =>
        Err<ImportResult>(
          SessionImportFailure(
            statusCode == 413
                ? SessionImportFailureReason.tooLarge
                : SessionImportFailureReason.unreadable,
            cause: cause,
          ),
        ),
      _ => result,
    };
  }

  /// `GET /api/v1/sessions/{id}/laps` — a bare JSON array, unpaginated.
  Future<Result<List<ApiLap>>> laps(String sessionId, {BodySink? onBody}) {
    return _http.get<List<ApiLap>>(
      ApiEndpoints.sessionLaps(sessionId),
      timeout: ApiTimeouts.bulk,
      decode: _tee(Decode.list<ApiLap>(ApiLap.fromJson), onBody),
    );
  }

  /// The whole session's telemetry in one compact answer, thinned to about ten
  /// samples a second: one array per field, as `SampleColumnsResponse`.
  ///
  /// What the app plays back and keeps. [allSamples] stays for the export,
  /// which wants every sample as recorded.
  Future<Result<Map<String, Object?>>> telemetry(
    String sessionId, {
    BodySink? onBody,
  }) {
    return _http.get<Map<String, Object?>>(
      ApiEndpoints.sessionSamples(sessionId),
      query: const <String, Object?>{'format': 'columns', 'hz': 10},
      timeout: ApiTimeouts.bulk,
      decode: _tee(
        Decode.object<Map<String, Object?>>((Map<String, Object?> json) {
          // A Perseus from before the format answers with a page of rows.
          if (json['elapsed_s'] is! List<Object?>) {
            throw const FormatException('Expected telemetry as columns');
          }
          return json;
        }),
        onBody,
      ),
    );
  }

  static ResponseDecoder<T> _tee<T>(
    ResponseDecoder<T> decode,
    BodySink? onBody,
  ) => (Object? body) {
    final T value = decode(body);
    onBody?.call(body);
    return value;
  };

  /// `GET /api/v1/sessions/{id}/samples`.
  ///
  /// Every sample as recorded, a page at a time, for the export. Screens read
  /// [telemetry]. [lap] narrows it to one lap.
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
  /// Pass [lap] to walk one lap: a lap sampled fast enough runs past a single
  /// page, and a trace cut short mid-lap reads as a broken lap.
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
    int? lap,
    void Function(int fetched)? onProgress,
  }) async {
    final List<ApiTelemetrySample> collected = <ApiTelemetrySample>[];

    while (collected.length < maxExportSamples) {
      final Result<List<ApiTelemetrySample>> page = await samples(
        sessionId,
        lap: lap,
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
  Future<Result<ApiSessionOpportunities>> opportunities(
    String sessionId, {
    BodySink? onBody,
  }) {
    return _analysis<ApiSessionOpportunities>(
      ApiEndpoints.sessionOpportunities(sessionId),
      Decode.object<ApiSessionOpportunities>(ApiSessionOpportunities.fromJson),
      onBody: onBody,
    );
  }

  /// `GET /api/v1/sessions/{id}/segments` — the lap × segment matrix.
  Future<Result<ApiSessionSegments>> segments(
    String sessionId, {
    BodySink? onBody,
  }) {
    return _analysis<ApiSessionSegments>(
      ApiEndpoints.sessionSegments(sessionId),
      Decode.object<ApiSessionSegments>(ApiSessionSegments.fromJson),
      onBody: onBody,
    );
  }

  /// `GET /api/v1/sessions/{id}/corners` — the lap × corner matrix and the
  /// per-corner ranking, ordered by speed left on the table.
  Future<Result<ApiSessionCorners>> corners(
    String sessionId, {
    BodySink? onBody,
  }) {
    return _analysis<ApiSessionCorners>(
      ApiEndpoints.sessionCorners(sessionId),
      Decode.object<ApiSessionCorners>(ApiSessionCorners.fromJson),
      onBody: onBody,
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
    BodySink? onBody,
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
      onBody: onBody,
      query: <String, Object?>{
        'lap': lap,
        'reference': referenceLap?.toString() ?? reference?.apiValue,
        'points': points,
      },
    );
  }

  /// `GET /api/v1/sessions/{id}/analysis/gg` — the friction circle.
  Future<Result<ApiSessionGg>> gg(String sessionId, {BodySink? onBody}) {
    return _analysis<ApiSessionGg>(
      ApiEndpoints.sessionGg(sessionId),
      Decode.object<ApiSessionGg>(ApiSessionGg.fromJson),
      onBody: onBody,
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
    BodySink? onBody,
  }) {
    return _analysis<ApiSessionTrace>(
      ApiEndpoints.sessionTrace(sessionId),
      Decode.object<ApiSessionTrace>(ApiSessionTrace.fromJson),
      onBody: onBody,
      query: <String, Object?>{
        'channel': channel.apiValue,
        'lap': lap,
        'points': points,
      },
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
    BodySink? onBody,
  }) {
    return _analysis<ApiProgress>(
      ApiEndpoints.myProgress,
      Decode.object<ApiProgress>(ApiProgress.fromJson),
      onBody: onBody,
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
    BodySink? onBody,
  }) async {
    final Result<T> result = await _http.get<T>(
      path,
      query: query,
      timeout: ApiTimeouts.bulk,
      decode: _tee(decode, onBody),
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

/// One page of `GET /api/v1/sessions`.
///
/// The response also carries a `synced_through` watermark, which nothing here
/// reads: it exists to be sent back as `updated_after`, and this client never
/// sends one. See [SessionsApi.listSessions].
@immutable
class ApiSessionPage {
  const ApiSessionPage({required this.sessions, this.totalCount});

  factory ApiSessionPage.fromJson(Map<String, Object?> json) {
    return ApiSessionPage(
      sessions: json.objectList('sessions', ApiSession.fromJson),
      totalCount: json.integerOrNull('total_count'),
    );
  }

  final List<ApiSession> sessions;

  /// How many live sessions the account had when this page was read. A walk
  /// by offset compares it with what it collected to notice that rows moved
  /// underneath it.
  final int? totalCount;
}

final Provider<SessionsApi> sessionsApiProvider = Provider<SessionsApi>(
  (Ref ref) => SessionsApi(ref.watch(httpServiceProvider)),
  name: 'sessionsApi',
);
