import 'dart:typed_data';

import 'package:orion/core/result/result.dart';
import 'package:orion/services/media/profile_photo_store.dart';

/// A [ProfilePhotoStore] in memory.
class FakeProfilePhotoStore implements ProfilePhotoStore {
  final Map<String, Uint8List> photos = <String, Uint8List>{};

  static String pathOf(String url) => '/fake$url';

  @override
  Future<String?> cached(String url) async =>
      photos.containsKey(url) ? pathOf(url) : null;

  @override
  Future<Result<String>> save(Uint8List image, {required String url}) async {
    photos
      ..clear()
      ..[url] = image;
    return Ok<String>(pathOf(url));
  }

  @override
  Future<void> clear() async => photos.clear();
}
