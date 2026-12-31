import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/about_settings_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/diagnostics/app_log.dart';
import 'package:orion/services/export/export_providers.dart';
import 'package:orion/services/links/link_providers.dart';

import '../support/fake_app_info_service.dart';
import '../support/fake_file_exporter.dart';
import '../support/fake_link_service.dart';

Widget _host({
  FakeLinkService? links,
  List<Override> overrides = const <Override>[],
}) {
  return ProviderScope(
    overrides: <Override>[
      linkServiceProvider.overrideWithValue(links ?? FakeLinkService()),
      appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
      ...overrides,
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
      'https://perseus-b1d4c.web.app/privacy',
      'https://perseus-b1d4c.web.app/privacy#california',
    ]);
  });

  testWidgets('shares the app log', (WidgetTester tester) async {
    final Directory directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
    final FakeFileExporter exporter = FakeFileExporter();
    await tester.pumpWidget(
      _host(
        overrides: <Override>[
          appLogProvider.overrideWithValue(
            AppLog(directory)..write('Orion: hello'),
          ),
          fileExporterProvider.overrideWithValue(exporter),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Share App Log'), 200);
    await tester.tap(find.text('Share App Log'));
    await tester.pumpAndSettle();

    expect(exporter.shared.single.fileName, 'orion-log.txt');
    expect(exporter.shared.single.contents, contains('Orion: hello'));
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
