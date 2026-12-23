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

    test('a new channel goes to the bottom of the graphs', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );

      await controller.toggle(rpm, available);
      await controller.toggle(PlaybackChannel.builtIns[2], available);

      // The graphs already up keep their places.
      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
        'Engine RPM',
        PlaybackChannel.builtIns[2].id,
      ]);
    });

    test('reorder moves a graph and persists the order', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      await controller.toggle(rpm, available);

      await controller.reorder(<String>['Engine RPM', PlaybackChannel.speedId]);

      expect(container.read(playbackChannelsControllerProvider), <String>[
        'Engine RPM',
        PlaybackChannel.speedId,
      ]);
      expect(makeContainer().read(playbackChannelsControllerProvider), <String>[
        'Engine RPM',
        PlaybackChannel.speedId,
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

    test('a fourth channel is refused rather than dropping one', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );

      // Speed is already on, so these two fill the plot.
      await controller.toggle(PlaybackChannel.builtIns[1], available);
      await controller.toggle(PlaybackChannel.builtIns[2], available);
      final bool applied = await controller.toggle(rpm, available);

      // Silently dropping one would leave the driver reading a graph that no
      // longer says what they think it does.
      expect(applied, isFalse);
      expect(
        container.read(playbackChannelsControllerProvider),
        isNot(contains('Engine RPM')),
      );
    });

    test('a full plot still lets a channel be turned off', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      await controller.toggle(PlaybackChannel.builtIns[1], available);
      await controller.toggle(PlaybackChannel.builtIns[2], available);

      expect(
        await controller.toggle(PlaybackChannel.builtIns[1], available),
        isTrue,
      );
      expect(
        container.read(playbackChannelsControllerProvider),
        isNot(contains(PlaybackChannel.longitudinalGId)),
      );
    });

    test('the last graph cannot be turned off', () async {
      final ProviderContainer container = makeContainer();

      final bool applied = await container
          .read(playbackChannelsControllerProvider.notifier)
          .toggle(PlaybackChannel.builtIns.first, available);

      expect(applied, isFalse);
      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
      ]);
    });

    test('the last graph this lap can plot cannot be turned off', () async {
      await prefs.setString(playbackChannelsKey, '["speed","Engine RPM"]');
      final ProviderContainer container = makeContainer();

      // No adapter on this lap, so speed is the only graph on screen.
      final bool applied = await container
          .read(playbackChannelsControllerProvider.notifier)
          .toggle(PlaybackChannel.builtIns.first, PlaybackChannel.builtIns);

      expect(applied, isFalse);
    });

    test('a selection this lap cannot plot shows speed instead', () async {
      for (final String stored in <String>['[]', '["Engine RPM"]']) {
        await prefs.setString(playbackChannelsKey, stored);
        final ProviderContainer container = makeContainer();

        expect(
          shownChannels(
            container.read(playbackChannelsControllerProvider),
            PlaybackChannel.builtIns,
          ).map((PlaybackChannel c) => c.id),
          <String>[PlaybackChannel.speedId],
          reason: stored,
        );

        // Adding a graph keeps the one already on screen.
        await container
            .read(playbackChannelsControllerProvider.notifier)
            .toggle(PlaybackChannel.builtIns[2], PlaybackChannel.builtIns);
        expect(container.read(playbackChannelsControllerProvider), <String>[
          PlaybackChannel.speedId,
          PlaybackChannel.lateralGId,
        ], reason: stored);
      }
    });

    test('a corrupt stored list falls back to the default', () async {
      await prefs.setString(playbackChannelsKey, 'not json at all');

      expect(makeContainer().read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
      ]);
    });
  });

  group('presets', () {
    test('handling works on a lap with no engine data at all', () {
      // The one preset made entirely of built-ins, which is most laps.
      expect(
        PlaybackPreset.all.first.isAvailableIn(PlaybackChannel.builtIns),
        isTrue,
      );
    });

    test(
      'a preset needing a channel the lap never recorded is unavailable',
      () {
        final PlaybackPreset power = PlaybackPreset.all.firstWhere(
          (PlaybackPreset preset) => preset.id == PlaybackPreset.powerId,
        );

        // Throttle is missing, so plotting it would draw a gap the driver would
        // read as the car doing nothing.
        expect(power.isAvailableIn(available), isFalse);
      },
    );

    test(
      'applying a preset replaces the selection rather than adding',
      () async {
        final ProviderContainer container = makeContainer();
        final PlaybackChannelsController controller = container.read(
          playbackChannelsControllerProvider.notifier,
        );
        await controller.toggle(rpm, available);

        await controller.applyPreset(PlaybackPreset.all.first, available);

        expect(container.read(playbackChannelsControllerProvider), <String>[
          PlaybackChannel.speedId,
          PlaybackChannel.longitudinalGId,
          PlaybackChannel.lateralGId,
        ]);
        expect(controller.matches(PlaybackPreset.all.first), isTrue);
      },
    );

    test('a preset stops matching once a channel is toggled off', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      await controller.applyPreset(PlaybackPreset.all.first, available);

      await controller.toggle(PlaybackChannel.builtIns[1], available);

      expect(controller.matches(PlaybackPreset.all.first), isFalse);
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
