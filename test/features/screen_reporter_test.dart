import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/features/shell/application/screen_reporter.dart';

import '../support/fake_reporting.dart';

MaterialPageRoute<void> _screen(String? name) => MaterialPageRoute<void>(
  settings: RouteSettings(name: name),
  builder: (_) => const SizedBox(),
);

void main() {
  late FakeAnalytics analytics;
  late ScreenReporter reporter;

  setUp(() {
    analytics = FakeAnalytics();
    reporter = ScreenReporter(analytics);
  });

  Future<NavigatorState> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: <NavigatorObserver>[reporter],
        home: const Scaffold(),
      ),
    );
    return tester.state<NavigatorState>(find.byType(Navigator));
  }

  testWidgets('counts each screen, and the one returned to', (
    WidgetTester tester,
  ) async {
    final NavigatorState navigator = await pump(tester);
    reporter.home = 'timer';
    navigator.push(_screen('settings'));
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();

    expect(analytics.screens, <String>['timer', 'settings', 'timer']);
  });

  testWidgets('a tab changed under another screen waits for the way back', (
    WidgetTester tester,
  ) async {
    final NavigatorState navigator = await pump(tester);
    reporter.home = 'tracks';
    navigator.push(_screen('track_detail'));
    await tester.pumpAndSettle();
    reporter.home = 'timer';
    expect(analytics.screens, <String>['tracks', 'track_detail']);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(analytics.screens.last, 'timer');
  });

  testWidgets('a sheet is not a screen', (WidgetTester tester) async {
    final NavigatorState navigator = await pump(tester);
    reporter.home = 'sessions';
    showModalBottomSheet<void>(
      context: navigator.context,
      builder: (_) => const SizedBox(height: 100),
    );
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();

    expect(analytics.screens, <String>['sessions']);
  });

  testWidgets('a replaced screen counts the new one', (
    WidgetTester tester,
  ) async {
    final NavigatorState navigator = await pump(tester);
    reporter.home = 'timer';
    navigator.push(_screen('preflight'));
    await tester.pumpAndSettle();
    navigator.pushReplacement(_screen('stopwatch'));
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();

    expect(analytics.screens, <String>[
      'timer',
      'preflight',
      'stopwatch',
      'timer',
    ]);
  });
}
