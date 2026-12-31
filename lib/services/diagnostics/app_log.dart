import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Everything `debugPrint` says, kept on the phone.
///
/// A session goes wrong in a car, with no console attached. This keeps the
/// same lines in a file the driver can share from Settings.
///
/// Written synchronously so the last line survives the app being suspended or
/// killed, which is exactly when it is wanted. Lines are events rather than
/// samples, so there are few of them.
class AppLog {
  AppLog(Directory directory, {this.maxBytes = 1000000})
    : _current = File('${directory.path}/orion.log'),
      _previous = File('${directory.path}/orion.previous.log');

  /// Never throws: a phone that cannot keep a log must still open the app.
  static Future<AppLog> open() async {
    try {
      return AppLog(await getApplicationSupportDirectory());
    } catch (_) {
      return AppLog(Directory.systemTemp);
    }
  }

  /// Where the current file is set aside and a new one begun. One old file is
  /// kept, so the log never holds much more than twice this.
  final int maxBytes;

  final File _current;
  final File _previous;

  /// Also given each line, once crash reporting is up.
  ///
  /// `Orion/…` lines are left out. They are the raw detail, such as every
  /// answer from the car, which can hold its VIN.
  void Function(String line)? mirror;

  /// Copies every `debugPrint` into the file, and still prints it.
  void captureDebugPrint() {
    final DebugPrintCallback console = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) write(message);
      console(message, wrapWidth: wrapWidth);
    };
  }

  void write(String message) {
    if (!message.startsWith('Orion/')) mirror?.call(message);
    try {
      if (_current.existsSync() && _current.lengthSync() >= maxBytes) {
        _current.renameSync(_previous.path);
      }
      _current.writeAsStringSync(
        '${DateTime.now().toUtc().toIso8601String()} $message\n',
        mode: FileMode.append,
      );
    } on FileSystemException {
      // A full disk. Reporting it through `debugPrint` would come back here.
    }
  }

  /// The whole log, oldest line first.
  String read() {
    final StringBuffer log = StringBuffer();
    for (final File file in <File>[_previous, _current]) {
      try {
        if (!file.existsSync()) continue;
        // Malformed bytes are a line cut short by a crash, not a reason to
        // withhold the rest.
        log.write(utf8.decode(file.readAsBytesSync(), allowMalformed: true));
      } on FileSystemException {
        continue;
      }
    }
    return log.toString();
  }
}

/// Overridden in `bootstrap.dart` with the opened log.
final Provider<AppLog> appLogProvider = Provider<AppLog>(
  (Ref ref) =>
      throw StateError('appLogProvider must be overridden during bootstrap.'),
  name: 'appLog',
);
