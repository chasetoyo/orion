import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/account_api.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/media/media_providers.dart';
import '../../../services/media/photo_picker.dart';
import '../../../services/media/profile_photo_store.dart';
import 'profile_providers.dart';

/// The non-text fields of the editor, plus submission state.
///
/// Username and the two name fields live in `TextEditingController`s on the
/// screen, matching the auth forms; the photo, set through a sheet, lives here.
/// Like them it is only a draft until the driver saves.
@immutable
class ProfileFormState {
  const ProfileFormState({
    this.newPhoto,
    this.photoRemoved = false,
    this.isSaving = false,
    this.isPickingPhoto = false,
    this.failure,
    this.photoFailed = false,
    this.photoNotSaved = false,
    this.saved = false,
  });

  /// Chosen but not yet uploaded.
  final PickedPhoto? newPhoto;

  /// The saved photo is to be removed.
  final bool photoRemoved;

  final bool isSaving;
  final bool isPickingPhoto;
  final AppFailure? failure;

  /// Picking the photo failed — usually a denied permission, which deserves
  /// its own message rather than the generic one.
  final bool photoFailed;

  /// The names were saved but the photo change wasn't. The change is still
  /// here, so saving again retries it.
  final bool photoNotSaved;

  /// Set once everything round-trips, so the screen can pop.
  final bool saved;

  ProfileFormState copyWith({
    bool? isSaving,
    bool? isPickingPhoto,
    AppFailure? failure,
    bool? photoFailed,
    bool? photoNotSaved,
    bool? saved,
    bool clearFailure = false,
  }) {
    return ProfileFormState(
      newPhoto: newPhoto,
      photoRemoved: photoRemoved,
      isSaving: isSaving ?? this.isSaving,
      isPickingPhoto: isPickingPhoto ?? this.isPickingPhoto,
      failure: clearFailure ? null : failure ?? this.failure,
      photoFailed: photoFailed ?? this.photoFailed,
      photoNotSaved: photoNotSaved ?? this.photoNotSaved,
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
  ProfileFormState build() => const ProfileFormState();

  void clearFailure() {
    if (state.failure == null && !state.photoFailed && !state.photoNotSaved) {
      return;
    }
    state = state.copyWith(
      clearFailure: true,
      photoFailed: false,
      photoNotSaved: false,
    );
  }

  /// Picks a photo for the preview. It is uploaded by [save].
  Future<void> pickPhoto(PhotoSource source) async {
    if (state.isPickingPhoto || state.isSaving) return;
    state = state.copyWith(
      isPickingPhoto: true,
      clearFailure: true,
      photoFailed: false,
      photoNotSaved: false,
    );

    final Result<PickedPhoto?> picked = await ref
        .read(photoPickerProvider)
        .pick(source);

    state = switch (picked) {
      Err<PickedPhoto?>() => state.copyWith(
        isPickingPhoto: false,
        photoFailed: true,
      ),
      // Dismissed the picker; nothing happened and nothing to report.
      Ok<PickedPhoto?>(value: null) => state.copyWith(isPickingPhoto: false),
      Ok<PickedPhoto?>(value: final PickedPhoto photo) => ProfileFormState(
        newPhoto: photo,
      ),
    };
  }

  void removePhoto() {
    if (state.isPickingPhoto || state.isSaving) return;
    state = const ProfileFormState(photoRemoved: true);
  }

  /// Saves the form. [username], [firstName] and [lastName] come from the
  /// screen's text controllers.
  Future<void> save({
    required String username,
    required String firstName,
    required String lastName,
  }) async {
    if (state.isSaving) return;
    state = state.copyWith(
      isSaving: true,
      clearFailure: true,
      photoNotSaved: false,
    );

    // A photo takes long enough to upload that the driver may leave first. The
    // save finishes either way.
    final KeepAliveLink link = ref.keepAlive();
    try {
      await _save(username, firstName, lastName);
    } finally {
      link.close();
    }
  }

  Future<void> _save(String username, String firstName, String lastName) async {
    final ProfileInput input = ProfileInput(
      username: username.trim(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
    );

    final Result<ApiProfile> result = existing == null
        ? await _api.createProfile(input)
        : await _api.updateProfile(input);

    if (result case Err<ApiProfile>(:final AppFailure failure)) {
      state = state.copyWith(isSaving: false, failure: failure);
      return;
    }

    // Adopted rather than invalidated: the server just handed back the saved
    // record, so refetching it would be a round trip to be told what we
    // already know — and one that fails on the connection this whole change is
    // about, leaving the driver looking at the profile they just edited.
    if (result case Ok<ApiProfile>(:final ApiProfile value)) {
      await ref.read(profileProvider.notifier).adopt(value);
    }

    // After the profile, which has to exist before it can have a photo.
    final bool photoSaved = await _savePhoto();
    state = photoSaved
        ? state.copyWith(isSaving: false, saved: true)
        : state.copyWith(isSaving: false, photoNotSaved: true);
  }

  /// Uploads or removes the photo, if either was asked for. False when that
  /// didn't reach the server.
  Future<bool> _savePhoto() async {
    final PickedPhoto? photo = state.newPhoto;
    if (photo == null && !state.photoRemoved) return true;

    final Result<ApiProfile> result = photo == null
        ? await _api.deleteProfilePhoto()
        : await _api.uploadProfilePhoto(photo.bytes);
    if (result case Ok<ApiProfile>(:final ApiProfile value)) {
      final ProfilePhotoStore store = ref.read(profilePhotoStoreProvider);
      final String? url = value.profilePhotoUrl;
      // Before the profile is adopted, so the new photo is found on this
      // device rather than downloaded straight back.
      if (photo != null && url != null) {
        await store.save(photo.bytes, url: url);
      } else {
        await store.clear();
      }
      await ref.read(profileProvider.notifier).adopt(value);
      return true;
    }
    return false;
  }
}

final AutoDisposeNotifierProvider<ProfileEditorController, ProfileFormState>
profileEditorControllerProvider =
    AutoDisposeNotifierProvider<ProfileEditorController, ProfileFormState>(
      ProfileEditorController.new,
      name: 'profileEditor',
    );
