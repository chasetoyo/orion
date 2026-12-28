import 'dart:typed_data';

import '../../core/result/result.dart';

/// A file the driver chose, read into memory.
class PickedDocument {
  const PickedDocument({required this.name, required this.bytes});

  /// As the source names it, extension included.
  final String name;
  final Uint8List bytes;
}

/// The app's entire dependency on the platform's file browser.
///
/// Same rule as photos: `package:file_selector` is importable only under
/// `services/files/`. The platform's own browser lists whatever storage the
/// phone has (its own files, iCloud Drive, Google Drive, OneDrive), so the app
/// needs no account with any of them.
abstract interface class DocumentPicker {
  /// Opens the browser. Null when the driver backed out.
  ///
  /// Any file can be chosen, because neither platform has a type for the
  /// formats loggers write. Fails with a `SessionImportFailure` when the file
  /// is over [maxBytes], before reading it.
  Future<Result<PickedDocument?>> pick({required int maxBytes});
}
