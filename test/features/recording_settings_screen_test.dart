import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/application/start_warning_preference.dart';
import 'package:orion/features/settings/presentation/recording_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';

Widget _host(InMemoryKeyValueStore store) {
  return ProviderScope(
    overrides: <Override>[keyValueStoreProvider.overrideWithValue(store)],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const RecordingSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('an unset preference reads as on', (WidgetTester tester) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isTrue);
  });

  testWidgets('turning it off persists and survives a rebuild', (
    WidgetTester tester,
  ) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Warn before starting'));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isFalse);
    expect(store.getBool('lapTimer.warnBeforeStart'), isFalse);
  });

  testWidgets('a stored false is read back on build', (
    WidgetTester tester,
  ) async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await store.setBool('lapTimer.warnBeforeStart', value: false);

    await tester.pumpWidget(_host(store));
    await tester.pumpAndSettle();

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(RecordingSettingsScreen)),
    );
    expect(container.read(warnBeforeStartProvider), isFalse);
  });

  testWidgets('it leads on to the OBD channels', (WidgetTester tester) async {
    await tester.pumpWidget(_host(InMemoryKeyValueStore()));
    await tester.pumpAndSettle();

    expect(find.text('Engine channels'), findsOneWidget);
  });
}
