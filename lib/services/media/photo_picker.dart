import 'dart:typed_data';

import '../../core/result/result.dart';

/// Where a photo came from.
enum PhotoSource { camera, library }

/// A picked image.
class PickedPhoto {
  const PickedPhoto({required this.path, required this.bytes});

  /// Where the picker left it on this device, for the preview.
  final String path;

  /// The file itself. Read while picking, because the picker's copy is
  /// temporary and may be gone by the time the driver saves.
  final Uint8List bytes;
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
