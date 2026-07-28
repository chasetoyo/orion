import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/media/profile_photo_store.dart';

/// The backend record for the signed-in identity.
///
/// Refetches when the signed-in identity changes, so signing out clears it and
/// signing in as someone else reloads. The [AppFailure] is rethrown so the UI
/// can render it through `AsyncValue.error` and describe it with the localized
/// message.
final AutoDisposeFutureProvider<ApiUser> backendUserProvider =
    FutureProvider.autoDispose<ApiUser>((Ref ref) async {
      // `currentUserProvider`, not `authStateProvider`: the latter starts as
      // AsyncLoading and then flips to AsyncData, which would rebuild this and
      // fire a second identical request on every launch. The former reports the
      // service's cached user during that window, so the value is stable and
      // only a genuinely different account refetches.
      final AuthUser? user = ref.watch(currentUserProvider);
      if (user == null) throw const UnauthorizedFailure();

      final AccountApi api = ref.watch(accountApiProvider);
      final Result<ApiUser> result = await api.currentUser();
      return switch (result) {
        Ok<ApiUser>(:final ApiUser value) => value,
        Err<ApiUser>(:final AppFailure failure) => throw failure,
      };
    }, name: 'backendUser');

/// The signed-in user's profile, or **null when they haven't created one**.
///
/// A 404 from `GET /api/v1/profiles/{user_id}` is not an error here — it is the
/// normal state of a brand-new account, and the screen turns it into an
/// invitation to set one up. Every other failure still throws.
final AutoDisposeFutureProvider<ApiProfile?> profileProvider =
    FutureProvider.autoDispose<ApiProfile?>((Ref ref) async {
      final ApiUser user = await ref.watch(backendUserProvider.future);
      final AccountApi api = ref.watch(accountApiProvider);

      final Result<ApiProfile> result = await api.profile(user.id);
      return switch (result) {
        Ok<ApiProfile>(:final ApiProfile value) => value,
        Err<ApiProfile>(failure: NotFoundFailure()) => null,
        Err<ApiProfile>(:final AppFailure failure) => throw failure,
      };
    }, name: 'profile');

/// The locally stored profile photo, if one was chosen on this device.
///
/// Separate from [profileProvider] because the two have different lifetimes:
/// the photo survives on disk while `profile_photo_url` stays empty, since the
/// API has nowhere to upload it to. See [ProfilePhotoStore].
final AutoDisposeFutureProvider<String?> localProfilePhotoProvider =
    FutureProvider.autoDispose<String?>((Ref ref) async {
      final ApiUser user = await ref.watch(backendUserProvider.future);
      final ProfilePhotoStore store = ref.watch(profilePhotoStoreProvider);
      return store.savedPath(userId: user.id);
    }, name: 'localProfilePhoto');
