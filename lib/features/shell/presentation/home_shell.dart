import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../lap_timer/presentation/lap_timer_screen.dart';
import '../../live/presentation/live_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../sessions/presentation/sessions_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../tracks/presentation/tracks_screen.dart';
import '../shell_tab.dart';
import 'widgets/app_drawer.dart';

/// The signed-in frame: title bar with hamburger, tab content, tab bar.
///
/// Tab bodies are kept alive across switches by [IndexedStack] so scroll
/// position, in-flight requests and an active session survive navigation.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ShellTab current = ref.watch(shellTabProvider);

    return RlScaffold(
      drawer: const AppDrawer(),
      appBar: RlAppBar(
        title: current.title(strings),
        eyebrow: strings.appName,
        showMenuButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const Icon(Icons.tune_rounded, size: 20),
            semanticLabel: strings.settingsTitle,
            onPressed: () => Navigator.of(context).push(SettingsScreen.route()),
          ),
        ],
      ),
      bottomBar: RlTabBar(
        currentIndex: current.index,
        items: <RlTabItem>[
          for (final ShellTab tab in ShellTab.values)
            RlTabItem(label: tab.title(strings), icon: tab.icon),
        ],
        onSelected: (int index) =>
            ref.read(shellTabProvider.notifier).select(ShellTab.values[index]),
      ),
      // Order matches ShellTab's declaration order — the enum's index selects
      // both the tab and the body.
      body: IndexedStack(
        index: current.index,
        children: const <Widget>[
          TracksScreen(),
          LapTimerScreen(),
          SessionsScreen(),
          LiveScreen(),
          ProfileScreen(),
        ],
      ),
    );
  }
}
