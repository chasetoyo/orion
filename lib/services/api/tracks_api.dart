import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
import 'models/api_track.dart';
import 'models/json.dart';
import 'models/track_requests.dart';

/// Typed access to the track catalog.
class TracksApi {
  const TracksApi(this._http);

  /// The server caps `limit` at 100 regardless of what is asked for, so this
  /// is both the request size and the "was that a full page?" yardstick.
  static const int pageSize = 100;

  final HttpService _http;

  /// `GET /api/v1/tracks` — tracks with their configurations embedded.
  ///
  /// [updatedAfter] switches the call to incremental sync. Perseus touches a
  /// track's `updated_at` when one of its configurations changes, so a config
  /// edit brings its parent along.
  ///
  /// Always asks for the catalog without its kart-only tracks: Orion is for
  /// cars. `track_type=car` is not the same question, because it also drops
  /// every track with no primary type, which is every one a driver drew.
  Future<Result<ApiTrackPage>> listTracks({
    DateTime? updatedAfter,
    int limit = pageSize,
    int offset = 0,
  }) {
    return _http.get<ApiTrackPage>(
      ApiEndpoints.tracks,
      query: <String, Object?>{
        'limit': limit,
        'offset': offset,
        'updated_after': updatedAfter?.toUtc().toIso8601String(),
        'exclude_kart_only': true,
      },
      // A hundred tracks with every configuration embedded, and a first sync
      // that walks the whole catalog. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.object<ApiTrackPage>(ApiTrackPage.fromJson),
    );
  }

  /// `GET /api/v1/tracks/ids` — the id of every track [listTracks] would walk
  /// to, whatever has changed. Sends the same filter, or the two would differ
  /// by the tracks it leaves out.
  ///
  /// Tracks are deleted on the strength of this list, so one that is empty or
  /// shorter than it claims is an [Err].
  Future<Result<Set<String>>> trackIds() {
    return _http.get<Set<String>>(
      ApiEndpoints.trackIds,
      query: const <String, Object?>{'exclude_kart_only': true},
      timeout: ApiTimeouts.bulk,
      decode: Decode.object<Set<String>>((Map<String, Object?> json) {
        final Object? raw = json['ids'];
        final Set<String> ids = <String>{
          if (raw is List<Object?>) ...raw.whereType<String>(),
        };
        if (ids.isEmpty || ids.length != json.integerOrNull('count')) {
          throw const FormatException('Incomplete track id list');
        }
        return ids;
      }),
    );
  }

  /// `GET /api/v1/tracks/{trackID}` — one track with its configurations.
  Future<Result<ApiTrackWithConfigs>> track(String trackId) {
    return _http.get<ApiTrackWithConfigs>(
      ApiEndpoints.track(trackId),
      decode: Decode.object<ApiTrackWithConfigs>(ApiTrackWithConfigs.fromJson),
    );
  }

  /// `POST /api/v1/tracks` — 201, body is a bare [ApiTrack].
  Future<Result<ApiTrack>> createTrack(CreateTrackRequest request) {
    return _http.post<ApiTrack>(
      ApiEndpoints.tracks,
      body: request.toJson(),
      decode: Decode.object<ApiTrack>(ApiTrack.fromJson),
    );
  }

  /// `PUT /api/v1/tracks/{trackID}` — 200, body is a bare [ApiTrack].
  ///
  /// 409 `locked` when a session has been timed on any of its layouts — see
  /// [LayoutLockedFailure].
  Future<Result<ApiTrack>> updateTrack(
    String trackId,
    UpdateTrackRequest request,
  ) async {
    return _lockedAware(
      await _http.put<ApiTrack>(
        ApiEndpoints.track(trackId),
        body: request.toJson(),
        decode: Decode.object<ApiTrack>(ApiTrack.fromJson),
      ),
    );
  }

  /// `DELETE /api/v1/tracks/{trackID}` — 204, empty body.
  Future<Result<void>> deleteTrack(String trackId) {
    return _http.delete<void>(
      ApiEndpoints.track(trackId),
      decode: Decode.nothing,
    );
  }

  /// `POST /api/v1/tracks/{trackID}/configs` — 201, body is a bare
  /// [ApiTrackConfig].
  Future<Result<ApiTrackConfig>> createTrackConfig(
    String trackId,
    CreateTrackConfigRequest request,
  ) {
    return _http.post<ApiTrackConfig>(
      ApiEndpoints.trackConfigs(trackId),
      body: request.toJson(),
      decode: Decode.object<ApiTrackConfig>(ApiTrackConfig.fromJson),
    );
  }

  /// `PUT /api/v1/tracks/{trackID}/configs/{configID}` — 200, body is a bare
  /// [ApiTrackConfig].
  ///
  /// 409 `locked` when a session has been timed on the layout, unless the
  /// request carries only `sample_driving_line` and/or `deleted`.
  Future<Result<ApiTrackConfig>> updateTrackConfig(
    String trackId,
    String configId,
    UpdateTrackConfigRequest request,
  ) async {
    return _lockedAware(
      await _http.put<ApiTrackConfig>(
        ApiEndpoints.trackConfig(trackId, configId),
        body: request.toJson(),
        decode: Decode.object<ApiTrackConfig>(ApiTrackConfig.fromJson),
      ),
    );
  }

  /// The body Perseus sends with a 409 from the lock, as opposed to any other
  /// conflict. A contract with `track_handler.go`'s `respondTrackError`.
  static const String lockedMessage = 'locked';

  static Result<T> _lockedAware<T>(Result<T> result) {
    if (result case Err<T>(:final AppFailure failure)
        when failure is ServerFailure &&
            failure.statusCode == 409 &&
            failure.serverMessage == lockedMessage) {
      return Err<T>(LayoutLockedFailure(cause: failure));
    }
    return result;
  }

  /// `DELETE /api/v1/tracks/{trackID}/configs/{configID}` — 204, empty body.
  Future<Result<void>> deleteTrackConfig(String trackId, String configId) {
    return _http.delete<void>(
      ApiEndpoints.trackConfig(trackId, configId),
      decode: Decode.nothing,
    );
  }
}

final Provider<TracksApi> tracksApiProvider = Provider<TracksApi>(
  (Ref ref) => TracksApi(ref.watch(httpServiceProvider)),
  name: 'tracksApi',
);
