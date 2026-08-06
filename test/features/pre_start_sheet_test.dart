import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/features/lap_timer/presentation/widgets/pre_start_sheet.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';

/// A live phone and an adapter that is paired but will not answer — the only
/// shape that reaches this sheet at all.
const SessionReadiness _adapterMissing = SessionReadiness(
  gps: ReadySlot(
    kind: ReadySlotKind.gps,
    state: ReadySlotState.ready,
    type: ApiDeviceType.raceBoxMini,
    usesPhone: true,
  ),
  vehicle: ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: ReadySlotState.blocked,
    type: ApiDeviceType.veepeak,
    hardwareId: 'obd-1',
    blocker: ReadyBlocker.deviceUnreachable,
  ),
);

/// Nothing paired for the vehicle at all. Not a warning, and the sheet has to
/// have nothing to say about it.
const SessionReadiness _noAdapterOwned = SessionReadiness(
  gps: ReadySlot(
    kind: ReadySlotKind.gps,
    state: ReadySlotState.ready,
    type: ApiDeviceType.raceBoxMini,
    usesPhone: true,
  ),
  vehicle: ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: ReadySlotState.absent,
    type: ApiDeviceType.veepeak,
  ),
);

Widget _host(SessionReadiness readiness, void Function(PreStartChoice?) sink) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) => Center(
          child: GestureDetector(
            onTap: () async => sink(
              await showPreStartSheet(context: context, readiness: readiness),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('it names the adapter the driver brought and we cannot reach', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_adapterMissing, (PreStartChoice? _) {}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Start without your adapter?'), findsOneWidget);
    expect(find.textContaining('engine channels'), findsOneWidget);
    // GPS is gated at the start button, so it is never something this sheet
    // has an opinion about.
    expect(find.textContaining("phone's GPS"), findsNothing);
  });

  testWidgets('hardware nobody owns is not a warning', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_noAdapterOwned, (PreStartChoice? _) {}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('engine channels'), findsNothing);
  });

  testWidgets('Start anyway returns start', (WidgetTester tester) async {
    PreStartChoice? choice;
    await tester.pumpWidget(
      _host(_adapterMissing, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start anyway'));
    await tester.pumpAndSettle();

    expect(choice, PreStartChoice.start);
  });

  testWidgets('the third button silences as well as starts', (
    WidgetTester tester,
  ) async {
    PreStartChoice? choice;
    await tester.pumpWidget(
      _host(_adapterMissing, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start and stop reminding me'));
    await tester.pumpAndSettle();

    expect(choice, PreStartChoice.startAndSilence);
  });

  testWidgets('the second button goes to the device, not to a scan list', (
    WidgetTester tester,
  ) async {
    PreStartChoice? choice;
    await tester.pumpWidget(
      _host(_adapterMissing, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Check the adapter'));
    await tester.pumpAndSettle();

    expect(choice, PreStartChoice.fix);
  });

  testWidgets('dismissing returns null — not a decision to start', (
    WidgetTester tester,
  ) async {
    PreStartChoice? choice = PreStartChoice.start;
    await tester.pumpWidget(
      _host(_adapterMissing, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Tap the scrim above the sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(choice, isNull);
  });
}
