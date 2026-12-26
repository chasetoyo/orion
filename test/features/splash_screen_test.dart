import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/features/splash/splash_screen.dart';
import 'package:orion/l10n/generated/app_strings.dart';

void main() {
  late int finished;
  setUp(() => finished = 0);

  Widget app({required bool ready, bool reduceMotion = false}) => MaterialApp(
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: SplashScreen(ready: ready, onFinished: () => finished++),
    ),
  );

  testWidgets('plays to the end even when the app is ready at once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(ready: true));
    await tester.pump(AppDurations.splashAssemble ~/ 2);
    expect(finished, 0);

    await tester.pumpAndSettle();
    expect(finished, 1);
  });

  testWidgets('keeps lapping until the app is ready, then opens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(ready: false));
    await tester.pump();
    await tester.pump(AppDurations.splashAssemble);
    await tester.pump(AppDurations.splashLap * 3.5);
    expect(finished, 0);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(app(ready: true));
    await tester.pumpAndSettle();
    expect(finished, 1);
  });

  testWidgets('holds still under Reduce Motion and still finishes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(ready: false, reduceMotion: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(app(ready: true, reduceMotion: true));
    await tester.pumpAndSettle();
    expect(finished, 1);
  });

  testWidgets('a session already known under Reduce Motion is not held up', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(ready: true, reduceMotion: true));
    await tester.pumpAndSettle();
    expect(finished, 1);
  });
}
