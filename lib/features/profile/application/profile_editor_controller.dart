import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/measurements.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/media/photo_picker.dart';
import '../../../services/media/profile_photo_store.dart';
import 'gender.dart';
import 'profile_providers.dart';

/// The non-text fields of the editor, plus submission state.
///
/// Username and the two name fields live in `TextEditingController`s on the
/// screen, matching the auth forms; everything set through a sheet lives here.
@immutable
class ProfileFormState {
  const ProfileFormState({
    this.gender,
    this.height,
    this.weight,
    this.birthday,
    this.photoPath,
    this.photoRemoteUrl,
    this.isSaving = false,
    this.isPickingPhoto = false,
    this.failure,
    this.photoFailed = false,
    this.saved = false,
  });

  final Gender? gender;
  final Height? height;
  final Weight? weight;
  final DateTime? birthday;

  /// On-device path of the chosen photo, shown in the preview.
  final String? photoPath;

  /// Set only when the photo store put the image somewhere the backend can
  /// reach. Null with the device-local store, which is why the photo endpoint
  /// is not called in that case.
  final String? photoRemoteUrl;

  final bool isSaving;
  final bool isPickingPhoto;
  final AppFailure? failure;

  /// Picking or storing the photo failed — usually a denied permission, which
  /// deserves its own message rather than the generic one.
  final bool photoFailed;

  /// Set once the save round-trips, so the screen can pop.
  final bool saved;

  ProfileFormState copyWith({
    Gender? gender,
    Height? height,
    Weight? weight,
    DateTime? birthday,
    String? photoPath,
    String? photoRemoteUrl,
    bool? isSaving,
    bool? isPickingPhoto,
    AppFailure? failure,
    bool? photoFailed,
    bool? saved,
    bool clearFailure = false,
    bool clearPhoto = false,
  }) {
    return ProfileFormState(
      gender: gender ?? this.gender,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      birthday: birthday ?? this.birthday,
      photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
      photoRemoteUrl: clearPhoto ? null : photoRemoteUrl ?? this.photoRemoteUrl,
      isSaving: isSaving ?? this.isSaving,
      isPickingPhoto: isPickingPhoto ?? this.isPickingPhoto,
      failure: clearFailure ? null : failure ?? this.failure,
      photoFailed: photoFailed ?? this.photoFailed,
      saved: saved ?? this.saved,
    );
  }
}

/// Drives create and edit alike.
///
/// Which one it is depends only on whether a profile already exists: `POST
/// /api/v1/profile` creates, `PUT /api/v1/profile` partially updates. The
/// screen doesn't branch.
class ProfileEditorController extends AutoDisposeNotifier<ProfileFormState> {
  AccountApi get _api => ref.read(accountApiProvider);

  /// The profile being edited, or null when creating.
  ApiProfile? get existing => ref.read(profileProvider).valueOrNull;

  @override
  ProfileFormState build() {
    final ApiProfile? profile = existing;
    return ProfileFormState(
      gender: Gender.fromApi(profile?.gender),
      // Left unset rather than defaulted: an invented height is worse data than
      // no height. The spinner opens at a typical value instead.
      height: profile?.heightCm == null
          ? null
          : Height.fromCentimetres(profile!.heightCm!),
      weight: profile?.weightKg == null
          ? null
          : Weight.fromKilograms(profile!.weightKg!),
      birthday: profile?.birthday,
      photoPath: ref.read(localProfilePhotoProvider).valueOrNull,
    );
  }

  void setGender(Gender value) =>
      state = state.copyWith(gender: value, clearFailure: true);

  void setHeight(Height value) =>
      state = state.copyWith(height: value, clearFailure: true);

  void setWeight(Weight value) =>
      state = state.copyWith(weight: value, clearFailure: true);

  void setBirthday(DateTime value) =>
      state = state.copyWith(birthday: value, clearFailure: true);

  void clearFailure() {
    if (state.failure == null && !state.photoFailed) return;
    state = state.copyWith(clearFailure: true, photoFailed: false);
  }

