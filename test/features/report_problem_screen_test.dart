import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/settings/presentation/report_problem_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/problem_reports_api.dart';
import 'package:orion/services/app_info/app_info_providers.dart';
import 'package:orion/services/diagnostics/app_log.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_app_info_service.dart';
import '../support/scripted_http_service.dart';

void main() {
  late ScriptedHttpService http;

  Future<void> open(WidgetTester tester, List<Object?> answers) async {
    final Directory directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
    http = ScriptedHttpService(answers);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          httpServiceProvider.overrideWithValue(http),
          appInfoServiceProvider.overrideWithValue(const FakeAppInfoService()),
          appLogProvider.overrideWithValue(
            AppLog(directory)..write('Orion: hello'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const ReportProblemScreen(),
        ),
      ),
    );
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
  }

  Map<Object?, Object?> body(int index) =>
      http.writes[index].body! as Map<Object?, Object?>;

  testWidgets('sends the note with the log, then says it arrived', (
    WidgetTester tester,
  ) async {
    await open(tester, <Object?>[null]);
    await tester.enterText(find.byType(TextField), ' No GPS\nall day ');
    await send(tester);

    expect(http.paths, <String>['/api/v1/me/problem-reports']);
    expect(http.gzipped, <bool>[true]);
    expect(body(0)['message'], 'No GPS\nall day');
    expect(body(0)['app_version'], '1.2.3+45');
    expect(body(0)['platform'], startsWith(Platform.operatingSystem));
    expect(body(0)['log'], contains('Orion: hello'));
    expect(
      body(0)['id'],
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
          r'[0-9a-f]{12}$',
        ),
      ),
    );
    expect(find.text('Thanks. We have your report.'), findsOneWidget);
    expect(find.text('Send report'), findsNothing);
  });

  testWidgets('a retry is the same report, an edited note is a new one', (
    WidgetTester tester,
  ) async {
    await open(tester, <Object?>[
      const NetworkFailure(),
      const NetworkFailure(),
      null,
    ]);
    await tester.enterText(find.byType(TextField), 'No GPS');
    await send(tester);
    expect(
      find.text('No connection. Check your network and try again.'),
      findsOneWidget,
    );
    await send(tester);
    expect(body(1)['id'], body(0)['id']);

    await tester.enterText(find.byType(TextField), 'No GPS, no OBD');
    await send(tester);
    expect(body(2)['id'], isNot(body(0)['id']));
    expect(find.text('Thanks. We have your report.'), findsOneWidget);
  });

  testWidgets('an empty note goes nowhere', (WidgetTester tester) async {
    await open(tester, <Object?>[]);
    await tester.enterText(find.byType(TextField), '  ');
    await send(tester);

    expect(http.paths, isEmpty);
    expect(find.text('Tell us what went wrong first.'), findsOneWidget);
  });

  test('sends the end of a long log, without NUL bytes', () {
    final Object? log = ProblemReport(
      id: 'id',
      message: 'm',
      appVersion: 'v',
      platform: 'p',
      log: 'old${'x' * ProblemReport.maxLogLength}\u0000new',
    ).toJson()['log'];

    expect(log, hasLength(ProblemReport.maxLogLength));
    expect(log, endsWith('xnew'));
  });
}
