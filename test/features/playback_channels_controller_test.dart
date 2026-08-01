import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_channels_controller.dart';

const PlaybackChannel rpm = PlaybackChannel(
  id: 'Engine RPM',
  label: 'Engine RPM',
  unit: '',
  isBuiltIn: false,
);

final List<PlaybackChannel> available = <PlaybackChannel>[
  ...PlaybackChannel.builtIns,
  rpm,
];

void main() {
  late InMemoryKeyValueStore prefs;

  setUp(() => prefs = InMemoryKeyValueStore());

  ProviderContainer makeContainer() {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[keyValueStoreProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    // Auto-dispose, so a listener keeps it alive across an await exactly as
    // the screen's `watch` does.
    container.listen<List<String>>(
      playbackChannelsControllerProvider,
      (List<String>? previous, List<String> next) {},
    );
    return container;
  }

  group('graph selection', () {
    test('starts with speed alone', () {
      // A first open should be legible, not six traces at once.
      expect(makeContainer().read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
      ]);
    });

    test('a toggled channel is added and persisted', () async {
      final ProviderContainer container = makeContainer();

      await container
          .read(playbackChannelsControllerProvider.notifier)
          .toggle(rpm, available);

      expect(
        container.read(playbackChannelsControllerProvider),
        contains('Engine RPM'),
      );
      expect(
        decodePlaybackChannelIds(prefs.getString(playbackChannelsKey)!),
        contains('Engine RPM'),
      );
    });

    test('toggling twice removes it again', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );

      await controller.toggle(rpm, available);
      await controller.toggle(rpm, available);

      expect(
        container.read(playbackChannelsControllerProvider),
        isNot(contains('Engine RPM')),
      );
    });

    test('the order follows the available list, not the tap order', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );

      // Engine first, then a built-in that sits earlier in the list.
      await controller.toggle(rpm, available);
      await controller.toggle(PlaybackChannel.builtIns[2], available);

      // Otherwise traces and their colours reshuffle under the driver's
      // finger every time one is added.
      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
        'Engine RPM',
      ]);
    });

    test('a selection survives a reload', () async {
      await makeContainer()
          .read(playbackChannelsControllerProvider.notifier)
          .toggle(rpm, available);

      // A fresh container over the same store, as reopening the screen does.
      expect(
        makeContainer().read(playbackChannelsControllerProvider),
        contains('Engine RPM'),
      );
    });

    test('the provider the screen reads is invalidated on write', () async {
      final ProviderContainer container = makeContainer();
      // Read it first so it caches, which is the trap: the key-value store
      // mutates in place and nothing else tells a reader to look again.
      expect(container.read(playbackChannelIdsProvider), <String>[
        PlaybackChannel.speedId,
      ]);

      await container
          .read(playbackChannelsControllerProvider.notifier)
          .toggle(rpm, available);

      expect(
        container.read(playbackChannelIdsProvider),
        contains('Engine RPM'),
      );
    });

    test('a corrupt stored list falls back to the default', () async {
      await prefs.setString(playbackChannelsKey, 'not json at all');

      expect(makeContainer().read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
      ]);
    });
  });

  group('map channel', () {
    test('defaults to none, meaning the delta colours', () {
      expect(makeContainer().read(playbackMapChannelProvider), isNull);
    });

    test('a chosen channel persists and invalidates', () async {
      final ProviderContainer container = makeContainer();
      expect(container.read(playbackMapChannelProvider), isNull);

      await container
          .read(playbackChannelsControllerProvider.notifier)
          .setMapChannel('Engine RPM');

      expect(container.read(playbackMapChannelProvider), 'Engine RPM');
      expect(prefs.getString(playbackMapChannelKey), 'Engine RPM');
    });

    test('clearing it goes back to the delta colours', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      await controller.setMapChannel('Engine RPM');

      await controller.setMapChannel(null);

      // The two answer different questions — where you gained time, versus
      // what the car was doing — so going back has to be possible.
      expect(container.read(playbackMapChannelProvider), isNull);
      expect(prefs.getString(playbackMapChannelKey), isNull);
    });
  });
}
