import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/l10n/generated/app_strings.dart';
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

    await tester.tap(find.byType(Switch));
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
}
