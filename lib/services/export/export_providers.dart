import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'file_exporter.dart';
import 'share_plus_file_exporter.dart';

/// **The swap point.** Overridden in tests with a fake that captures the file
/// contents, so no test writes to disk or reaches a platform channel.
final Provider<FileExporter> fileExporterProvider = Provider<FileExporter>(
  (Ref ref) => const SharePlusFileExporter(),
  name: 'fileExporter',
);
