import 'package:orion/core/result/result.dart';
import 'package:orion/services/media/photo_picker.dart';
import 'package:orion/services/media/profile_photo_store.dart';

/// A [ProfilePhotoStore] that remembers a path instead of copying a file.
///
/// The real one reaches for the application support directory, which is a
/// plugin call and so unavailable under `flutter test`.
class FakeProfilePhotoStore implements ProfilePhotoStore {
  final Map<String, String> photosByUser = <String, String>{};

  /// Every user id [clear] was asked about, in order.
  final List<String> cleared = <String>[];

  @override
  Future<Result<StoredPhoto>> save(
    PickedPhoto photo, {
    required String userId,
  }) async {
    photosByUser[userId] = photo.path;
    return Ok<StoredPhoto>(StoredPhoto(localPath: photo.path));
  }

  @override
  Future<String?> savedPath({required String userId}) async =>
      photosByUser[userId];

  @override
  Future<void> clear({required String userId}) async {
    cleared.add(userId);
    photosByUser.remove(userId);
  }
}
