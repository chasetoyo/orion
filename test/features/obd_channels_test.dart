import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/obd/application/obd_channels_controller.dart';
import 'package:orion/features/obd/presentation/obd_channels_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/bluetooth/device_link.dart';
import 'package:orion/services/obd/obd_channel.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/obd/obd_snapshot.dart';
import 'package:orion/widgets/rl_switch.dart';

import '../support/fake_bluetooth_service.dart';

const ObdChannel boost = ObdChannel(
  name: 'Boost (psi)',
  unit: 'psi',
  mode: 0x22,
  pidHex: '115C',
  byteCount: 2,
  scale: 0.125,
  offset: -48,
);

/// The one vehicle channel [FakeBluetoothService] offers.
final ObdChannel oilTemp =
    FakeBluetoothService().vehicleObdChannels.single.channels.single;

void main() {
  late FakeBluetoothService bluetooth;
  late InMemoryKeyValueStore prefs;

  setUp(() {
    bluetooth = FakeBluetoothService();
    prefs = InMemoryKeyValueStore();
    addTearDown(bluetooth.dispose);
  });

  ProviderContainer makeContainer({String? adapter = 'OBD-1'}) {
    if (adapter != null) {
      prefs.setString(pairedObdAdapterKey, adapter);
    }
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(prefs),
        bluetoothServiceProvider.overrideWithValue(bluetooth),
      ],
    );
    addTearDown(container.dispose);
    // The controller is auto-dispose; a listener keeps it alive across an
    // await exactly as the screen's `watch` does.
    container.listen<ObdChannelsState>(
      obdChannelsControllerProvider,
      (ObdChannelsState? previous, ObdChannelsState next) {},
    );
    return container;
  }

  Widget host() {
    return ProviderScope(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(prefs),
        bluetoothServiceProvider.overrideWithValue(bluetooth),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const ObdChannelsScreen(),
      ),
    );
  }

  /// The controller the pumped screen is actually watching.
  ObdChannelsController controllerOf(WidgetTester tester) =>
      ProviderScope.containerOf(
        tester.element(find.byType(ObdChannelsScreen)),
      ).read(obdChannelsControllerProvider.notifier);

  group('selection', () {
    test('starts with every standard channel', () {
      final ProviderContainer container = makeContainer();
      final ObdChannelsState state = container.read(
        obdChannelsControllerProvider,
      );

      // Pairing an adapter is enough to start logging; nobody should have to
      // visit a settings screen before their first session records anything.
      expect(state.selected, isNotEmpty);
      expect(state.selected, state.catalogue);
    });

    test('toggling writes straight through to storage', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final ObdChannel first = container
          .read(obdChannelsControllerProvider)
          .selected
          .first;

      await controller.toggle(first);

      // No save button: the list is the setting, so leaving the screen can
      // never lose a change.
      final List<ObdChannel>? stored = decodeObdChannels(
        prefs.getString(obdChannelsKey)!,
      );
      expect(stored!.any((ObdChannel c) => c.name == first.name), isFalse);
      expect(
        container.read(obdChannelsControllerProvider).isSelected(first),
        isFalse,
      );
    });

    test('re-selecting restores the catalogue order', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final List<ObdChannel> catalogue = container
          .read(obdChannelsControllerProvider)
          .catalogue;

      await controller.toggle(catalogue.first);
      await controller.toggle(catalogue.first);

      // The row must not jump to the end of the list under the driver's
      // finger.
      expect(
        container.read(obdChannelsControllerProvider).selected.first.name,
        catalogue.first.name,
      );
    });

    test(
      'a custom channel is added and kept apart from the standard ones',
      () async {
        final ProviderContainer container = makeContainer();
        final ObdChannelsController controller = container.read(
          obdChannelsControllerProvider.notifier,
        );

        expect(await controller.upsertCustom(boost), isTrue);

        final ObdChannelsState state = container.read(
          obdChannelsControllerProvider,
        );
        expect(state.custom.map((ObdChannel c) => c.name), <String>[
          'Boost (psi)',
        ]);
        expect(state.isSelected(boost), isTrue);
      },
    );

    test('a duplicate name is refused', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final String taken = container
          .read(obdChannelsControllerProvider)
          .selected
          .first
          .name;

      // The name is the identity and the exported column header, so two
      // channels sharing one would collide in the file.
      final bool added = await controller.upsertCustom(
        ObdChannel(name: taken, unit: '', mode: 0x22, pidHex: '1234'),
      );

      expect(added, isFalse);
      expect(container.read(obdChannelsControllerProvider).custom, isEmpty);
    });

    test('editing a custom channel replaces it in place', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      await controller.upsertCustom(boost);

      const ObdChannel renamed = ObdChannel(
        name: 'Boost (bar)',
        unit: 'bar',
        mode: 0x22,
        pidHex: '115C',
        byteCount: 2,
        scale: 0.00862,
        offset: -3.31,
      );
      expect(
        await controller.upsertCustom(renamed, replacing: boost.name),
        isTrue,
      );

      final List<ObdChannel> custom = container
          .read(obdChannelsControllerProvider)
          .custom;
      expect(custom, hasLength(1));
      expect(custom.single.name, 'Boost (bar)');
    });

    test('removing a custom channel drops it', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      await controller.upsertCustom(boost);

      await controller.removeCustom(boost);

      expect(container.read(obdChannelsControllerProvider).custom, isEmpty);
    });

    test('switching a custom channel off keeps it', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      await controller.upsertCustom(boost);
      await controller.toggleCustom(boost);

      // A new container is a restart.
      final ProviderContainer later = makeContainer();
      final ObdChannelsState state = later.read(obdChannelsControllerProvider);
      expect(state.custom.single, boost);
      expect(state.isCustomSelected(boost), isFalse);
      expect(later.read(obdChannelsProvider), isNot(contains(boost)));

      await later
          .read(obdChannelsControllerProvider.notifier)
          .toggleCustom(boost);
      expect(later.read(obdChannelsProvider), contains(boost));
    });

    test('a name kept by one that is off is still taken', () async {
      final ObdChannelsController controller = makeContainer().read(
        obdChannelsControllerProvider.notifier,
      );
      await controller.upsertCustom(boost);
      await controller.toggleCustom(boost);

      expect(await controller.upsertCustom(boost), isFalse);
    });

    test('a saved list is what the next session polls', () async {
      final ProviderContainer container = makeContainer();
      await container
          .read(obdChannelsControllerProvider.notifier)
          .upsertCustom(boost);

      // The store is mutated in place, so the provider the recorder reads has
      // to be invalidated or it keeps polling the list it first saw.
      expect(
        container
            .read(obdChannelsProvider)
            .any((ObdChannel c) => c.name == 'Boost (psi)'),
        isTrue,
      );
    });
  });

  group('a saved list', () {
    test('picks up a corrected request, and drops what is gone', () async {
      final ObdChannel rpm = bluetooth.standardObdChannels.first;
      final ObdChannel outdated = ObdChannel(
        name: rpm.name,
        unit: rpm.unit,
        mode: 0x21,
        pidHex: '01',
        header: '7E0',
        isStandard: true,
      );
      const ObdChannel gone = ObdChannel(
        name: 'No longer offered',
        unit: 'C',
        mode: 0x21,
        pidHex: '02',
        isStandard: true,
      );
      await saveObdChannels(prefs, <ObdChannel>[outdated, gone, boost]);

      expect(makeContainer().read(obdChannelsProvider), <ObdChannel>[
        rpm,
        boost,
      ]);
    });

    const ObdChannel pedal = ObdChannel(
      name: 'Accelerator Pedal (%)',
      unit: '%',
      mode: 1,
      pidHex: '49',
      isStandard: true,
      sharedOnly: true,
    );

    test('gains the extras once if it predates them', () async {
      final ObdChannel rpm = bluetooth.standardObdChannels.first;
      final List<ObdChannel> catalogue = <ObdChannel>[rpm, pedal];

      expect(withNewExtras(<ObdChannel>[rpm], catalogue), catalogue);
      expect(withNewExtras(catalogue, catalogue), catalogue);
      expect(withNewExtras(const <ObdChannel>[], catalogue), isEmpty);
      expect(
        withNewExtras(const <ObdChannel>[boost], catalogue),
        const <ObdChannel>[boost],
      );

      // Any save from here on knows about them, so a missing one was turned
      // off.
      expect(prefs.getString(obdExtrasOfferedKey), isNull);
      await saveObdChannels(prefs, <ObdChannel>[rpm]);
      expect(prefs.getString(obdExtrasOfferedKey), isNotNull);
    });

    test('keeps which channels are extras', () {
      expect(ObdChannel.fromJson(pedal.toJson()), pedal);
    });
  });

  group('vehicle channels', () {
    test('are off until asked for', () {
      final ObdChannelsState state = makeContainer().read(
        obdChannelsControllerProvider,
      );

      // On by default, every car would be polled for a GR86's PID.
      expect(state.vehicleGroups.single.channels, <ObdChannel>[oilTemp]);
      expect(state.isSelected(oilTemp), isFalse);
    });

    test('survive a reload and a standard channel being toggled', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final ObdChannel rpm = container
          .read(obdChannelsControllerProvider)
          .catalogue
          .first;

      await controller.toggle(oilTemp);
      await controller.toggle(rpm);
      await controller.toggle(rpm);

      // Whole-value equality, so the header and interval are covered too.
      final ObdChannelsState reloaded = makeContainer().read(
        obdChannelsControllerProvider,
      );
      expect(reloaded.selected, contains(oilTemp));
      expect(reloaded.custom, isEmpty);
    });

    test('do not duplicate a custom channel of the same name', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final ObdChannel rpm = container
          .read(obdChannelsControllerProvider)
          .catalogue
          .first;
      final ObdChannel typedIn = ObdChannel(
        name: oilTemp.name,
        unit: 'C',
        mode: 0x21,
        pidHex: '01',
      );

      await controller.upsertCustom(typedIn);
      await controller.toggle(rpm);
      await controller.toggle(rpm);

      expect(
        container
            .read(obdChannelsControllerProvider)
            .selected
            .where((ObdChannel c) => c.name == oilTemp.name),
        <ObdChannel>[typedIn],
      );
    });

    test('never make the count read more on than offered', () {
      final List<ObdChannel> catalogue = bluetooth.standardObdChannels;

      expect(
        offeredObdChannelCount(
          selected: <ObdChannel>[...catalogue, oilTemp],
          catalogue: catalogue,
        ),
        catalogue.length + 1,
      );
    });
  });

  group('screen', () {
    testWidgets('lists every standard channel', (WidgetTester tester) async {
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('RPM'), findsOneWidget);
      expect(find.text('Coolant'), findsOneWidget);
      // One switch per channel, and nothing else on the page carrying one.
      expect(find.byType(RlSwitch), findsNWidgets(3));
    });

    testWidgets('a vehicle channel has its own section, not Custom', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('Toyota GR86 / Subaru BRZ'), findsOneWidget);
      await tester.tap(find.text('Oil temp'));
      await tester.pumpAndSettle();

      expect(controllerOf(tester).state.selected, contains(oilTemp));
      expect(find.text('Oil temp'), findsOneWidget);
      expect(find.text('Custom'), findsNothing);
    });

    testWidgets('a connected adapter puts its live value in the row', (
      WidgetTester tester,
    ) async {
      prefs.setString(pairedObdAdapterKey, 'OBD-1');
      bluetooth.setLink('OBD-1', DeviceLinkState.connected);

      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      bluetooth.obdController.add(
        ObdSnapshot(
          values: const <String, double>{'Engine RPM': 2480.5},
          at: DateTime.utc(2026, 8),
          retired: const <String>['Coolant Temp (C)'],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2481 rpm'), findsOneWidget);
      expect(find.text('No answer'), findsOneWidget);
    });

    testWidgets('a channel the adapter has no time for says so', (
      WidgetTester tester,
    ) async {
      prefs.setString(pairedObdAdapterKey, 'OBD-1');
      bluetooth.setLink('OBD-1', DeviceLinkState.connected);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      bluetooth.obdController.add(
        ObdSnapshot(
          values: const <String, double>{'Engine RPM': 2480.5},
          at: DateTime.utc(2026, 8),
          skipped: <String>[bluetooth.standardObdChannels.last.name],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Adapter too slow'), findsOneWidget);
    });

    testWidgets('tapping a standard row deselects it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('RPM'));
      await tester.pumpAndSettle();

      final List<ObdChannel>? stored = decodeObdChannels(
        prefs.getString(obdChannelsKey)!,
      );
      expect(stored!.any((ObdChannel c) => c.name == 'Engine RPM'), isFalse);
    });

    testWidgets('a custom channel is only deleted from its own sheet', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = const Size(800, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await saveObdChannels(prefs, <ObdChannel>[boost]);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await tester.tap(find.text(boost.name));
      await tester.pumpAndSettle();
      expect(controllerOf(tester).state.selected, isEmpty);
      expect(find.text(boost.name), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Edit ${boost.name}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete channel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this channel?'), findsOneWidget);
      await tester.tap(find.text('Delete channel').last);
      await tester.pumpAndSettle();

      expect(find.text(boost.name), findsNothing);
      expect(find.text('Delete this channel?'), findsNothing);
    });

    testWidgets('an empty selection explains itself', (
      WidgetTester tester,
    ) async {
      await saveObdChannels(prefs, const <ObdChannel>[]);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Pick at least one channel and your next session will log it '
          'alongside your laps.',
        ),
        findsOneWidget,
      );
    });
  });

  group('retired channels', () {
    test('a car that refused a channel last session is remembered', () async {
      await rememberRetiredObdChannels(prefs, <String>['Coolant Temp (C)']);
      final ProviderContainer container = makeContainer();

      final ObdChannelsState state = container.read(
        obdChannelsControllerProvider,
      );
      final ObdChannel maf = state.catalogue.firstWhere(
        (ObdChannel c) => c.name == 'Coolant Temp (C)',
      );
      // Otherwise the only evidence is an empty column in a file opened that
      // evening.
      expect(state.isRetired(maf), isTrue);
    });

    testWidgets('the editor says which channel the car refused', (
      WidgetTester tester,
    ) async {
      await rememberRetiredObdChannels(prefs, <String>['Engine RPM']);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      expect(find.text('No answer'), findsWidgets);
    });
  });

  group('duplicate names', () {
    test('the refusal reaches the screen, not just the return value', () async {
      final ProviderContainer container = makeContainer();
      final ObdChannelsController controller = container.read(
        obdChannelsControllerProvider.notifier,
      );
      final String taken = container
          .read(obdChannelsControllerProvider)
          .selected
          .first
          .name;

      await controller.upsertCustom(
        ObdChannel(name: taken, unit: '', mode: 0x22, pidHex: '1234'),
      );

      // The sheet closes either way, so a bare `false` was invisible.
      expect(
        container.read(obdChannelsControllerProvider).failure,
        isA<DuplicateChannelNameFailure>(),
      );
    });

    testWidgets('and it is shown', (WidgetTester tester) async {
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await controllerOf(tester).upsertCustom(
        const ObdChannel(
          name: 'Engine RPM',
          unit: '',
          mode: 0x22,
          pidHex: '1234',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('A channel already uses that name.'), findsOneWidget);
    });
  });
}
