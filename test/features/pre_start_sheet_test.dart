import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/application/session_readiness.dart';
import 'package:orion/features/lap_timer/presentation/widgets/pre_start_sheet.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_device.dart';

const SessionReadiness _barePhone = SessionReadiness(
  gps: ReadySlot(
    kind: ReadySlotKind.gps,
    state: ReadySlotState.degraded,
    type: ApiDeviceType.raceBoxMini,
  ),
  vehicle: ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: ReadySlotState.missing,
    type: ApiDeviceType.veepeak,
  ),
);

const SessionReadiness _gpsOnly = SessionReadiness(
  gps: ReadySlot(
    kind: ReadySlotKind.gps,
    state: ReadySlotState.ready,
    type: ApiDeviceType.raceBoxMini,
    hardwareId: 'rb-1',
  ),
  vehicle: ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: ReadySlotState.missing,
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
  testWidgets('it names both problems for a bare phone', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_barePhone, (PreStartChoice? _) {}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Start without your hardware?'), findsOneWidget);
    expect(find.textContaining('phone'), findsOneWidget);
    expect(find.textContaining('engine channels'), findsOneWidget);
  });

  testWidgets('it names only the real problem when GPS is fine', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_gpsOnly, (PreStartChoice? _) {}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('engine channels'), findsOneWidget);
    expect(find.textContaining("phone's GPS"), findsNothing);
  });

  testWidgets('Start anyway returns start', (WidgetTester tester) async {
    PreStartChoice? choice;
    await tester.pumpWidget(
      _host(_barePhone, (PreStartChoice? value) => choice = value),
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
      _host(_barePhone, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start and stop reminding me'));
    await tester.pumpAndSettle();

    expect(choice, PreStartChoice.startAndSilence);
  });

  testWidgets('Pair a device returns pair', (WidgetTester tester) async {
    PreStartChoice? choice;
    await tester.pumpWidget(
      _host(_barePhone, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pair a device'));
    await tester.pumpAndSettle();

    expect(choice, PreStartChoice.pair);
  });

  testWidgets('dismissing returns null — not a decision to start', (
    WidgetTester tester,
  ) async {
    PreStartChoice? choice = PreStartChoice.start;
    await tester.pumpWidget(
      _host(_barePhone, (PreStartChoice? value) => choice = value),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Tap the scrim above the sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(choice, isNull);
  });
}
