import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_floating_header.dart';

/// A child that reports the height it was actually given.
class _Probe extends StatelessWidget {
  const _Probe({required this.onLayout});

  final ValueChanged<double> onLayout;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        onLayout(constraints.maxHeight);
        return const SizedBox.expand();
      },
    );
  }
}

Widget _host({required double height, required ValueChanged<double> onLayout}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) => CustomScrollView(
          slivers: <Widget>[
            SliverPersistentHeader(
              floating: true,
              delegate: RlFloatingHeaderDelegate(
                height: height,
                vsync: TestVSync(),
                child: _Probe(onLayout: onLayout),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 2000)),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('the child gets the full height it asked for', (
    WidgetTester tester,
  ) async {
    // The regression: the delegate padded its child but reported only the
    // child's height as the extent, so a 46pt search field was laid out in 26
    // and came out visibly squashed — along with the sort chip beside it — on
    // every phone.
    double? given;
    await tester.pumpWidget(
      _host(height: 46, onLayout: (double h) => given = h),
    );
    await tester.pumpAndSettle();

    expect(given, 46);
  });

  testWidgets('the band is the child plus its padding', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(height: 46, onLayout: (_) {}));
    await tester.pumpAndSettle();

    // 8 above and 12 below, from AppSpacing.
    expect(tester.getSize(find.byType(_Probe)).height, 46);
    final RlFloatingHeaderDelegate delegate =
        tester
                .widget<SliverPersistentHeader>(
                  find.byType(SliverPersistentHeader),
                )
                .delegate
            as RlFloatingHeaderDelegate;
    expect(delegate.maxExtent, 46 + 8 + 14);
    // A floating header that could shrink would let the child be squeezed
    // again on the way out.
    expect(delegate.minExtent, delegate.maxExtent);
  });
}
