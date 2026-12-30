import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/profile/presentation/profile_editor_screen.dart';
import 'package:orion/features/profile/presentation/profile_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_avatar.dart';
import 'package:orion/widgets/rl_notice.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_auth_service.dart';
import '../support/scripted_http_service.dart';

void main() {
  const String unavailable = 'That username is unavailable';

  Future<void> openNewProfile(
    WidgetTester tester, {
    AppFailure answer = const ServerFailure(statusCode: 500),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authServiceProvider.overrideWithValue(
            FakeAuthService(
              initialUser: const AuthUser(
                id: 'uid-1',
                email: 'casey@example.com',
                isEmailVerified: true,
              ),
            ),
          ),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              <Object?>[],
              routes: <String, Object?>{
                ApiEndpoints.currentUser: <String, Object?>{
                  'id': 'user-uuid',
                  'firebase_auth_id': 'uid-1',
                },
                ApiEndpoints.profileOf('user-uuid'): const NotFoundFailure(),
                ApiEndpoints.profile: answer,
              },
            ),
          ),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();
  }

  Future<void> saveNewProfile(WidgetTester tester, AppFailure answer) async {
    await openNewProfile(tester, answer: answer);

    final Finder fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'apexhunter');
    await tester.enterText(fields.at(1), 'Dale');
    await tester.enterText(fields.at(2), 'Fisher');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileEditorScreen), findsOneWidget);
  }

  testWidgets(
    'a new profile starts on the email initial, then the name typed',
    (WidgetTester tester) async {
      await openNewProfile(tester);
      Finder initials(String text) =>
          find.descendant(of: find.byType(RlAvatar), matching: find.text(text));
      expect(initials('C'), findsOneWidget);

      final Finder fields = find.byType(EditableText);
      await tester.enterText(fields.at(1), 'Dale');
      await tester.pumpAndSettle();
      expect(initials('D'), findsOneWidget);

      await tester.enterText(fields.at(2), 'Fisher');
      await tester.pumpAndSettle();
      expect(initials('DF'), findsOneWidget);

      await tester.enterText(fields.at(1), '');
      await tester.enterText(fields.at(2), '');
      await tester.pumpAndSettle();
      expect(initials('C'), findsOneWidget);
    },
  );

  testWidgets('a taken username says so on the field until it is changed', (
    WidgetTester tester,
  ) async {
    await saveNewProfile(tester, const ServerFailure(statusCode: 409));

    expect(
      find.descendant(
        of: find.byType(RlTextField).first,
        matching: find.text(unavailable),
      ),
      findsOneWidget,
    );
    expect(find.byType(RlNotice), findsNothing);

    await tester.enterText(find.byType(EditableText).first, 'latebraker');
    await tester.pumpAndSettle();
    expect(find.text(unavailable), findsNothing);
  });

  testWidgets('any other failure is still a notice', (
    WidgetTester tester,
  ) async {
    await saveNewProfile(tester, const ServerFailure(statusCode: 500));

    expect(find.byType(RlNotice), findsOneWidget);
    expect(find.text(unavailable), findsNothing);
  });
}
