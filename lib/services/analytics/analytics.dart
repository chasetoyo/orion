import 'analytics_event.dart';

/// The app's entire dependency on a usage-counting service.
///
/// Nothing here can fail or be waited for: a count that never arrives must not
/// cost the driver anything.
abstract interface class Analytics {
  /// Whether anything is counted. The driver's own choice.
  void setEnabled({required bool enabled});

  void log(AnalyticsEvent event);

  /// The screen now in front of the driver, by a fixed name such as
  /// `lap_times`. Never one built from a track, a session or a person.
  void showScreen(String name);

  /// The account's provider id, or null once signed out. Never an email.
  void setUser(String? id);
}

/// Counts nothing. For tests, and builds that don't report.
class NoAnalytics implements Analytics {
  const NoAnalytics();

  @override
  void setEnabled({required bool enabled}) {}

  @override
  void log(AnalyticsEvent event) {}

  @override
  void showScreen(String name) {}

  @override
  void setUser(String? id) {}
}
