import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_strings.dart';

/// The three top-level destinations, in tab-bar order.
///
/// Titles resolve through [AppStrings] rather than being stored on the enum, so
/// they stay in the translation file.
///
/// Declaration order is load-bearing twice over: it is the tab-bar order, and
/// [index] positions each screen in the shell's `IndexedStack`. Adding a case
/// means adding a screen at the matching position. Destinations that don't
/// earn a tab — profile, settings, leaderboard, vehicle — live under Settings
/// instead.
///
/// Hardware used to be the fourth tab. It is not one any more: pairing a
/// logger is something a driver does once, and the pre-flight tiles on the
/// timer are where they check on it every session. It lives under Settings,
/// split by what it records rather than by which box does the recording.
enum ShellTab {
  lapTimer(Icons.timer_outlined),
  sessions(Icons.flag_outlined),
  tracks(Icons.map_outlined);

  const ShellTab(this.icon);

  final IconData icon;

  String title(AppStrings strings) => switch (this) {
    ShellTab.lapTimer => strings.tabTimer,
    ShellTab.sessions => strings.tabSessions,
    ShellTab.tracks => strings.tabTracks,
  };
}

/// Which tab is showing.
///
/// Held here rather than in the shell's own `State` because selecting a track
/// on the Tracks tab has to be able to move the user to the lap timer. A
/// screen reaching into another screen's state to do that would be worse than
/// a provider both can read.
class ShellTabController extends Notifier<ShellTab> {
  /// The app opens on the timer, every launch and every fresh sign-in.
  ///
  /// It is the reason the app is on the phone: a driver opening it in the
  /// paddock is about to record a session, not to browse a track catalogue.
  /// The tab is not persisted either — wherever the last session left off,
  /// the next launch starts at the stopwatch.
  @override
  ShellTab build() => ShellTab.lapTimer;

  void select(ShellTab tab) {
    if (tab == state) return;
    state = tab;
  }
}

final NotifierProvider<ShellTabController, ShellTab> shellTabProvider =
    NotifierProvider<ShellTabController, ShellTab>(
      ShellTabController.new,
      name: 'shellTab',
    );
