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

  /// What the custom menu does: edit the graphs on screen, then apply them.
  Future<void> toggle(
    ProviderContainer container,
    PlaybackChannel channel,
    List<PlaybackChannel> available,
  ) {
    final List<String> shown = <String>[
      for (final PlaybackChannel c in shownChannels(
        container.read(playbackChannelsControllerProvider),
        available,
      ))
        c.id,
    ];
    return container
        .read(playbackChannelsControllerProvider.notifier)
        .show(toggledGraphs(shown, channel.id), available);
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

      await toggle(container, rpm, available);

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

      await toggle(container, rpm, available);
      await toggle(container, rpm, available);

      expect(
        container.read(playbackChannelsControllerProvider),
        isNot(contains('Engine RPM')),
      );
    });

    test('a new channel goes to the bottom of the graphs', () async {
      final ProviderContainer container = makeContainer();

      await toggle(container, rpm, available);
      await toggle(container, PlaybackChannel.builtIns[2], available);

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
      await toggle(container, rpm, available);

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
      await toggle(makeContainer(), rpm, available);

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

      await toggle(container, rpm, available);

      expect(
        container.read(playbackChannelIdsProvider),
        contains('Engine RPM'),
      );
    });

    test('a fourth channel is not added', () async {
      final ProviderContainer container = makeContainer();

      // Speed is already on, so these two fill the plot.
      await toggle(container, PlaybackChannel.builtIns[1], available);
      await toggle(container, PlaybackChannel.builtIns[2], available);
      await toggle(container, rpm, available);

      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.longitudinalGId,
        PlaybackChannel.lateralGId,
      ]);
    });

    test('the last graph can be turned off, and stays off', () async {
      // RPM is not on this lap. Left in the list, it would bring speed back.
      await prefs.setString(playbackChannelsKey, '["speed","Engine RPM"]');
      final ProviderContainer container = makeContainer();

      await toggle(
        container,
        PlaybackChannel.builtIns.first,
        PlaybackChannel.builtIns,
      );

      expect(container.read(playbackChannelsControllerProvider), isEmpty);
      expect(makeContainer().read(playbackChannelsControllerProvider), isEmpty);
      expect(shownChannels(const <String>[], available), isEmpty);
    });

    test('showing nothing takes every graph down', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      await toggle(container, rpm, available);

      await controller.show(const <String>[], available);

      expect(container.read(playbackChannelsControllerProvider), isEmpty);
    });

    test('channels this lap lacks never block a pick or get lost', () async {
      await prefs.setString(
        playbackChannelsKey,
        '["speed","Engine RPM","Throttle (%)"]',
      );
      final ProviderContainer container = makeContainer();

      // One graph on screen, though three are stored.
      await toggle(
        container,
        PlaybackChannel.builtIns[2],
        PlaybackChannel.builtIns,
      );

      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
        'Engine RPM',
      ]);
    });

    test('a selection this lap cannot plot shows speed instead', () async {
      await prefs.setString(playbackChannelsKey, '["Engine RPM"]');
      final ProviderContainer container = makeContainer();

      expect(
        shownChannels(
          container.read(playbackChannelsControllerProvider),
          PlaybackChannel.builtIns,
        ).map((PlaybackChannel c) => c.id),
        <String>[PlaybackChannel.speedId],
      );

      // Adding a graph keeps the one already on screen.
      await toggle(
        container,
        PlaybackChannel.builtIns[2],
        PlaybackChannel.builtIns,
      );
      expect(container.read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.lateralGId,
        'Engine RPM',
      ]);
    });

    test('a corrupt stored list falls back to the default', () async {
      await prefs.setString(playbackChannelsKey, 'not json at all');

      expect(makeContainer().read(playbackChannelsControllerProvider), <String>[
        PlaybackChannel.speedId,
      ]);
    });
  });

  group('presets', () {
    PlaybackPreset preset(String id) =>
        PlaybackPreset.all.firstWhere((PlaybackPreset p) => p.id == id);

    List<String> resolve(String id, List<String> engine) => <String>[
      for (final PlaybackChannel c in preset(id).resolve(<PlaybackChannel>[
        ...PlaybackChannel.builtIns,
        for (final String name in engine) PlaybackChannel.engine(name),
      ]))
        c.id,
    ];

    test('a lap with no engine data offers handling and elevation', () {
      expect(
        <String>[
          for (final PlaybackPreset p in PlaybackPreset.all)
            if (p.resolve(PlaybackChannel.builtIns).isNotEmpty) p.id,
        ],
        <String>[PlaybackPreset.handlingId, PlaybackPreset.elevationId],
      );
    });

    test('a signal is found under any logger\'s name for it', () {
      for (final String name in <String>[
        'Engine RPM',
        'Engine RPM (rpm)',
        'Engine Speed (RPM)',
        'Engine_Speed',
      ]) {
        expect(resolve(PlaybackPreset.shiftingId, <String>[name]), <String>[
          PlaybackChannel.speedId,
          name,
        ]);
      }
      expect(
        resolve(PlaybackPreset.temperaturesId, <String>[
          'Engine coolant temperature (\u2109)',
          'Engine oil temperature (\u2109)',
          'Intake air temperature (\u2109)',
        ]),
        <String>[
          'Engine oil temperature (\u2109)',
          'Engine coolant temperature (\u2109)',
          'Intake air temperature (\u2109)',
        ],
      );
    });

    test('a unit or a near miss is not mistaken for the signal', () {
      expect(
        resolve(PlaybackPreset.shiftingId, <String>[
          'Power (from Torque and RPM) (hp)',
        ]),
        isEmpty,
      );
      expect(
        resolve(PlaybackPreset.shiftingId, <String>[
          'Engine RPM',
          'Gear Oil Temp (C)',
        ]),
        <String>[PlaybackChannel.speedId, 'Engine RPM'],
      );
      // One temperature is not a comparison.
      expect(
        resolve(PlaybackPreset.temperaturesId, <String>[
          'Coolant Temp (C)',
          'Brake Temp (C)',
          'Intake Manifold Pressure (kPa)',
        ]),
        isEmpty,
      );
    });

    test('inputs fall back to speed and braking G without a pedal sensor', () {
      expect(
        resolve(PlaybackPreset.inputsId, <String>['Throttle (%)']),
        <String>[
          'Throttle (%)',
          PlaybackChannel.speedId,
          PlaybackChannel.longitudinalGId,
        ],
      );
      expect(
        resolve(PlaybackPreset.inputsId, <String>[
          'Brake_Pressure',
          'Steering_Angle',
          'Throttle_Position',
        ]),
        <String>['Throttle_Position', 'Brake_Pressure', 'Steering_Angle'],
      );
    });

    test(
      'a preset replaces the selection, and a second tap clears it',
      () async {
        final ProviderContainer container = makeContainer();
        final PlaybackChannelsController controller = container.read(
          playbackChannelsControllerProvider.notifier,
        );
        final PlaybackPreset handling = preset(PlaybackPreset.handlingId);
        await toggle(container, rpm, available);

        await controller.togglePreset(handling, available);

        expect(container.read(playbackChannelsControllerProvider), <String>[
          PlaybackChannel.speedId,
          PlaybackChannel.lateralGId,
          PlaybackChannel.longitudinalGId,
        ]);
        expect(controller.matches(handling, available), isTrue);

        await controller.togglePreset(handling, available);

        expect(container.read(playbackChannelsControllerProvider), isEmpty);
        expect(controller.matches(handling, available), isFalse);
      },
    );

    test('a preset stops matching once a channel is toggled off', () async {
      final ProviderContainer container = makeContainer();
      final PlaybackChannelsController controller = container.read(
        playbackChannelsControllerProvider.notifier,
      );
      final PlaybackPreset handling = preset(PlaybackPreset.handlingId);
      await controller.togglePreset(handling, available);

      await toggle(container, PlaybackChannel.builtIns[1], available);

      expect(controller.matches(handling, available), isFalse);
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
