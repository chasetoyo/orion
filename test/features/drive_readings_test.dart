import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_drive_view.dart';
import 'package:orion/features/sessions/presentation/widgets/race_dash.dart';
import 'package:orion/l10n/generated/app_strings.dart';

void main() {
  Future<void> show(WidgetTester tester, List<String> names, {String? other}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 370,
                child: DriveReadings(
                  readings: <DriveReading>[
                    for (final String name in names)
                      (label: name, value: '192', other: other, unit: '°F'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  /// Whether every one of [names] is on screen in full.
  void expectWhole(WidgetTester tester, List<String> names) {
    expect(tester.takeException(), isNull);
    for (final String name in names) {
      final Text text = tester.widget<Text>(find.text(name));
      expect(text.maxLines, isNull);
      expect(text.overflow, isNull);
    }
  }

  // The test font is as wide as it is tall, so these are shorter than the
  // names that wrap on a phone.
  testWidgets('a name of two lines keeps the figures in a row', (
    WidgetTester tester,
  ) async {
    const List<String> names = <String>['Altitude', 'Coolant temp', 'Power'];
    await show(tester, names, other: '188');
    expectWhole(tester, names);
    final List<double> tops = <double>[
      for (int i = 0; i < 3; i++)
        tester.getTopLeft(find.textContaining('192').at(i)).dy,
    ];
    expect(tops.toSet(), hasLength(1));
    expect(find.text('vs 188'), findsNWidgets(3));
  });

  testWidgets('a longer one gives every reading its own row', (
    WidgetTester tester,
  ) async {
    const List<String> names = <String>[
      'Altitude',
      'Calculated boost from manifold pressure and barometric pressure',
      'Exhaust_gas_temperature_bank_1_sensor_2',
    ];
    await show(tester, names, other: '188');
    expectWhole(tester, names);
    final double left = tester.getTopLeft(find.text(names.first)).dx;
    for (final String name in names) {
      expect(tester.getTopLeft(find.text(name)).dx, left);
    }
  });

  group('the dash', () {
    const double width = 370;

    Future<void> showDash(
      WidgetTester tester, {
      required String speed,
      required String revs,
      String? otherSpeed,
      String? otherRevs,
      double height = 164,
      TextScaler scaler = TextScaler.noScaling,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              height: height,
              child: RaceDash(
                speed: (
                  value: speed,
                  other: otherSpeed,
                  unit: 'mph',
                  widest: '119',
                ),
                revs: (
                  reading: (
                    value: revs,
                    other: otherRevs,
                    unit: 'rpm',
                    widest: '12,150',
                  ),
                  bars: const RevBars(at: 5000, top: 12150),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Rect figure(WidgetTester tester, String text) =>
        tester.getRect(find.textContaining(text));

    testWidgets('keeps every figure inside its own space', (
      WidgetTester tester,
    ) async {
      for (final double height in <double>[108, 164]) {
        for (final TextScaler scaler in <TextScaler>[
          TextScaler.noScaling,
          const TextScaler.linear(3),
        ]) {
          await showDash(
            tester,
            speed: '119',
            revs: '12,150',
            otherSpeed: '118',
            otherRevs: '11,922',
            height: height,
            scaler: scaler,
          );
          expect(tester.takeException(), isNull);
          final Rect dash = tester.getRect(find.byType(RaceDash));
          for (final (String text, Key key) in const <(String, Key)>[
            ('119', RaceDash.speedKey),
            ('118', RaceDash.speedKey),
            ('12,150', RaceDash.revsKey),
            ('11,922', RaceDash.revsKey),
          ]) {
            final Rect own = tester.getRect(find.byKey(key));
            final Rect drawn = figure(tester, text);
            expect(drawn.right, lessThanOrEqualTo(own.right + 0.5));
            expect(drawn.left, greaterThanOrEqualTo(own.left - 0.5));
          }
          // Its foot, less the room below the line that no digit uses.
          expect(
            figure(tester, '118').bottom,
            lessThan(dash.bottom + 0.1 * height),
          );
        }
      }
    });

    testWidgets('does not resize the speed as it passes 100', (
      WidgetTester tester,
    ) async {
      await showDash(tester, speed: '99', revs: '900');
      final double before = figure(tester, '99').height;
      await showDash(tester, speed: '100', revs: '1,000');
      expect(figure(tester, '100').height, before);
    });
  });

  test('the bars fill to the most either lap reached', () {
    expect(RevBars.litAt(0, 7000), 0);
    expect(RevBars.litAt(3500, 7000), (RevBars.count / 2).round());
    expect(RevBars.litAt(7000, 7000), RevBars.count);
    expect(RevBars.litAt(9000, 7000), RevBars.count);
    expect(RevBars.litAt(0, 0), 0);
  });

  test('the dash gives a short phone and one without revs more road', () {
    expect(RaceDash.heightIn(300, revs: true), 108);
    expect(RaceDash.heightIn(900, revs: true), 164);
    expect(
      RaceDash.heightIn(500, revs: false),
      lessThan(RaceDash.heightIn(500, revs: true)),
    );
  });
}
