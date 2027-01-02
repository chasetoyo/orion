import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
import 'models/api_driver.dart';
import 'models/api_session.dart';
import 'models/api_shared_session.dart';
import 'models/json.dart';
import 'shared_session_id.dart';

/// Other drivers, who follows whom, and who can open a session.
///
/// Every rule about who sees what is the server's. It answers 404 both for what
/// isn't there and for what this driver may not see, so nothing here can tell
/// the two apart, and no screen should claim to.
class SharingApi {
  const SharingApi(this._http);

  final HttpService _http;

  /// The shortest username there can be, and so the shortest worth looking up.
  static const int minSearchLength = 3;

  static const int pageSize = 50;

  /// Public profiles by how the username starts, and a private one only by the
  /// whole of it. The server does both.
  Future<Result<List<ApiDriver>>> search(String username) =>
      _http.get<List<ApiDriver>>(
        ApiEndpoints.drivers,
        query: <String, Object?>{'username': username},
        decode: _drivers,
      );

  Future<Result<ApiDriverProfile>> driver(String driverId) =>
      _http.get<ApiDriverProfile>(
        ApiEndpoints.driver(driverId),
        decode: Decode.object<ApiDriverProfile>(ApiDriverProfile.fromJson),
      );

  /// Addressed by driver and not by [ApiDriver.photoUrl], so the bearer token
  /// can only ever go to Perseus, whatever that field holds.
  Future<Result<Uint8List>> photo(String driverId) => _http.getBytes(
    ApiEndpoints.driverPhoto(driverId),
    timeout: ApiTimeouts.bulk,
  );

  Future<Result<ApiSharedSessionPage>> driverSessions(
    String driverId, {
    int offset = 0,
  }) => _sessions(ApiEndpoints.driverSessions(driverId), offset);

  /// Follows, or asks to. The answer says which.
  Future<Result<ApiDriver>> follow(String driverId) => _http.put<ApiDriver>(
    ApiEndpoints.driverFollow(driverId),
    decode: Decode.object<ApiDriver>(ApiDriver.fromJson),
  );

  /// Also takes back a request.
  Future<Result<ApiDriver>> unfollow(String driverId) =>
      _http.delete<ApiDriver>(
        ApiEndpoints.driverFollow(driverId),
        decode: Decode.object<ApiDriver>(ApiDriver.fromJson),
      );

  Future<VoidResult> block(String driverId) => _http.put<void>(
    ApiEndpoints.driverBlock(driverId),
    decode: Decode.nothing,
  );

  Future<VoidResult> unblock(String driverId) => _http.delete<void>(
    ApiEndpoints.driverBlock(driverId),
    decode: Decode.nothing,
  );

  Future<Result<ApiSocialCounts>> counts() => _http.get<ApiSocialCounts>(
    ApiEndpoints.mySocial,
    decode: Decode.object<ApiSocialCounts>(ApiSocialCounts.fromJson),
  );

  Future<Result<ApiPage<ApiDriver>>> followers({int offset = 0}) =>
      _driverPage(ApiEndpoints.myFollowers, offset);

  /// Includes the drivers still to answer.
  Future<Result<ApiPage<ApiDriver>>> following({int offset = 0}) =>
      _driverPage(ApiEndpoints.myFollowing, offset);

  Future<Result<ApiPage<ApiDriver>>> requests({int offset = 0}) =>
      _driverPage(ApiEndpoints.myFollowRequests, offset);

  Future<Result<ApiPage<ApiDriver>>> blocked() =>
      _driverPage(ApiEndpoints.myBlocks, 0);

  Future<VoidResult> removeFollower(String driverId) => _http.delete<void>(
    ApiEndpoints.myFollower(driverId),
    decode: Decode.nothing,
  );

  Future<Result<ApiDriver>> acceptRequest(String driverId) =>
      _http.put<ApiDriver>(
        ApiEndpoints.myFollowRequest(driverId),
        decode: Decode.object<ApiDriver>(ApiDriver.fromJson),
      );

  Future<VoidResult> declineRequest(String driverId) => _http.delete<void>(
    ApiEndpoints.myFollowRequest(driverId),
    decode: Decode.nothing,
  );

  // The driver's own sessions.

  Future<Result<ApiSession>> setVisibility(
    String sessionId,
    SessionVisibility visibility,
  ) => _http.put<ApiSession>(
    ApiEndpoints.sessionVisibility(sessionId),
    body: <String, Object?>{'visibility': visibility.apiValue},
    decode: Decode.object<ApiSession>(ApiSession.fromJson),
  );

  /// Who a session was shared with by name.
  Future<Result<List<ApiDriver>>> sharedWith(String sessionId) =>
      _http.get<List<ApiDriver>>(
        ApiEndpoints.sessionShares(sessionId),
        decode: _drivers,
      );

  /// This and [unshare] answer with everyone it is now shared with.
  Future<Result<List<ApiDriver>>> share(String sessionId, String driverId) =>
      _http.put<List<ApiDriver>>(
        ApiEndpoints.sessionShare(sessionId, driverId),
        decode: _drivers,
      );

  Future<Result<List<ApiDriver>>> unshare(String sessionId, String driverId) =>
      _http.delete<List<ApiDriver>>(
        ApiEndpoints.sessionShare(sessionId, driverId),
        decode: _drivers,
      );

  // Other drivers' sessions.

  /// Sessions by the drivers followed and those shared by name, newest first.
  Future<Result<ApiSharedSessionPage>> feed({int offset = 0}) =>
      _sessions(ApiEndpoints.sharedSessions, offset);

  Future<Result<ApiSharedSessionPage>> sharedSession(String sessionId) =>
      _http.get<ApiSharedSessionPage>(
        ApiEndpoints.sharedSession(SharedSessionId.remote(sessionId)),
        decode: Decode.object<ApiSharedSessionPage>(
          ApiSharedSessionPage.fromSingle,
        ),
      );

  /// Takes a session shared by name off this driver's list.
  Future<VoidResult> leave(String sessionId) => _http.delete<void>(
    ApiEndpoints.sharedSession(SharedSessionId.remote(sessionId)),
    decode: Decode.nothing,
  );

  static final ResponseDecoder<List<ApiDriver>> _drivers =
      Decode.listAt<ApiDriver>('drivers', ApiDriver.fromJson);

  Future<Result<ApiPage<ApiDriver>>> _driverPage(String path, int offset) =>
      _http.get<ApiPage<ApiDriver>>(
        path,
        query: <String, Object?>{'limit': pageSize, 'offset': offset},
        decode: Decode.object<ApiPage<ApiDriver>>(
          (Map<String, Object?> json) => (
            items: json.objectList('drivers', ApiDriver.fromJson),
            total: json.integerOrNull('total_count') ?? 0,
          ),
        ),
      );

  Future<Result<ApiSharedSessionPage>> _sessions(String path, int offset) =>
      _http.get<ApiSharedSessionPage>(
        path,
        query: <String, Object?>{'limit': pageSize, 'offset': offset},
        decode: Decode.object<ApiSharedSessionPage>(
          ApiSharedSessionPage.fromJson,
        ),
      );
}

final Provider<SharingApi> sharingApiProvider = Provider<SharingApi>(
  (Ref ref) => SharingApi(ref.watch(httpServiceProvider)),
  name: 'sharingApi',
);
