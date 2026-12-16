import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_tab_bar.dart';

Widget _host({required int index, bool reduceMotion = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: RlTabBar(
          items: const <RlTabItem>[
            RlTabItem(label: 'Sessions', glyph: RlGlyphs.flag),
            RlTabItem(label: 'Timer', glyph: RlGlyphs.stopwatch),
            RlTabItem(label: 'Tracks', glyph: RlGlyphs.track),
          ],
          currentIndex: index,
          onSelected: (_) {},
        ),
      ),
    ),
  );
}

/// Where the selection pill is actually painted right now.
double _pillLeft(WidgetTester tester) => tester
    .getTopLeft(
      find.descendant(
        of: find.byType(AnimatedPositioned),
        matching: find.byType(DecoratedBox),
      ),
    )
    .dx;

void main() {
  testWidgets('the selection pill slides to the new tab', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(index: 0));
    final double start = _pillLeft(tester);

    await tester.pumpWidget(_host(index: 2));
    await tester.pump(AppDurations.standard ~/ 2);
    final double mid = _pillLeft(tester);

    await tester.pumpAndSettle();
    final double end = _pillLeft(tester);

    expect(end, greaterThan(start));
    expect(mid, greaterThan(start), reason: 'it has left the first tab');
    expect(mid, lessThan(end), reason: 'and is still on its way');
  });

  testWidgets('Reduce Motion makes the pill jump', (WidgetTester tester) async {
    await tester.pumpWidget(_host(index: 0, reduceMotion: true));
    final double start = _pillLeft(tester);

    await tester.pumpWidget(_host(index: 2, reduceMotion: true));
    await tester.pump();

    expect(_pillLeft(tester), greaterThan(start));
    // Already there: settling changes nothing.
    final double landed = _pillLeft(tester);
    await tester.pumpAndSettle();
    expect(_pillLeft(tester), landed);
  });
}
