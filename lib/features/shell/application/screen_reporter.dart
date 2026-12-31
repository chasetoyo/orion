import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/analytics/analytics.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/session_replay/session_replay.dart';
import '../../auth/application/just_verified_controller.dart';
import '../shell_tab.dart';

/// Tells analytics, and the session replay, which screen the driver is on.
///
/// A pushed screen is named by its route's settings. The bottom of the stack is
/// `AuthGate`, one route that shows several screens, so [homeScreenNameProvider]
/// names that one.
///
/// Sheets and menus aren't screens: closing one doesn't count the screen under
/// it again.
class ScreenReporter extends NavigatorObserver {
  ScreenReporter(this._analytics, [this._replay]);

  final Analytics _analytics;
  final SessionReplay? _replay;
  final List<Route<dynamic>> _screens = <Route<dynamic>>[];
  String? _home;

  /// What the bottom of the stack is showing. Counted now if nothing is on top
  /// of it, else when the driver comes back to it.
  set home(String? name) {
    if (name == _home) return;
    _home = name;
    if (_screens.length <= 1) _report();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(() => _screens.add(route), route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(() => _screens.remove(route), route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(() => _screens.remove(route), route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final int index = oldRoute == null ? -1 : _screens.indexOf(oldRoute);
    if (index < 0 || newRoute is! PageRoute<dynamic>) return;
    _change(() => _screens[index] = newRoute, newRoute);
  }

  void _change(VoidCallback change, Route<dynamic> route) {
    if (route is! PageRoute<dynamic>) return;
    final Route<dynamic>? before = _screens.lastOrNull;
    change();
    if (_screens.lastOrNull != before) _report();
  }

  void _report() {
    final String? name = _screens.length <= 1
        ? _home
        : _screens.last.settings.name;
    if (name == null) return;
    _analytics.showScreen(name);
    _replay?.showScreen(name);
  }
}

/// The screen `AuthGate` is showing, or null before it knows.
final Provider<String?> homeScreenNameProvider = Provider<String?>((Ref ref) {
  final AsyncValue<AuthUser?> auth = ref.watch(authStateProvider);
  if (auth.isLoading) return null;
  return switch (auth.valueOrNull) {
    null => 'sign_in',
    AuthUser(isEmailVerified: false) => 'verify_email',
    _ when ref.watch(justVerifiedProvider) => 'email_verified',
    _ => switch (ref.watch(shellTabProvider)) {
      ShellTab.sessions => 'sessions',
      ShellTab.lapTimer => 'timer',
      ShellTab.tracks => 'tracks',
    },
  };
}, name: 'homeScreenName');

final Provider<ScreenReporter> screenReporterProvider =
    Provider<ScreenReporter>((Ref ref) {
      final ScreenReporter reporter = ScreenReporter(
        ref.watch(analyticsProvider),
        ref.watch(sessionReplayProvider),
      );
      ref.listen<String?>(
        homeScreenNameProvider,
        (String? _, String? name) => reporter.home = name,
        fireImmediately: true,
      );
      return reporter;
    }, name: 'screenReporter');
