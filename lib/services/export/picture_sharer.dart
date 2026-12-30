import 'dart:typed_data';
import 'dart:ui';

import '../../core/result/result.dart';

/// Another app that takes a picture straight from Orion, with no account, key
/// or SDK of Orion's.
///
/// Which of them can be offered depends on the platform, not just on what is
/// installed. Android lets any app hand a picture to any other. iOS has no
/// such call, and Instagram, Facebook and Snapchat only accept one there from
/// an app registered with them, so on iPhone it is Messages alone and the
/// phone's own menu covers the rest.
enum ShareApp { messages, instagram, whatsapp, snapchat, facebook, x }

/// The app's entire dependency on sending a picture to another app.
abstract interface class PictureSharer {
  /// The apps on this phone that [shareTo] can open, in [ShareApp] order.
  Future<List<ShareApp>> availableApps();

  /// Opens [app] with [png] attached. The driver still picks who gets it and
  /// presses send there. Backing out is not a failure.
  Future<Result<void>> shareTo(
    ShareApp app, {
    required Uint8List png,
    required String fileName,
  });

  /// Opens the phone's own share menu, which also saves the picture.
  ///
  /// [originRect] anchors the menu on iPad, which throws without one. See
  /// `FileExporter.shareTextFile`.
  Future<Result<void>> shareWithMenu({
    required Uint8List png,
    required String fileName,
    required String title,
    Rect? originRect,
  });
}
