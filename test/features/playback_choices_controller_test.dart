import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_choices_controller.dart';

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
  const String session = 'session-a';
  const List<String> handlingIds = <String>[
    PlaybackChannel.speedId,
    PlaybackChannel.lateralGId,
    PlaybackChannel.longitudinalGId,
  ];

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  PlaybackChoicesController controller([String id = session]) =>
      container.read(playbackChoicesProvider(id).notifier);
  PlaybackChoices choices([String id = session]) =>
      container.read(playbackChoicesProvider(id));

  /// What the custom menu does: edit the graphs on screen, then apply them.
  void toggle(PlaybackChannel channel) => controller().show(
    toggledGraphs(<String>[
      for (final PlaybackChannel c in controller().shown(available)) c.id,
    ], channel.id),
    available,
  );

  group('a session', () {
    test('opens on Drive and Handling, coloured by speed', () {
      expect(choices().tab, PlaybackTab.drive);
      expect(choices().mapChannel, PlaybackChannel.speedId);
      expect(<String>[
        for (final PlaybackChannel c in controller().shown(available)) c.id,
      ], handlingIds);
    });

    test('keeps what was changed, and leaves the others alone', () {
      final PlaybackChoices untouched = choices('session-b');
      controller()
        ..showTab(PlaybackTab.graphs)
        ..setMapChannel(playbackMapPace)
        ..show(<String>['Engine RPM'], available);

      expect(choices().tab, PlaybackTab.graphs);
      expect(choices().mapChannel, playbackMapPace);
      expect(choices().graphs, <String>['Engine RPM']);
      expect(choices('session-b'), untouched);
    });

    test('can go back to colouring by braking', () {
      controller().setMapChannel(null);
      expect(choices().mapChannel, isNull);
    });
  });

  group('graph selection', () {
    setUp(
      () => controller().show(<String>[PlaybackChannel.speedId], available),
    );

    test('a new channel goes to the bottom, and comes off again', () {
      toggle(rpm);
      // The graphs already up keep their places.
      expect(choices().graphs, <String>[PlaybackChannel.speedId, 'Engine RPM']);
      toggle(rpm);
      expect(choices().graphs, <String>[PlaybackChannel.speedId]);
    });

    test('reorder moves a graph, and keeps one this lap lacks', () {
      controller()
        ..show(<String>[PlaybackChannel.speedId, 'Engine RPM'], available)
        ..reorder(<String>[PlaybackChannel.altitudeId]);
      expect(choices().graphs, <String>[
        PlaybackChannel.altitudeId,
        PlaybackChannel.speedId,
        'Engine RPM',
      ]);
    });

    test('a fourth channel is not added', () {
      toggle(PlaybackChannel.builtIns[1]);
      toggle(PlaybackChannel.builtIns[2]);
      toggle(rpm);
      expect(choices().graphs, <String>[
        PlaybackChannel.speedId,
        PlaybackChannel.longitudinalGId,
        PlaybackChannel.lateralGId,
      ]);
    });

    test('an edit keeps a channel only another lap has', () {
      toggle(rpm);
      controller().show(<String>[
        PlaybackChannel.altitudeId,
      ], PlaybackChannel.builtIns);
      expect(choices().graphs, <String>[
        PlaybackChannel.altitudeId,
        'Engine RPM',
      ]);
    });

    test('the last graph can be turned off, and stays off', () {
      toggle(PlaybackChannel.builtIns.first);
      expect(choices().graphs, isEmpty);
      expect(controller().shown(available), isEmpty);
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

    test('a preset replaces the selection, and a second tap clears it', () {
      final PlaybackPreset handling = preset(PlaybackPreset.handlingId);
      controller().show(<String>['Engine RPM'], available);

      controller().togglePreset(handling, available);
      expect(choices().graphs, handlingIds);
      expect(controller().matches(handling, available), isTrue);

      controller().togglePreset(handling, available);
      expect(choices().graphs, isEmpty);
      expect(controller().matches(handling, available), isFalse);
    });

    test('a preset stops matching once a channel is toggled off', () {
      final PlaybackPreset handling = preset(PlaybackPreset.handlingId);
      expect(controller().matches(handling, available), isTrue);
      toggle(PlaybackChannel.builtIns[1]);
      expect(controller().matches(handling, available), isFalse);
    });
  });
}
