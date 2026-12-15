import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_spacing.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_card.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('draws a filled, borderless, rounded box around its child', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(const RlCard(child: Text('Inside the card'))),
    );

    expect(find.text('Inside the card'), findsOneWidget);

    final Container container = tester.widget<Container>(
      find.ancestor(
        of: find.text('Inside the card'),
        matching: find.byType(Container),
      ),
    );
    final BoxDecoration decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, isNotNull);
    // The design's cards are flat: the surface step is the separation.
    expect(decoration.border, isNull);
    expect(
      decoration.borderRadius,
      const BorderRadius.all(Radius.circular(AppRadii.xl + 2)),
    );
  });

  testWidgets('defaults to the page gutter on every side', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(const RlCard(child: SizedBox.shrink())));

    final Container container = tester.widget<Container>(
      find.byType(Container),
    );
    expect(container.padding, const EdgeInsets.all(AppSpacing.gutter));
  });
}
