import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../crash_reporter.dart';

/// [CrashReporter] backed by Firebase Crashlytics.
///
/// The only file in the app allowed to import it. Crashes in native code are
/// caught by the SDK itself and need nothing from here.
class CrashlyticsCrashReporter implements CrashReporter {
  CrashlyticsCrashReporter(this._crashlytics, {required bool enabled})
    : _enabled = enabled;

  /// Turns reporting on or off for this install, and returns what to report to.
  /// A build that can't report sends nothing, whatever the driver [allowed].
  ///
  /// Always said, never assumed: Crashlytics remembers the last answer, so a
  /// dev build installed over a release one would go on reporting.
  static Future<CrashReporter> open({
    required bool canReport,
    required bool allowed,
  }) async {
    final FirebaseCrashlytics crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(canReport && allowed);
    return canReport
        ? CrashlyticsCrashReporter(crashlytics, enabled: allowed)
        : const NoCrashReporter();
  }

  final FirebaseCrashlytics _crashlytics;
  bool _enabled;

  @override
  void setEnabled({required bool enabled}) {
    if (enabled == _enabled) return;
    _enabled = enabled;
    unawaited(_applyEnabled(enabled));
  }

  /// Crashlytics keeps crashes it may not send, and sends them all once it may.
  /// Those happened before the driver agreed, so they go first.
  Future<void> _applyEnabled(bool enabled) async {
    try {
      if (enabled) await _crashlytics.deleteUnsentReports();
      await _crashlytics.setCrashlyticsCollectionEnabled(enabled);
    } catch (_) {
      // Dropped for the reason given at [_send].
    }
  }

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
    if (!_enabled) return;
    unawaited(Future<void>.sync(call).catchError((Object _) {}));
  }
}
