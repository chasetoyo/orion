import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/widgets/rl_switch.dart';
import 'package:orion/widgets/rl_switch_row.dart';

Widget _host({required bool value, required ValueChanged<bool> onChanged}) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    home: Scaffold(
      body: RlSwitchRow(
        label: 'Warn before starting',
        subtitle: 'When hardware is missing',
        value: value,
        onChanged: onChanged,
      ),
    ),
  );
}

List<String> _recordHaptics(WidgetTester tester) {
  final List<String> haptics = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return haptics;
}

void main() {
  testWidgets('renders its label and subtitle and reports a toggle', (
    WidgetTester tester,
  ) async {
    bool? reported;
    await tester.pumpWidget(
      _host(value: false, onChanged: (bool next) => reported = next),
    );
    await tester.pumpAndSettle();

    expect(find.text('Warn before starting'), findsOneWidget);
    expect(find.text('When hardware is missing'), findsOneWidget);

    await tester.tap(find.byType(RlSwitch));
    await tester.pumpAndSettle();

    expect(reported, isTrue);
  });

  testWidgets('tapping the label toggles too', (WidgetTester tester) async {
    bool? reported;
    await tester.pumpWidget(
      _host(value: true, onChanged: (bool next) => reported = next),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Warn before starting'));
    await tester.pumpAndSettle();

    expect(reported, isFalse);
  });

  testWidgets('a tap on the switch ticks once, like the rest of the row', (
    WidgetTester tester,
  ) async {
    final List<String> haptics = _recordHaptics(tester);
    await tester.pumpWidget(_host(value: false, onChanged: (bool _) {}));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RlSwitch));
    await tester.pumpAndSettle();

    expect(haptics, <String>['HapticFeedbackType.selectionClick']);
  });

  testWidgets('sliding the switch across changes it once', (
    WidgetTester tester,
  ) async {
    final List<bool> reported = <bool>[];
    await tester.pumpWidget(_host(value: false, onChanged: reported.add));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(RlSwitch), const Offset(60, 0));
    await tester.pumpAndSettle();

    expect(reported, <bool>[true]);
  });

  testWidgets('sliding it the way it already is changes nothing', (
    WidgetTester tester,
  ) async {
    final List<bool> reported = <bool>[];
    await tester.pumpWidget(_host(value: true, onChanged: reported.add));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(RlSwitch), const Offset(60, 0));
    await tester.pumpAndSettle();

    expect(reported, isEmpty);
  });
}
