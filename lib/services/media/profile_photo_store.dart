import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';

/// This device's copy of the signed-in driver's profile photo.
///
/// Perseus holds the photo; this keeps the last one seen, so it shows with no
/// signal and is downloaded once rather than on every launch. A copy is kept
/// under the profile's `profile_photo_url`, which changes with the photo, so a
/// photo changed on another phone is simply not found here and gets fetched.
abstract interface class ProfilePhotoStore {
  /// The path of the copy of [url], or null when there isn't one.
  Future<String?> cached(String url);

  /// Keeps [image] as the copy of [url], in place of any other, and returns
  /// its path.
  Future<Result<String>> save(Uint8List image, {required String url});

  Future<void> clear();
}

/// Keeps the photo in app storage.
class LocalProfilePhotoStore implements ProfilePhotoStore {
  const LocalProfilePhotoStore({
    Future<Directory> Function() baseDirectory = getApplicationSupportDirectory,
  }) : _baseDirectory = baseDirectory;

  static const String _directoryName = 'profile_photos';

  final Future<Directory> Function() _baseDirectory;

  @override
  Future<String?> cached(String url) async {
    final File file = await _fileFor(url);
    return file.existsSync() ? file.path : null;
  }

  @override
  Future<Result<String>> save(Uint8List image, {required String url}) async {
    try {
      await clear();
      final File file = await _fileFor(url);
      await file.parent.create(recursive: true);
      // Written aside and then renamed: a write cut short must not leave half
      // a photo that would be shown from then on.
      final File partial = File('${file.path}.part');
      await partial.writeAsBytes(image, flush: true);
      await partial.rename(file.path);
      return Ok<String>(file.path);
    } on FileSystemException catch (error, stackTrace) {
      return Err<String>(UnknownFailure(cause: error, stackTrace: stackTrace));
    }
  }

  @override
  Future<void> clear() async {
    final Directory directory = await _directory();
    if (directory.existsSync()) await directory.delete(recursive: true);
  }

  Future<Directory> _directory() async =>
      Directory('${(await _baseDirectory()).path}/$_directoryName');

  /// One file name per URL. A new name for a new photo also keeps Flutter's
  /// image cache, which goes by path, from showing the old one.
  Future<File> _fileFor(String url) async {
    final String name = url.replaceAll(RegExp('[^A-Za-z0-9]+'), '_');
    return File('${(await _directory()).path}/$name.jpg');
  }
}
