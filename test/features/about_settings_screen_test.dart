import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/links/link_providers.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_link_service.dart';

Widget _host({FakeLinkService? links}) {
  return ProviderScope(
    overrides: <Override>[
      linkServiceProvider.overrideWithValue(links ?? FakeLinkService()),
      appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const AboutSettingsScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the app name and version once it loads', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Orion'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Orion'), findsOneWidget);
    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('each row opens its own URL', (WidgetTester tester) async {
    final FakeLinkService links = FakeLinkService();
    await tester.pumpWidget(_host(links: links));
    await tester.pumpAndSettle();

    for (final String label in <String>[
      'Legal Notice',
      'Terms of Service',
      'Privacy Policy',
      'California Privacy Notice',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 200);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(links.opened, hasLength(4));
    expect(links.opened.map((Uri uri) => uri.toString()), <String>[
      'https://example.com/legal-notice',
      'https://example.com/terms',
      'https://example.com/privacy',
      'https://example.com/privacy/california',
    ]);
  });

  testWidgets('a link that fails to open says so', (WidgetTester tester) async {
    await tester.pumpWidget(_host(links: FakeLinkService(succeeds: false)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Legal Notice'), 200);
    await tester.tap(find.text('Legal Notice'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't open that link."), findsOneWidget);
  });
}
