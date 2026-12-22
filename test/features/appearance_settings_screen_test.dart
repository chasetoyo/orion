import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/theme/color_safe_controller.dart';
import 'package:orion/core/theme/theme_controller.dart';
import 'package:orion/core/units/measurements.dart';
import 'package:orion/features/settings/application/units_controller.dart';
import 'package:orion/features/settings/presentation/appearance_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';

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

void main() {
  setUp(() {
    _container = ProviderContainer(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
  });

  tearDown(() => _container.dispose());

  testWidgets('picking a theme row applies it', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    // The choices sit on the page itself, not behind a row and a sheet.
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(_container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('picking a units row applies them', (WidgetTester tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Metric'));
    await tester.pumpAndSettle();

    expect(_container.read(unitsProvider), UnitSystem.metric);
  });

  testWidgets('the colorblind switch turns the setting on', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Colorblind-friendly colors'));
    await tester.pumpAndSettle();

    expect(_container.read(colorSafeProvider), isTrue);
    expect(
      _container
          .read(keyValueStoreProvider)
          .getBool(ColorSafeController.storageKey),
      isTrue,
    );
  });
}
