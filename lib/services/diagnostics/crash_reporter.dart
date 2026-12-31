import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's entire dependency on a crash-reporting service.
///
/// Like analytics, nothing here can fail or be waited for.
abstract interface class CrashReporter {
  /// Whether anything is reported. The driver's own choice. What went wrong
  /// while it was off is never sent.
  void setEnabled({required bool enabled});

  /// Something went wrong that the app survived but someone should look at.
  void report(Object error, StackTrace stackTrace, {required String reason});

  /// An error nothing caught.
  void reportUncaught(Object error, StackTrace stackTrace);

  void reportFlutterError(FlutterErrorDetails details);

  /// A line to send along with the next report.
  void log(String line);

  /// The account's provider id, or null once signed out. Never an email.
  void setUser(String? id);
}

/// Reports nothing. For tests, and builds that don't report.
class NoCrashReporter implements CrashReporter {
  const NoCrashReporter();

  @override
  void setEnabled({required bool enabled}) {}

  @override
  void report(Object error, StackTrace stackTrace, {required String reason}) {}

  @override
  void reportUncaught(Object error, StackTrace stackTrace) {}

  @override
  void reportFlutterError(FlutterErrorDetails details) {}

  @override
  void log(String line) {}

  @override
  void setUser(String? id) {}
}

/// Overridden in `bootstrap.dart` in builds that report.
final Provider<CrashReporter> crashReporterProvider = Provider<CrashReporter>(
  (Ref ref) => const NoCrashReporter(),
  name: 'crashReporter',
);
