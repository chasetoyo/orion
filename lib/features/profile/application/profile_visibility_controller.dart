import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_profile.dart';
import '../../sharing/application/social_counts.dart';
import 'profile_providers.dart';

/// A change to who can see the profile, on its way to the server.
@immutable
class ProfileVisibilityState {
  const ProfileVisibilityState({this.choosing, this.failure});

  final ProfileVisibility? choosing;
  final AppFailure? failure;
}

/// Makes this driver's profile public or private.
class ProfileVisibilityController
    extends AutoDisposeNotifier<ProfileVisibilityState> {
  @override
  ProfileVisibilityState build() => const ProfileVisibilityState();

  Future<void> set(ProfileVisibility visibility) async {
    if (state.choosing != null) return;
    // Held to the end, so leaving the screen doesn't lose the answer.
    final KeepAliveLink link = ref.keepAlive();
    state = ProfileVisibilityState(choosing: visibility);
    try {
      final Result<ApiProfile> result = await ref
          .read(accountApiProvider)
          .updateProfile(ProfileInput(visibility: visibility));
      switch (result) {
        case Ok<ApiProfile>(:final ApiProfile value):
          await ref.read(profileProvider.notifier).adopt(value);
          // Going public accepts whoever was waiting.
          ref.invalidate(socialCountsProvider);
          state = const ProfileVisibilityState();
        case Err<ApiProfile>(:final AppFailure failure):
          state = ProfileVisibilityState(failure: failure);
      }
    } finally {
      link.close();
    }
  }
}

final AutoDisposeNotifierProvider<
  ProfileVisibilityController,
  ProfileVisibilityState
>
profileVisibilityProvider =
    NotifierProvider.autoDispose<
      ProfileVisibilityController,
      ProfileVisibilityState
    >(ProfileVisibilityController.new, name: 'profileVisibility');
