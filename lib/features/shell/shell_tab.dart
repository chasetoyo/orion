import 'package:flutter/material.dart';

import '../../l10n/generated/app_strings.dart';

/// The four top-level destinations, in tab-bar order.
///
/// Titles resolve through [AppStrings] rather than being stored on the enum, so
/// they stay in the translation file.
enum ShellTab {
  tracks(Icons.map_outlined),
  sessions(Icons.timer_outlined),
  live(Icons.podcasts_outlined),
  profile(Icons.person_outline_rounded);

  const ShellTab(this.icon);

  final IconData icon;

  String title(AppStrings strings) => switch (this) {
    ShellTab.tracks => strings.tabTracks,
    ShellTab.sessions => strings.tabSessions,
    ShellTab.live => strings.tabLive,
    ShellTab.profile => strings.tabProfile,
  };
}
