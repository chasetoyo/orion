import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

import '../analytics.dart';
import '../analytics_event.dart';

/// [Analytics] backed by Google Analytics for Firebase.
///
/// The only file in the app allowed to import it.
class FirebaseAnalyticsService implements Analytics {
  const FirebaseAnalyticsService(this._firebase);

  /// Turns counting on or off for this install, and returns what to count with.
  /// A build that can't report counts nothing, whatever the driver [allowed].
  ///
  /// Always said, never assumed: Firebase remembers the last answer, so a dev
  /// build installed over a release one would go on counting.
  static Future<Analytics> open({
    required bool canReport,
    required bool allowed,
  }) async {
    final FirebaseAnalytics firebase = FirebaseAnalytics.instance;
    await firebase.setAnalyticsCollectionEnabled(canReport && allowed);
    return canReport ? FirebaseAnalyticsService(firebase) : const NoAnalytics();
  }

  final FirebaseAnalytics _firebase;

  @override
  void setEnabled({required bool enabled}) =>
      _send(() => _firebase.setAnalyticsCollectionEnabled(enabled));

  @override
  void log(AnalyticsEvent event) => _send(
    () => _firebase.logEvent(name: event.name, parameters: event.parameters),
  );

  @override
  void showScreen(String name) =>
      _send(() => _firebase.logScreenView(screenName: name));

  @override
  void setUser(String? id) => _send(() => _firebase.setUserId(id: id));

  void _send(Future<void> Function() call) {
    unawaited(
      Future<void>.sync(call).catchError((Object error) {
        debugPrint('Orion: analytics failed: $error');
      }),
    );
  }
}
