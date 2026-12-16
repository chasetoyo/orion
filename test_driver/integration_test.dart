import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Writes every `takeScreenshot` from the test to `$SCREENSHOT_DIR`
/// (default `build/screenshots`), so a human or an agent can look at them.
Future<void> main() async {
  final String dir =
      Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots';
  await Directory(dir).create(recursive: true);
  await integrationDriver(
    onScreenshot:
        (String name, List<int> bytes, [Map<String, Object?>? args]) async {
          await File('$dir/$name.png').writeAsBytes(bytes);
          return true;
        },
  );
}
