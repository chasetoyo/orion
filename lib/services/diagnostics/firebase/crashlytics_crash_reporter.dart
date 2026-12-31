import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../crash_reporter.dart';

/// [CrashReporter] backed by Firebase Crashlytics.
///
/// The only file in the app allowed to import it. Crashes in native code are
/// caught by the SDK itself and need nothing from here.
class CrashlyticsCrashReporter implements CrashReporter {
  const CrashlyticsCrashReporter(this._crashlytics);

  /// Turns reporting on or off for this install, and returns what to report to.
  ///
  /// Always said, never assumed: Crashlytics remembers the last answer, so a
  /// dev build installed over a release one would go on reporting.
  static Future<CrashReporter> open({required bool enabled}) async {
    final FirebaseCrashlytics crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(enabled);
    return enabled
        ? CrashlyticsCrashReporter(crashlytics)
        : const NoCrashReporter();
  }

  final FirebaseCrashlytics _crashlytics;

  @override
  void report(Object error, StackTrace stackTrace, {required String reason}) =>
      _send(() => _crashlytics.recordError(error, stackTrace, reason: reason));

  @override
  void reportUncaught(Object error, StackTrace stackTrace) =>
      _send(() => _crashlytics.recordError(error, stackTrace, fatal: true));

  /// Not `recordFlutterError`, which prints the error a second time.
  @override
  void reportFlutterError(FlutterErrorDetails details) => _send(
    () => _crashlytics.recordError(
      details.exceptionAsString(),
      details.stack,
      reason: details.context?.toDescription(),
      fatal: true,
    ),
  );

  @override
  void log(String line) => _send(() => _crashlytics.log(line));

  @override
  void setUser(String? id) =>
      _send(() => _crashlytics.setUserIdentifier(id ?? ''));

  /// Failures are dropped without a word: `debugPrint` feeds [log], so saying
  /// so would come straight back here.
  void _send(Future<void> Function() call) {
    unawaited(Future<void>.sync(call).catchError((Object _) {}));
  }
}
