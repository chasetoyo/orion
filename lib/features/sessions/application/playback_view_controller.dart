import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';

/// How a replay's map looks: over map tiles or as a bare line, and centred on
/// the car or framing the whole route.
typedef PlaybackView = ({bool onMap, bool following});

/// One choice for every replay, laps and free drives alike, kept on this phone.
///
/// Both default on: the car on real ground is the view a driver recognises.
class PlaybackViewController extends Notifier<PlaybackView> {
  /// Public so sign-out can keep them, like `ThemeModeController.storageKey`:
  /// they describe how this phone shows a replay, not the account.
  static const String onMapKey = 'playback.onMap';
  static const String followingKey = 'playback.following';

  @override
  PlaybackView build() {
    final KeyValueStore store = ref.watch(keyValueStoreProvider);
    return (
      onMap: store.getBool(onMapKey) ?? true,
      following: store.getBool(followingKey) ?? true,
    );
  }

  Future<void> setOnMap({required bool onMap}) async {
    state = (onMap: onMap, following: state.following);
    await ref.read(keyValueStoreProvider).setBool(onMapKey, value: onMap);
  }

  Future<void> setFollowing({required bool following}) async {
    state = (onMap: state.onMap, following: following);
    await ref
        .read(keyValueStoreProvider)
        .setBool(followingKey, value: following);
  }
}

final NotifierProvider<PlaybackViewController, PlaybackView>
playbackViewProvider = NotifierProvider<PlaybackViewController, PlaybackView>(
  PlaybackViewController.new,
  name: 'playbackView',
);

/// The ways to look at a lap being replayed.
enum PlaybackTab { drive, line, graphs }

/// The view a lap opens on: the one last used, kept on this phone.
class PlaybackTabController extends Notifier<PlaybackTab> {
  static const String storageKey = 'playback.tab';

  @override
  PlaybackTab build() {
    final String? stored = ref
        .watch(keyValueStoreProvider)
        .getString(storageKey);
    return PlaybackTab.values.asNameMap()[stored] ?? PlaybackTab.drive;
  }

  Future<void> show(PlaybackTab tab) async {
    state = tab;
    await ref.read(keyValueStoreProvider).setString(storageKey, tab.name);
  }
}

final NotifierProvider<PlaybackTabController, PlaybackTab> playbackTabProvider =
    NotifierProvider<PlaybackTabController, PlaybackTab>(
      PlaybackTabController.new,
      name: 'playbackTab',
    );
