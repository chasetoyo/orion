import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/theme/theme_controller.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/settings/application/units_controller.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/widgets/rl_sheet.dart';

late ProviderContainer _container;

Widget _host() {
  return UncontrolledProviderScope(
    container: _container,
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const AppearanceSettingsScreen(),
    ),
  );
}

Future<void> _tapInSheet(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(RlSheet), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _container = ProviderContainer(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
  });

  tearDown(() => _container.dispose());

  testWidgets('picking a theme from the sheet applies it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await _tapInSheet(tester, 'Dark');

    expect(_container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('picking units from the sheet applies them', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Units'));
    await tester.pumpAndSettle();
    await _tapInSheet(tester, 'Metric · km/h, cm, kg');

    expect(_container.read(unitsProvider), UnitSystem.metric);
  });
}
