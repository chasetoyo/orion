import 'dart:io';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'file_exporter.dart';

/// [FileExporter] over `share_plus`.
///
/// The only file in the app permitted to import `package:share_plus` or
/// `package:path_provider` for this purpose.
class SharePlusFileExporter implements FileExporter {
  const SharePlusFileExporter();

  /// Subdirectory of the temp dir that exports are staged in.
  ///
  /// Named and cleared as a unit so a failed share cannot leave a file behind
  /// that nothing ever collects.
  static const String _stagingDirName = 'orion_exports';

  @override
  Future<Result<void>> shareTextFile({
    required String fileName,
    required String contents,
    String? subject,
    Rect? originRect,
  }) async {
    File? staged;
    try {
      final Directory root = await getTemporaryDirectory();
      final Directory staging = Directory(
        '${root.path}${Platform.pathSeparator}$_stagingDirName',
      );
      await staging.create(recursive: true);

      staged = File('${staging.path}${Platform.pathSeparator}$fileName');
      await staged.writeAsString(contents, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(staged.path, mimeType: 'text/csv')],
          subject: subject,
          sharePositionOrigin: originRect,
        ),
      );
      return const Ok<void>(null);
    } on FileSystemException catch (error, stackTrace) {
      // Almost always a full disk. Distinct from a share failure because the
      // user can act on it.
      return Err<void>(StorageFailure(cause: error, stackTrace: stackTrace));
    } catch (error, stackTrace) {
      return Err<void>(UnknownFailure(cause: error, stackTrace: stackTrace));
    } finally {
      // iOS copies the file into the share extension synchronously, and
      // Android grants a content URI that survives this frame, so deleting
      // immediately after the sheet closes is safe on both. Best-effort: a
      // file we cannot delete is not worth failing an otherwise good export.
      if (staged != null) {
        try {
          await staged.delete();
        } catch (_) {
          // Left for the OS to reap with the rest of the temp directory.
        }
      }
    }
  }
}
