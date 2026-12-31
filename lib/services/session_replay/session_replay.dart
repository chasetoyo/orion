import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's entire dependency on a service that records screens and taps, so
/// a person can watch where drivers get stuck.
///
/// Nothing here can fail or be waited for.
abstract interface class SessionReplay {
  /// Starts recording. [context] must be under the app's `MediaQuery`.
  void start(BuildContext context);

  /// Stops capturing until [resume]. Can be called before [start].
  void pause();

  void resume();

  /// The screen now in front of the driver, by the name analytics uses.
  void showScreen(String name);

  /// The account's provider id, or null once signed out. Never an email.
  void setUser(String? id);
}

/// Null in every build that doesn't record. Overridden in `bootstrap.dart`.
final Provider<SessionReplay?> sessionReplayProvider = Provider<SessionReplay?>(
  (Ref ref) => null,
  name: 'sessionReplay',
);
