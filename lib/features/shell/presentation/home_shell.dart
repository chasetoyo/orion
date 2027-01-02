import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../lap_timer/presentation/lap_timer_screen.dart';
import '../../profile/application/profile_providers.dart';
import '../../sessions/application/session_auto_sync.dart';
import '../../sessions/presentation/sessions_screen.dart';
import '../../sessions/presentation/widgets/shared_recording_listener.dart';
import '../../sharing/application/social_counts.dart';
import '../../tracks/presentation/tracks_screen.dart';
import '../application/upload_scheduler.dart';
import '../shell_tab.dart';
import 'widgets/app_drawer.dart';

/// The signed-in frame: tab content, the floating tab bar, and the menu the
/// driver's initials open from the top of each tab.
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
    // outlive one. It is also what lets a GPS device rest when a session ends,
    // whichever screen the driver is on by then.
    //
    // Who the driver is, fetched once per signed-in session rather than the
    // first time they open Settings. `listen` and not `watch`: this shell has
    // nothing to redraw when a name arrives — it only has to be the thing that
    // asks, so the answer is cached and waiting by the time a screen wants it.
    // Signing out disposes the shell, and the request with it.
    ref
      ..watch(uploadSchedulerProvider)
      // And for keeping sessions current across devices: a sync on launch and
      // on every return to the foreground.
      ..watch(sessionAutoSyncProvider)
      ..watch(deviceConnectionControllerProvider)
      ..listen<AsyncValue<ApiProfile?>>(
        profileProvider,
        (AsyncValue<ApiProfile?>? _, AsyncValue<ApiProfile?> _) {},
        // Swallowed deliberately. Nothing here renders the profile, so a
        // failed warm-up is not this widget's problem — the screens that do
        // show it report their own, and offline they show the cache instead.
        onError: (Object _, StackTrace _) {},
      )
      // Likewise for the follow requests, which the avatar marks.
      ..listen<AsyncValue<ApiSocialCounts>>(
        socialCountsProvider,
        (AsyncValue<ApiSocialCounts>? _, AsyncValue<ApiSocialCounts> _) {},
        onError: (Object _, StackTrace _) {},
      );

    return SharedRecordingListener(
      child: RlScaffold(
        // No title bar: each tab sets its own large heading, with the initials
        // that open this drawer beside it.
        drawer: const AppDrawer(),
        floatBottomBar: true,
        bottomBar: RlTabBar(
          currentIndex: current.index,
          items: <RlTabItem>[
            for (final ShellTab tab in ShellTab.values)
              RlTabItem(label: tab.title(strings), glyph: tab.glyph),
          ],
          onSelected: (int index) => ref
              .read(shellTabProvider.notifier)
              .select(ShellTab.values[index]),
        ),
        // Order matches ShellTab's declaration order — the enum's index selects
        // both the tab and the body.
        body: IndexedStack(
          index: current.index,
          children: <Widget>[
            for (final ShellTab tab in ShellTab.values)
              // The screens' vertical scroll views adopt this by default, which
              // is how a re-tap on the tab reaches them.
              PrimaryScrollController(
                controller: ref.watch(shellTabScrollProvider(tab)),
                // The tabs' headers have no inset of their own, and the bottom
                // is left to the floating tab bar, so only the status bar and
                // notch are cleared. The timer clears them itself: its map runs
                // under both.
                child: switch (tab) {
                  ShellTab.sessions => const SafeArea(
                    bottom: false,
                    child: SessionsScreen(),
                  ),
                  ShellTab.lapTimer => const LapTimerScreen(),
                  ShellTab.tracks => const SafeArea(
                    bottom: false,
                    child: TracksScreen(),
                  ),
                },
              ),
          ],
        ),
      ),
    );
  }
}
