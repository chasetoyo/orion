import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/history/presentation/widgets/progress_chart.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/driver_history.dart';

import '../support/session_fixtures.dart';

/// The chart is a painter, so what can be asserted is the readout it drives —
/// which is the part that matters: without it the whole block is a line with
/// no figures on it, which is what a driver complains about.
void main() {
  Widget host(ApiProgress progress) {
    return MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: Scaffold(
        body: SizedBox(width: 400, child: ProgressChart(progress: progress)),
      ),
    );
  }

  final ApiProgress progress = ApiProgress.fromJson(progressJson());

  testWidgets('both axes say what they measure', (WidgetTester tester) async {
    await tester.pumpWidget(host(progress));

    expect(find.text('BEST LAP'), findsOneWidget);
    expect(find.text('SESSION'), findsOneWidget);
  });

  testWidgets('the chart opens on the newest session', (
    WidgetTester tester,
  ) async {
    // Where the driver's pace is now, rather than the start of the history.
    await tester.pumpWidget(host(progress));

    expect(find.text('1:28.412'), findsOneWidget);
  });

  testWidgets('dragging reads out the session under the cursor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(progress));

    final Rect box = tester.getRect(find.byType(CustomPaint).last);
    await tester.dragFrom(
      box.centerRight - const Offset(12, 0),
      Offset(-box.width, 0),
    );
    await tester.pump();

    expect(find.text('1:29.652'), findsOneWidget);
  });

  testWidgets('a single session is a chart, not a crash', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> single = progressJson()
      ..remove('improvement_ms')
      ..['points'] = <Object?>[
        (progressJson()['points']! as List<Object?>).first,
      ];
    await tester.pumpWidget(host(ApiProgress.fromJson(single)));

    expect(tester.takeException(), isNull);
    expect(find.text('1:29.652'), findsOneWidget);
  });
}
