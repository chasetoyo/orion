import '../../core/result/result.dart';

/// Where a photo came from.
enum PhotoSource { camera, library }

/// A picked image, identified by a path on this device.
class PickedPhoto {
  const PickedPhoto({required this.path, this.mimeType});

  final String path;
  final String? mimeType;
}

/// The app's entire dependency on the platform image picker.
///
/// Same rule as auth and http: `package:image_picker` is importable only under
/// `services/media/`. Everything else takes this interface, which means widget
/// tests never touch a platform channel.
abstract interface class PhotoPicker {
  /// Returns null when the user backed out of the picker without choosing.
  Future<Result<PickedPhoto?>> pick(PhotoSource source);
}
