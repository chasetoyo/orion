import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/files/document_picker.dart';

/// A [DocumentPicker] that hands back [document] without opening a browser.
/// Null stands for the driver backing out.
class FakeDocumentPicker implements DocumentPicker {
  FakeDocumentPicker(this.document);

  PickedDocument? document;
  AppFailure? failure;

  @override
  Future<Result<PickedDocument?>> pick({required int maxBytes}) async {
    final AppFailure? error = failure;
    if (error != null) return Err<PickedDocument?>(error);
    return Ok<PickedDocument?>(document);
  }
}