  /// Picks a photo and keeps it. The preview updates from the local copy
  /// immediately; whether it also reaches the server depends on the
  /// [ProfilePhotoStore] implementation in play.
  Future<void> pickPhoto(PhotoSource source) async {
    if (state.isPickingPhoto) return;
    state = state.copyWith(
      isPickingPhoto: true,
      clearFailure: true,
      photoFailed: false,
    );

    final Result<PickedPhoto?> picked = await ref
        .read(photoPickerProvider)
        .pick(source);

    switch (picked) {
      case Err<PickedPhoto?>():
        state = state.copyWith(isPickingPhoto: false, photoFailed: true);
        return;
      case Ok<PickedPhoto?>(value: null):
        // Dismissed the picker; nothing happened and nothing to report.
        state = state.copyWith(isPickingPhoto: false);
        return;
      case Ok<PickedPhoto?>(value: final PickedPhoto photo):
        await _store(photo);
    }
  }

  Future<void> removePhoto() async {
    final String? userId = await _userId();
    if (userId != null) {
      await ref.read(profilePhotoStoreProvider).clear(userId: userId);
    }
    state = state.copyWith(clearPhoto: true);
    ref.invalidate(localProfilePhotoProvider);
  }

  /// Saves the form. [username], [firstName] and [lastName] come from the
  /// screen's text controllers.
  Future<void> save({
    required String username,
    required String firstName,
    required String lastName,
  }) async {
    if (state.isSaving) return;
    state = state.copyWith(isSaving: true, clearFailure: true);

    final ProfileInput input = ProfileInput(
      username: username.trim(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      gender: state.gender?.apiValue,
      birthday: state.birthday,
      heightCm: state.height?.centimetres,
      weightKg: state.weight?.kilograms,
    );

    final Result<ApiProfile> result = existing == null
        ? await _api.createProfile(input)
        : await _api.updateProfile(input);

    if (result case Err<ApiProfile>(:final AppFailure failure)) {
      state = state.copyWith(isSaving: false, failure: failure);
      return;
    }

    // The profile itself is saved; a photo that failed to sync must not undo
    // that, so the photo call is separate and its failure is not fatal.
    await _syncPhotoUrl();

    // Adopted rather than invalidated: the server just handed back the saved
    // record, so refetching it would be a round trip to be told what we
    // already know — and one that fails on the connection this whole change is
    // about, leaving the driver looking at the profile they just edited.
    if (result case Ok<ApiProfile>(:final ApiProfile value)) {
      await ref.read(profileProvider.notifier).adopt(value);
    }
    ref.invalidate(localProfilePhotoProvider);
    state = state.copyWith(isSaving: false, saved: true);
  }

  Future<void> _store(PickedPhoto photo) async {
    final String? userId = await _userId();
    if (userId == null) {
      state = state.copyWith(isPickingPhoto: false, photoFailed: true);
      return;
    }

    final Result<StoredPhoto> stored = await ref
        .read(profilePhotoStoreProvider)
        .save(photo, userId: userId);

    state = switch (stored) {
      Ok<StoredPhoto>(:final StoredPhoto value) => state.copyWith(
        isPickingPhoto: false,
        photoPath: value.localPath,
        photoRemoteUrl: value.remoteUrl,
      ),
      Err<StoredPhoto>() => state.copyWith(
        isPickingPhoto: false,
        photoFailed: true,
      ),
    };
  }

  /// Points the backend at the photo, but only when there is a URL it can
  /// actually resolve. The device-local store produces none, and sending a
  /// `file://` path would write a value to the server that nothing can open.
  Future<void> _syncPhotoUrl() async {
    final String? url = state.photoRemoteUrl;
    if (url == null) return;
    await _api.updateProfilePhotoUrl(url);
  }

  Future<String?> _userId() async {
    try {
      final ApiUser user = await ref.read(backendUserProvider.future);
      return user.id;
    } on Object {
      // No backend user means no per-user photo path; the caller reports it.
      return null;
    }
  }
}

final AutoDisposeNotifierProvider<ProfileEditorController, ProfileFormState>
profileEditorControllerProvider =
    AutoDisposeNotifierProvider<ProfileEditorController, ProfileFormState>(
      ProfileEditorController.new,
      name: 'profileEditor',
    );
