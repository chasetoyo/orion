import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'image_picker_photo_picker.dart';
import 'photo_picker.dart';
import 'profile_photo_store.dart';

/// **A swap point.** Overridden in tests with a fake that returns a fixture
/// path instead of opening a camera.
final Provider<PhotoPicker> photoPickerProvider = Provider<PhotoPicker>(
  (Ref ref) => ImagePickerPhotoPicker(),
  name: 'photoPicker',
);

/// **A swap point.** Replace with an uploading implementation once there is
/// somewhere to upload to; see [ProfilePhotoStore].
final Provider<ProfilePhotoStore> profilePhotoStoreProvider =
    Provider<ProfilePhotoStore>(
      (Ref ref) => const LocalProfilePhotoStore(),
      name: 'profilePhotoStore',
    );
