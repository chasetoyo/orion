import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/features/shell/shell_tab.dart';

void main() {
  testWidgets('re-tapping the current tab scrolls it back to the top', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                PrimaryScrollController(
                  controller: ref.watch(
                    shellTabScrollProvider(ShellTab.sessions),
                  ),
                  // No controller of its own, like the tab screens.
                  child: ListView(
                    children: <Widget>[
                      for (int i = 0; i < 50; i++)
                        SizedBox(height: 100, child: Text('row $i')),
                    ],
                  ),
                ),
          ),
        ),
      ),
    );

    final ShellTabController tabs = container.read(shellTabProvider.notifier)
      ..select(ShellTab.sessions);
    final ScrollController scroll = container.read(
      shellTabScrollProvider(ShellTab.sessions),
    )..jumpTo(1200);
    await tester.pump();

    tabs.select(ShellTab.sessions);
    await tester.pumpAndSettle();

    expect(scroll.offset, 0);
    expect(container.read(shellTabProvider), ShellTab.sessions);
  });
}
