import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';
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

  /// `POST /api/v1/profile` — first-run profile creation. A username someone
  /// else has comes back as [UsernameTakenFailure].
  Future<Result<ApiProfile>> createProfile(ProfileInput input) async {
    return _usernameChecked(
      await _http.post<ApiProfile>(
        ApiEndpoints.profile,
        body: input.toJson(),
        decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
      ),
    );
  }

  /// `PUT /api/v1/profile` — partial update; unset fields are left alone.
  /// Fails like [createProfile] on a username someone else has.
  Future<Result<ApiProfile>> updateProfile(ProfileInput input) async {
    return _usernameChecked(
      await _http.put<ApiProfile>(
        ApiEndpoints.profile,
        body: input.toJson(),
        decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
      ),
    );
  }

  static Result<ApiProfile> _usernameChecked(Result<ApiProfile> result) {
    if (result case Err<ApiProfile>(
      :final AppFailure failure,
    ) when failure is ServerFailure && failure.statusCode == 409) {
      return Err<ApiProfile>(UsernameTakenFailure(cause: failure));
    }
    return result;
  }

  /// `PUT /api/v1/profile/photo` — uploads the image file itself.
  ///
  /// The server works out the format from the bytes and keeps its own copy,
  /// without the location a phone writes into a photo. Allowed longer than an
  /// ordinary call, because a few hundred kilobytes over a paddock's signal
  /// does not go out in five seconds.
  Future<Result<ApiProfile>> uploadProfilePhoto(Uint8List image) {
    return _http.put<ApiProfile>(
      ApiEndpoints.profilePhoto,
      body: image,
      contentType: 'application/octet-stream',
      timeout: ApiTimeouts.bulk,
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `DELETE /api/v1/profile/photo`.
  Future<Result<ApiProfile>> deleteProfilePhoto() {
    return _http.delete<ApiProfile>(
      ApiEndpoints.profilePhoto,
      decode: Decode.object<ApiProfile>(ApiProfile.fromJson),
    );
  }

  /// `GET /api/v1/profiles/{user_id}/photo` — the image file.
  ///
  /// Addressed by user rather than by `profile_photo_url`, so the bearer token
  /// can only ever go to Perseus, whatever that field holds.
  Future<Result<Uint8List>> profilePhoto(String userId) {
    return _http.getBytes(
      ApiEndpoints.profilePhotoOf(userId),
      timeout: ApiTimeouts.bulk,
    );
  }

  /// `GET /api/v1/me/stats` — the signed-in driver's all-time totals.
  Future<Result<ApiDriverStats>> driverStats() {
    return _http.get<ApiDriverStats>(
      ApiEndpoints.myStats,
      decode: Decode.object<ApiDriverStats>(ApiDriverStats.fromJson),
    );
  }

  /// `DELETE /api/v1/users/{id}` — deletes the account, its data and its
  /// sign-in.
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
