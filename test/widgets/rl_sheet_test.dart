import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_button.dart';
import 'package:orion/widgets/rl_sheet.dart';

void main() {
  testWidgets('only the newest sheet is visible, and the older one returns', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: RlButton(
              label: 'Open',
              onPressed: () => showRlSheet<void>(
                context: context,
                builder: (BuildContext first) => RlSheet(
                  title: 'First',
                  children: <Widget>[
                    RlButton(
                      label: 'Next',
                      onPressed: () => showRlSheet<void>(
                        context: context,
                        builder: (BuildContext second) => RlSheet(
                          title: 'Second',
                          children: <Widget>[
                            RlButton(
                              label: 'Back',
                              onPressed: () => Navigator.of(second).pop(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('First'), findsNothing);
    expect(find.byType(RlSheet), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
    expect(find.text('First'), findsOneWidget);
  });
}
