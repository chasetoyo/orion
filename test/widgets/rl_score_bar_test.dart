import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_score_bar.dart';

/// Which half of the row carries the verdict.
///
/// The bar is one chart ink and the number is banded, not the other way round:
/// a length already says how good a score is, so colouring it as well says the
/// same thing twice and leaves a row of them shouting across the card.
void main() {
  final AppPalette palette = AppPalette.light();

  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: child),
  );

  Color? fillColor(WidgetTester tester) {
    // The fill is the only sized box inside the fractional layout; the track
    // behind it is a plain container of the same height.
    final Iterable<Container> containers = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(FractionallySizedBox),
        matching: find.byType(Container),
      ),
    );
    return containers.single.color;
  }

  testWidgets('the fill is chart ink whatever the score', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(const RlScoreBar(label: 'Grip', value: 2.1, fraction: 0.21)),
    );

    expect(fillColor(tester), palette.chartBar);
  });

  testWidgets('the number carries the band', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(const RlScoreBar(label: 'Grip', value: 8.4, fraction: 0.84)),
    );

    final Text value = tester.widget<Text>(find.text('8.4'));
    expect(value.style?.color, palette.scoreHigh);
  });

  testWidgets('an unscored bar draws no fill at all', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        const RlScoreBar.unavailable(label: 'Grip', reason: 'Not scored yet'),
      ),
    );

    // A zero-width fill still paints a rounded cap and reads as a small
    // positive score, which is the one thing the unscored state must not say.
    expect(find.byType(FractionallySizedBox), findsNothing);
    expect(find.text('Not scored yet'), findsOneWidget);
  });
}
