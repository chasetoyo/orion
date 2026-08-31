import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
import 'models/api_track.dart';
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
  Future<Result<List<ApiTrackWithConfigs>>> listTracks({
    DateTime? updatedAfter,
    int limit = pageSize,
    int offset = 0,
  }) {
    return _http.get<List<ApiTrackWithConfigs>>(
      ApiEndpoints.tracks,
      query: <String, Object?>{
        'limit': limit,
        'offset': offset,
        'updated_after': updatedAfter?.toUtc().toIso8601String(),
      },
      // A hundred tracks with every configuration embedded, and a first sync
      // that walks the whole catalog. See [ApiTimeouts.bulk].
      timeout: ApiTimeouts.bulk,
      decode: Decode.listAt<ApiTrackWithConfigs>(
        'tracks',
        ApiTrackWithConfigs.fromJson,
      ),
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
  Future<Result<ApiTrack>> updateTrack(
    String trackId,
    UpdateTrackRequest request,
  ) {
    return _http.put<ApiTrack>(
      ApiEndpoints.track(trackId),
      body: request.toJson(),
      decode: Decode.object<ApiTrack>(ApiTrack.fromJson),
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
  Future<Result<ApiTrackConfig>> updateTrackConfig(
    String trackId,
    String configId,
    UpdateTrackConfigRequest request,
  ) {
    return _http.put<ApiTrackConfig>(
      ApiEndpoints.trackConfig(trackId, configId),
      body: request.toJson(),
      decode: Decode.object<ApiTrackConfig>(ApiTrackConfig.fromJson),
    );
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
