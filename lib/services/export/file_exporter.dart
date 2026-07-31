import 'dart:ui';

import '../../core/result/result.dart';

/// The app's entire dependency on getting a file out of the app.
///
/// Same rule as auth, http, media, location and bluetooth: `share_plus` and
/// `path_provider` are importable only under `services/export/`. Tests
/// override this with a fake and never touch a platform channel or write to
/// disk.
abstract interface class FileExporter {
  /// Writes [contents] to a temporary file named [fileName] and hands it to
  /// the OS share sheet.
  ///
  /// Temporary on purpose: the exported file is a courier, not a document the
  /// app owns. Once the share sheet has handed it to Files, Drive or a mail
  /// client, that copy is the user's and ours is litter — keeping it would
  /// grow the app's storage by the size of every export ever taken.
  ///
  /// Returns [Ok] once the sheet has been presented and dismissed. **A
  /// dismissal is a success**, not a failure: the platforms do not reliably
  /// report which target the user picked, or whether they picked one at all,
  /// so treating "no target" as an error would show a failure notice to
  /// someone who simply changed their mind.
  /// [originRect] anchors the share popover, in global coordinates.
  ///
  /// Required on iPad and ignored everywhere else: iPadOS presents the share
  /// sheet as a popover and **throws** if given nothing to point at, so a
  /// missing rect is a crash on one form factor rather than a cosmetic
  /// difference. Callers pass the bounds of the control that was tapped.
  Future<Result<void>> shareTextFile({
    required String fileName,
    required String contents,
    String? subject,
    Rect? originRect,
  });
}
