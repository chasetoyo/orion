import 'package:image_picker/image_picker.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'photo_picker.dart';

/// [PhotoPicker] backed by `package:image_picker`.
///
/// One of only two files allowed to import it. Downsizing happens here rather
/// than at the call site: a 12-megapixel capture is pointless for a 96px
/// avatar, and shrinking on the way in keeps everything downstream cheap.
class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  /// Generous enough to stay sharp if the photo is ever shown large.
  static const double _maxDimension = 1024;
  static const int _quality = 88;

  final ImagePicker _picker;

  @override
  Future<Result<PickedPhoto?>> pick(PhotoSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: switch (source) {
          PhotoSource.camera => ImageSource.camera,
          PhotoSource.library => ImageSource.gallery,
        },
        maxWidth: _maxDimension,
        maxHeight: _maxDimension,
        imageQuality: _quality,
      );
      // Null means the user dismissed the picker — not an error.
      return Ok<PickedPhoto?>(
        file == null
            ? null
            : PickedPhoto(path: file.path, bytes: await file.readAsBytes()),
      );
    } catch (error, stackTrace) {
      // Denied permissions and unavailable cameras both land here.
      return Err<PickedPhoto?>(
        UnknownFailure(cause: error, stackTrace: stackTrace),
      );
    }
  }
}
