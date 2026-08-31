import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../lap_timer/presentation/lap_timer_screen.dart';
import '../../profile/application/profile_providers.dart';
import '../../sessions/presentation/sessions_screen.dart';
import '../../tracks/presentation/tracks_screen.dart';
import '../application/upload_scheduler.dart';
import '../shell_tab.dart';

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

    // Starts the background upload schedule and ties its lifetime to the
    // signed-in frame: AuthGate only builds this shell once someone is signed
    // in, and disposes it on sign-out, so the scheduler can't outlive the
    // token it needs.
    // Same lifetime, same reason for the reconnector beside it: reaching
    // paired hardware needs a signed-in account, and the sweep must not
    // outlive one. Watching it here is what makes "on launch" true — hardware
    // lives under Settings now, which is nowhere a driver goes before a
    // session, so waiting for them to open it would mean the RaceBox connects
    // only if they thought to check on it.
    //
    // Who the driver is, fetched once per signed-in session rather than the
    // first time they open Settings. `listen` and not `watch`: this shell has
    // nothing to redraw when a name arrives — it only has to be the thing that
    // asks, so the answer is cached and waiting by the time a screen wants it.
    // Signing out disposes the shell, and the request with it.
    ref
      ..watch(uploadSchedulerProvider)
      ..watch(deviceConnectionControllerProvider)
      ..listen<AsyncValue<ApiProfile?>>(
        profileProvider,
        (AsyncValue<ApiProfile?>? _, AsyncValue<ApiProfile?> _) {},
        // Swallowed deliberately. Nothing here renders the profile, so a
        // failed warm-up is not this widget's problem — the screens that do
        // show it report their own, and offline they show the cache instead.
        onError: (Object _, StackTrace _) {},
      );

    return RlScaffold(
      // One door out of the shell, not two: the driver's profile is reached
      // through Settings now, from the chip at the top of it.
      appBar: RlAppBar(title: current.title(strings), showSettingsButton: true),
      floatBottomBar: true,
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
          LapTimerScreen(),
          SessionsScreen(),
          TracksScreen(),
        ],
      ),
    );
  }
}
