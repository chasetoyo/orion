import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/privacy_settings_screen.dart';
import 'package:orion/features/shell/application/reported_user.dart';
import 'package:orion/features/shell/presentation/usage_consent_gate.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/analytics/analytics_providers.dart';
import 'package:orion/services/analytics/usage_sharing_controller.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/diagnostics/crash_reporter.dart';
import 'package:orion/widgets/rl_switch.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_reporting.dart';

void main() {
  const String question = 'Help improve Orion?';
  late InMemoryKeyValueStore store;
  late FakeAnalytics analytics;
  late FakeCrashReporter crashes;

  setUp(() {
    store = InMemoryKeyValueStore();
    analytics = FakeAnalytics();
    crashes = FakeCrashReporter();
  });

  Future<void> open(
    WidgetTester tester, {
    Widget home = const UsageConsentGate(child: Text('the app')),
    bool canReport = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          keyValueStoreProvider.overrideWithValue(store),
          analyticsProvider.overrideWithValue(analytics),
          crashReporterProvider.overrideWithValue(crashes),
          canReportUsageProvider.overrideWithValue(canReport),
          authServiceProvider.overrideWithValue(
            FakeAuthService(
              initialUser: const AuthUser(
                id: 'uid-1',
                email: 'casey@example.com',
                isEmailVerified: true,
              ),
            ),
          ),
        ],
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            ref.watch(reportedUserProvider);
            return child!;
          },
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppStrings.localizationsDelegates,
            supportedLocales: AppStrings.supportedLocales,
            home: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nothing is collected until the driver allows it', (
    WidgetTester tester,
  ) async {
    await open(tester);
    expect(find.text(question), findsOneWidget);
    expect(find.text('the app'), findsNothing);
    expect(analytics.enabled, isFalse);
    expect(crashes.enabled, isFalse);
    expect(analytics.users, isEmpty);
    expect(crashes.users, isEmpty);

    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(find.text('the app'), findsOneWidget);
    expect(analytics.enabled, isTrue);
    expect(crashes.enabled, isTrue);
    expect(analytics.users, <String>['uid-1']);
    expect(crashes.users, <String>['uid-1']);
    expect(store.getBool(UsageSharingController.storageKey), isTrue);
  });

  testWidgets('a no is kept and not asked about again', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    expect(analytics.enabled, isFalse);
    expect(crashes.enabled, isFalse);

    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.text(question), findsNothing);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets("a build that can't report doesn't ask", (
    WidgetTester tester,
  ) async {
    await open(tester, canReport: false);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets('the switch in Settings changes the answer', (
    WidgetTester tester,
  ) async {
    await store.setBool(UsageSharingController.storageKey, value: true);
    await open(tester, home: const PrivacySettingsScreen());
    expect(tester.widget<RlSwitch>(find.byType(RlSwitch)).value, isTrue);

    await tester.tap(find.text('Share usage and crash reports'));
    await tester.pumpAndSettle();
    expect(analytics.enabled, isFalse);
    expect(crashes.enabled, isFalse);
    expect(store.getBool(UsageSharingController.storageKey), isFalse);
  });
}
