import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'models/api_track.dart';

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
}

final Provider<TracksApi> tracksApiProvider = Provider<TracksApi>(
  (Ref ref) => TracksApi(ref.watch(httpServiceProvider)),
  name: 'tracksApi',
);
