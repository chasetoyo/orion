import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'photo_picker.dart';

/// A profile photo that has been kept somewhere.
class StoredPhoto {
  const StoredPhoto({required this.localPath, this.remoteUrl});

  /// Always set — the preview renders from here, so the photo appears the
  /// instant it is chosen rather than after a round trip.
  final String localPath;

  /// Set only once the photo lives somewhere the backend can reach. Null means
  /// device-only.
  final String? remoteUrl;

  bool get isUploaded => remoteUrl != null;
}

/// Keeps the chosen profile photo.
///
/// **The API has no upload endpoint.** `PUT /api/v1/profile/photo` takes a
/// `profile_photo_url` — a URL to something already hosted — and the spec
/// exposes nothing that accepts bytes. So the implementation that ships is
/// device-local: the photo is copied into app storage and shown, and the URL is
/// not sent, because a `file://` path on one handset is meaningless to the
/// server and to every other client.
///
/// This interface is the seam for fixing that. An implementation that PUTs to
/// object storage (Firebase Storage, or an S3 presigned URL vended by Perseus)
/// returns a real [StoredPhoto.remoteUrl], and the controller then calls the
/// photo endpoint without any other change.
abstract interface class ProfilePhotoStore {
  Future<Result<StoredPhoto>> save(PickedPhoto photo, {required String userId});

  /// The photo saved for [userId] on a previous run, if there is one.
  Future<String?> savedPath({required String userId});

  Future<void> clear({required String userId});
}

/// Copies the photo into app storage and keeps it there.
class LocalProfilePhotoStore implements ProfilePhotoStore {
  const LocalProfilePhotoStore();

  static const String _directoryName = 'profile_photos';

  @override
  Future<Result<StoredPhoto>> save(
    PickedPhoto photo, {
    required String userId,
  }) async {
    try {
      final File destination = File(await _pathFor(userId));
      await destination.parent.create(recursive: true);
      await File(photo.path).copy(destination.path);
      return Ok<StoredPhoto>(StoredPhoto(localPath: destination.path));
    } on FileSystemException catch (error, stackTrace) {
      return Err<StoredPhoto>(
        UnknownFailure(cause: error, stackTrace: stackTrace),
      );
    }
  }

  @override
  Future<String?> savedPath({required String userId}) async {
    final String path = await _pathFor(userId);
    return File(path).exists().then((bool exists) => exists ? path : null);
  }

  @override
  Future<void> clear({required String userId}) async {
    final File file = File(await _pathFor(userId));
    if (file.existsSync()) await file.delete();
  }

  /// Keyed by user so a shared device doesn't show one driver's photo to
  /// another. Application support rather than documents: this is a cache of a
  /// server-side value, not a user document.
  Future<String> _pathFor(String userId) async {
    final Directory base = await getApplicationSupportDirectory();
    return '${base.path}/$_directoryName/$userId.jpg';
  }
}
