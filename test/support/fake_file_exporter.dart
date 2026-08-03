import 'dart:ui';

import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/export/file_exporter.dart';

/// A [FileExporter] that keeps what it was handed instead of writing it.
///
/// Lets a test assert on the exact bytes an export would produce without a
/// file system or a share sheet.
class FakeFileExporter implements FileExporter {
  final List<({String fileName, String contents})> shared =
      <({String fileName, String contents})>[];

  /// Set to make the share fail, standing in for a full disk.
  AppFailure? failure;

  @override
  Future<Result<void>> shareTextFile({
    required String fileName,
    required String contents,
    String? subject,
    Rect? originRect,
  }) async {
    final AppFailure? error = failure;
    if (error != null) return Err<void>(error);
    shared.add((fileName: fileName, contents: contents));
    return const Ok<void>(null);
  }
}
