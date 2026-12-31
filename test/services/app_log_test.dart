import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/diagnostics/app_log.dart';

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
  });

  test('keeps what an earlier launch wrote', () {
    AppLog(directory).write('first launch');
    final AppLog log = AppLog(directory)..write('second launch');

    final List<String> lines = log.read().trim().split('\n');
    expect(lines, hasLength(2));
    expect(lines.first, endsWith(' first launch'));
    expect(lines.last, endsWith(' second launch'));
  });

  test('drops the oldest lines rather than growing forever', () {
    final AppLog log = AppLog(directory, maxBytes: 200);
    for (int i = 0; i < 50; i++) {
      log.write('line $i.');
    }

    expect(log.read(), contains('line 49.'));
    expect(log.read(), isNot(contains('line 0.')));
    expect(log.read().length, lessThan(500));
  });

  test('captures debugPrint and still prints', () {
    final DebugPrintCallback original = debugPrint;
    addTearDown(() => debugPrint = original);
    final List<String?> console = <String?>[];
    debugPrint = (String? message, {int? wrapWidth}) => console.add(message);

    final AppLog log = AppLog(directory)..captureDebugPrint();
    debugPrint('Orion: OBD lost');

    expect(log.read(), contains('Orion: OBD lost'));
    expect(console, <String>['Orion: OBD lost']);
  });

  test('passes lines on, except the raw detail', () {
    final List<String> passed = <String>[];
    final AppLog log = AppLog(directory)
      ..mirror = passed.add
      ..write('Orion: OBD lost')
      ..write('Orion/obd: < 49 02 01 31 47 31');

    expect(passed, <String>['Orion: OBD lost']);
    expect(log.read(), contains('Orion/obd'));
  });

  test('a log that cannot be written does not throw', () {
    final AppLog log = AppLog(Directory('${directory.path}/missing'));

    expect(() => log.write('anything'), returnsNormally);
    expect(log.read(), isEmpty);
  });
}
