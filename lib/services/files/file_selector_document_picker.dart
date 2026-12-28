import 'package:file_selector/file_selector.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'document_picker.dart';

/// [DocumentPicker] over `package:file_selector`: the Files browser on iOS and
/// the system file picker on Android. The only file allowed to import it.
class FileSelectorDocumentPicker implements DocumentPicker {
  const FileSelectorDocumentPicker();

  @override
  Future<Result<PickedDocument?>> pick({required int maxBytes}) async {
    try {
      final XFile? file = await openFile();
      if (file == null) return const Ok<PickedDocument?>(null);
      if (await file.length() > maxBytes) {
        return const Err<PickedDocument?>(
          SessionImportFailure(SessionImportFailureReason.tooLarge),
        );
      }
      return Ok<PickedDocument?>(
        PickedDocument(name: file.name, bytes: await file.readAsBytes()),
      );
    } catch (error, stackTrace) {
      // Most often a cloud file that could not be downloaded.
      return Err<PickedDocument?>(
        SessionImportFailure(
          SessionImportFailureReason.unopenable,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
