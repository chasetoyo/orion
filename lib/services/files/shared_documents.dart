import '../../core/result/result.dart';
import 'document_picker.dart';

/// Files other apps hand to Orion, through the phone's share sheet or by
/// opening one.
///
/// The phone's side holds the newest file until it is taken, so one that
/// launches the app is still there once the driver has signed in.
abstract interface class SharedDocuments {
  /// Fires when a file arrives while the app is running.
  Stream<void> get arrivals;

  /// The waiting file, or null when there is none. It is gone once taken.
  ///
  /// Fails with a `SessionImportFailure` when the file is over [maxBytes] or
  /// can't be read.
  Future<Result<PickedDocument?>> take({required int maxBytes});
}
