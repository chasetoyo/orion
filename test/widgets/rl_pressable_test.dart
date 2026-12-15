import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/widgets/rl_pressable.dart';

void main() {
  final Finder scrim = find.byKey(
    const ValueKey<String>('rl-pressable-darken'),
  );

  testWidgets('darkens the child while held when darkenOnPress is true', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RlPressable(
          onPressed: () {},
          child: Container(width: 100, height: 40, color: Colors.blue),
        ),
      ),
    );

    expect(tester.widget<AnimatedOpacity>(scrim).opacity, 0);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(RlPressable)),
    );
    await tester.pump();

    expect(tester.widget<AnimatedOpacity>(scrim).opacity, greaterThan(0));

    await gesture.up();
    await tester.pump();

    expect(tester.widget<AnimatedOpacity>(scrim).opacity, 0);
  });

  testWidgets('paints no darken scrim when darkenOnPress is false', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RlPressable(
          onPressed: () {},
          darkenOnPress: false,
          child: Container(width: 100, height: 40, color: Colors.blue),
        ),
      ),
    );

    expect(scrim, findsNothing);
  });
}
