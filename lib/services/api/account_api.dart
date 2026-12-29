import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'models/api_driver_stats.dart';
import 'models/api_profile.dart';
import 'models/api_user.dart';

/// Typed access to the account endpoints.
///
/// The pattern every future API client follows: take an [HttpService], name the
/// endpoint, hand over a decoder, return a [Result]. No error handling here —
/// the transport already normalized it.
class AccountApi {
  const AccountApi(this._http);

  final HttpService _http;

  /// `GET /api/v1/users/me` — resolves the bearer token to a backend user
  /// record. Call after sign-in to obtain the internal UUID.
  Future<Result<ApiUser>> currentUser() {
    return _http.get<ApiUser>(
      ApiEndpoints.currentUser,
      decode: Decode.object<ApiUser>(ApiUser.fromJson),
    );
  }

  /// `GET /api/v1/profiles/{user_id}`.
  Future<Result<ApiProfile>> profile(String userId) {
    return _http.get<ApiProfile>(
      ApiEndpoints.profileOf(userId),
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `POST /api/v1/profile` — first-run profile creation.
  Future<Result<ApiProfile>> createProfile(ProfileInput input) {
    return _http.post<ApiProfile>(
      ApiEndpoints.profile,
      body: input.toJson(),
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `PUT /api/v1/profile` — partial update; unset fields are left alone.
  Future<Result<ApiProfile>> updateProfile(ProfileInput input) {
    return _http.put<ApiProfile>(
      ApiEndpoints.profile,
      body: input.toJson(),
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `PUT /api/v1/profile/photo` — points the profile at an already-hosted
  /// image. The API takes a URL, never bytes.
  Future<Result<ApiProfile>> updateProfilePhotoUrl(String url) {
    return _http.put<ApiProfile>(
      ApiEndpoints.profilePhoto,
      body: <String, Object?>{'profile_photo_url': url},
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `GET /api/v1/me/stats` — the signed-in driver's all-time totals.
  Future<Result<ApiDriverStats>> driverStats() {
    return _http.get<ApiDriverStats>(
      ApiEndpoints.myStats,
      decode: Decode.object<ApiDriverStats>(ApiDriverStats.fromJson),
    );
  }

  /// `DELETE /api/v1/users/{id}` — soft-deletes the account and cascades.
  Future<VoidResult> deleteAccount(String userId) {
    return _http.delete<void>(
      ApiEndpoints.user(userId),
      decode: Decode.nothing,
    );
  }
}

final Provider<AccountApi> accountApiProvider = Provider<AccountApi>(
  (Ref ref) => AccountApi(ref.watch(httpServiceProvider)),
  name: 'accountApi',
);
