import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/devices/presentation/widgets/device_icon_placeholder.dart';

void main() {
  testWidgets('paints at the requested size, in both themes', (
    WidgetTester tester,
  ) async {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Center(child: DeviceIconPlaceholder(size: 48)),
          ),
        ),
      );

      final CustomPaint paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(DeviceIconPlaceholder),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(paint.size, const Size.square(48));
    }
  });
}
