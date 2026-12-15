import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/widgets/rl_button.dart';

void main() {
  testWidgets('darkens while held', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RlButton(label: 'Go', onPressed: () {}),
        ),
      ),
    );

    final Finder scrim = find.byKey(
      const ValueKey<String>('rl-pressable-darken'),
    );
    expect(tester.widget<AnimatedOpacity>(scrim).opacity, 0);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(RlButton)),
    );
    await tester.pump();

    expect(tester.widget<AnimatedOpacity>(scrim).opacity, greaterThan(0));

    await gesture.up();
  });
}
