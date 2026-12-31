import 'package:flutter/widgets.dart';
import 'package:orion/services/analytics/analytics.dart';
import 'package:orion/services/analytics/analytics_event.dart';
import 'package:orion/services/diagnostics/crash_reporter.dart';
import 'package:orion/services/session_replay/session_replay.dart';

/// Keeps what would have been counted.
class FakeAnalytics implements Analytics {
  final List<AnalyticsEvent> events = <AnalyticsEvent>[];
  final List<String> screens = <String>[];
  final List<String?> users = <String?>[];

  @override
  void log(AnalyticsEvent event) => events.add(event);

  @override
  void showScreen(String name) => screens.add(name);

  @override
  void setUser(String? id) => users.add(id);
}

/// Keeps what would have been reported.
class FakeCrashReporter implements CrashReporter {
  final List<Object> reported = <Object>[];
  final List<Object> uncaught = <Object>[];
  final List<String> lines = <String>[];
  final List<String?> users = <String?>[];

  @override
  void report(Object error, StackTrace stackTrace, {required String reason}) =>
      reported.add(error);

  @override
  void reportUncaught(Object error, StackTrace stackTrace) =>
      uncaught.add(error);

  @override
  void reportFlutterError(FlutterErrorDetails details) =>
      uncaught.add(details.exception);

  @override
  void log(String line) => lines.add(line);

  @override
  void setUser(String? id) => users.add(id);
}

/// Keeps what the recording was told, in order.
class FakeSessionReplay implements SessionReplay {
  final List<String> calls = <String>[];

  @override
  void start(BuildContext context) => calls.add('start');

  @override
  void pause() => calls.add('pause');

  @override
  void resume() => calls.add('resume');

  @override
  void showScreen(String name) => calls.add('screen $name');

  @override
  void setUser(String? id) => calls.add('user $id');
}
