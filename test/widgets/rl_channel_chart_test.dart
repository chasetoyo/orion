import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_channel_chart.dart';

Widget host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: SizedBox(width: 300, height: 160, child: child)),
);

void main() {
  group('series', () {
    test('a series of only nulls has no data', () {
      const RlChannelSeries series = RlChannelSeries(
        label: 'Engine RPM',
        values: <double?>[null, null],
        color: Color(0xFF3D7DD8),
      );
      expect(series.hasData, isFalse);
    });

    test('one real value is enough to count', () {
      const RlChannelSeries series = RlChannelSeries(
        label: 'Engine RPM',
        values: <double?>[null, 3200, null],
        color: Color(0xFF3D7DD8),
      );
      expect(series.hasData, isTrue);
    });
  });

  group('painting', () {
    testWidgets('two series with very different ranges both draw', (
      WidgetTester tester,
    ) async {
      // The reason each series is normalised to itself: on one shared scale a
      // lateral-G trace next to engine RPM would be a flat line on the floor.
      await tester.pumpWidget(
        host(
          const RlChannelChart(
            progress: 0.5,
            series: <RlChannelSeries>[
              RlChannelSeries(
                label: 'Engine RPM',
                values: <double?>[1000, 5000, 3000],
                color: Color(0xFF3D7DD8),
                decimals: 0,
              ),
              RlChannelSeries(
                label: 'Lateral G',
                values: <double?>[0.1, 1.2, 0.4],
                color: Color(0xFFD98B2B),
                decimals: 2,
              ),
            ],
          ),
        ),
      );

      // Each series prints its own extremes as its legend.
      expect(find.byType(RlChannelChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a flat series does not divide by zero', (
      WidgetTester tester,
    ) async {
      // A coolant temperature that held, or a stationary lap's speed.
      await tester.pumpWidget(
        host(
          const RlChannelChart(
            progress: 0.5,
            series: <RlChannelSeries>[
              RlChannelSeries(
                label: 'Coolant',
                values: <double?>[90, 90, 90, 90],
                color: Color(0xFF3D7DD8),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('an all-null series is skipped rather than crashing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const RlChannelChart(
            progress: 0,
            series: <RlChannelSeries>[
              RlChannelSeries(
                label: 'Never answered',
                values: <double?>[null, null, null],
                color: Color(0xFF3D7DD8),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('no series at all still paints the baseline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const RlChannelChart(progress: 0, series: <RlChannelSeries>[])),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('NaN and infinity are ignored, not plotted', (
      WidgetTester tester,
    ) async {
      // A corrupt row must not take the whole chart's range with it.
      await tester.pumpWidget(
        host(
          const RlChannelChart(
            progress: 0.5,
            series: <RlChannelSeries>[
              RlChannelSeries(
                label: 'Corrupt',
                values: <double?>[1, double.nan, double.infinity, 3],
                color: Color(0xFF3D7DD8),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('scrubbing', () {
    testWidgets('a drag reports a position across the plot', (
      WidgetTester tester,
    ) async {
      final List<double> scrubs = <double>[];
      await tester.pumpWidget(
        host(
          RlChannelChart(
            progress: 0,
            onScrub: scrubs.add,
            series: const <RlChannelSeries>[
              RlChannelSeries(
                label: 'Speed',
                values: <double?>[10, 20, 30],
                color: Color(0xFF3D7DD8),
              ),
            ],
          ),
        ),
      );

      await tester.drag(find.byType(RlChannelChart), const Offset(80, 0));
      await tester.pumpAndSettle();

      // The chart doubles as a transport control, which is how every telemetry
      // app a driver has already used behaves.
      expect(scrubs, isNotEmpty);
      expect(scrubs.every((double v) => v >= 0 && v <= 1), isTrue);
    });

    testWidgets('without a handler it is inert', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          const RlChannelChart(
            progress: 0,
            series: <RlChannelSeries>[
              RlChannelSeries(
                label: 'Speed',
                values: <double?>[10, 20],
                color: Color(0xFF3D7DD8),
              ),
            ],
          ),
        ),
      );

      await tester.drag(find.byType(RlChannelChart), const Offset(80, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
