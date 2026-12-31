import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/widgets/drive_dials.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_drive_view.dart';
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

  testWidgets('of three dials, speed is the big one in the middle', (
    WidgetTester tester,
  ) async {
    Future<List<Rect>> dials(List<Key> keys) async {
      Widget? dial(String key) => keys.contains(Key(key))
          ? AspectRatio(aspectRatio: 1, key: Key(key))
          : null;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 370,
              child: DriveDials(
                size: 150,
                comparing: false,
                revs: dial('revs'),
                speed: dial('speed')!,
                load: dial('load'),
              ),
            ),
          ),
        ),
      );
      return <Rect>[
        for (final Key key in keys) tester.getRect(find.byKey(key)),
      ];
    }

    final List<Rect> three = await dials(const <Key>[
      Key('revs'),
      Key('speed'),
      Key('load'),
    ]);
    expect(three[1].width, 150);
    expect(three[0].width, moreOrLessEquals(three[2].width));
    expect(three[0].width, moreOrLessEquals(three[0].height));
    expect(three[0].width, lessThan(three[1].width));
    expect(three[1].center.dx, moreOrLessEquals(400));

    // Without revs the two left are a pair, level and one size.
    final List<Rect> two = await dials(const <Key>[Key('speed'), Key('load')]);
    expect(two[0].size, two[1].size);
    expect(two[0].top, two[1].top);
  });

  test('a gauge has a few figures, and ends on one past the peak', () {
    List<String> revs(double peak) =>
        GaugeScale.past(peak, unit: 1000, counting: 1000).figures;
    expect(revs(7079), <String>['0', '3', '6', '9']);
    expect(revs(9000), <String>['0', '4', '8', '12']);
    expect(revs(5400), <String>['0', '2', '4', '6']);
    expect(revs(15200), <String>['0', '6', '12', '18']);
    expect(revs(0), <String>['0', '1', '2', '3']);
    expect(GaugeScale.past(119.7, unit: 10).figures, <String>[
      '0',
      '40',
      '80',
      '120',
    ]);
  });

  test('the figures round a gauge stay in its box and off its arc', () {
    // The small gauges are revs, of two digits at most, and the big one speed.
    for (final (double side, Size text) in <(double, Size)>[
      (74, const Size(13, 10)),
      (99, const Size(13, 10)),
      (156, const Size(22, 12)),
    ]) {
      final GaugeLayout gauge = GaugeLayout(
        Size.square(side),
        List<Size>.filled(4, text),
      );
      final Rect box = (Offset.zero & Size.square(side)).inflate(0.01);
      expect(gauge.radius, greaterThan(side * 0.4));
      for (final (int i, Rect figure) in gauge.figures.indexed) {
        expect(box.expandToInclude(figure), box);
        final Offset near = Offset(
          gauge.centre.dx.clamp(figure.left, figure.right),
          gauge.centre.dy.clamp(figure.top, figure.bottom),
        );
        expect(
          (near - gauge.centre).distance,
          greaterThan(gauge.radius + gauge.stroke / 2 + 1),
        );
        for (final Rect other in gauge.figures.skip(i + 1)) {
          expect(figure.overlaps(other), isFalse);
        }
      }
    }
  });
}
