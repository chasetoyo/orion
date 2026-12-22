import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/services/glass/liquid_native_glass.dart';
import 'package:orion/services/glass/native_glass.dart';
import 'package:orion/widgets/rl_glass.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_icon_button.dart';
import 'package:orion/widgets/rl_scaffold.dart';
import 'package:orion/widgets/rl_search_field.dart';
import 'package:orion/widgets/rl_segmented.dart';
import 'package:orion/widgets/rl_sheet.dart';
import 'package:orion/widgets/rl_tab_bar.dart';

const Key _surface = Key('native-glass');

/// Stands in for the system material with an ordinary box.
class _FakeGlass implements NativeGlass {
  const _FakeGlass({this.isSupported = true});

  @override
  final bool isSupported;

  @override
  Widget surface({required double cornerRadius, required Color fill}) =>
      const SizedBox.expand(key: _surface);
}

Widget _app(Widget home, {NativeGlass? glass}) => MaterialApp(
  theme: AppTheme.light(),
  builder: (BuildContext context, Widget? child) =>
      RlGlassScope(native: glass, child: child!),
  home: home,
);

RlTabBar _tabBar({ValueChanged<int>? onSelected}) => RlTabBar(
  items: const <RlTabItem>[
    RlTabItem(label: 'Sessions', glyph: RlGlyphs.flag),
    RlTabItem(label: 'Timer', glyph: RlGlyphs.stopwatch),
    RlTabItem(label: 'Tracks', glyph: RlGlyphs.track),
  ],
  currentIndex: 0,
  onSelected: onSelected ?? (_) {},
);

RlSearchField _search() => RlSearchField(
  hint: 'Search',
  value: '',
  onChanged: (_) {},
  clearSemanticLabel: 'Clear',
);

RlSegmented _segmented() => RlSegmented(
  segments: const <RlSegment>[
    RlSegment(label: 'Circuit'),
    RlSegment(label: 'Free drive'),
  ],
  selectedIndex: 0,
  onSelected: (_) {},
);

/// One of everything made of glass, sheets aside.
Widget _chrome({ValueChanged<int>? onTab, VoidCallback? onButton}) => Scaffold(
  body: Column(
    children: <Widget>[
      RlIconButton(
        icon: const RlGlyph(RlGlyphs.close),
        semanticLabel: 'Close',
        onPressed: onButton ?? () {},
      ),
      _search(),
      _segmented(),
    ],
  ),
  bottomNavigationBar: _tabBar(onSelected: onTab),
);

void main() {
  // The host running the tests is never iOS 26, so the iOS variant is the
  // "iPhone without the material" case.
  testWidgets(
    'glass is painted, not blank, where Liquid Glass is missing',
    (WidgetTester tester) async {
      const LiquidNativeGlass glass = LiquidNativeGlass();
      expect(glass.isSupported, isFalse);

      await tester.pumpWidget(_app(_chrome(), glass: glass));

      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(find.text('Sessions'), findsOneWidget);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('native glass replaces the blur, and controls still work', (
    WidgetTester tester,
  ) async {
    int? tab;
    bool pressed = false;
    await tester.pumpWidget(
      _app(
        _chrome(onTab: (int i) => tab = i, onButton: () => pressed = true),
        glass: const _FakeGlass(),
      ),
    );

    // Button, search field, segmented track, tab bar. Not the thumb, which
    // rests on glass already.
    expect(find.byKey(_surface), findsNWidgets(4));
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.tap(find.text('Tracks'));
    await tester.tap(find.byType(RlIconButton));
    await tester.pumpAndSettle();
    expect(tab, 2);
    expect(pressed, isTrue);
  });

  testWidgets('native and painted glass lay content out identically', (
    WidgetTester tester,
  ) async {
    Future<List<Rect>> rects(NativeGlass glass) async {
      await tester.pumpWidget(_app(_chrome(), glass: glass));
      await tester.pumpAndSettle();
      return <Rect>[
        for (final Finder finder in <Finder>[
          find.text('Sessions'),
          find.text('Tracks'),
          find.text('Circuit'),
          find.byType(TextField),
          find.byType(RlSearchField),
          find.byType(RlSegmented),
          find.descendant(
            of: find.byType(RlIconButton),
            matching: find.byType(RlGlyph),
          ),
        ])
          tester.getRect(finder),
      ];
    }

    final List<Rect> painted = await rects(
      const _FakeGlass(isSupported: false),
    );
    expect(await rects(const _FakeGlass()), painted);
  });

  testWidgets('a sheet and the controls in it stay painted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: RlSheet(title: 'Display', children: <Widget>[_segmented()]),
        ),
        glass: const _FakeGlass(),
      ),
    );

    expect(find.byKey(_surface), findsNothing);
    expect(find.byType(BackdropFilter), findsWidgets);
  });

  testWidgets('native glass steps aside for the drawer and keeps its content', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        RlScaffold(
          drawer: const Drawer(),
          body: _search(),
          bottomBar: _tabBar(),
        ),
        glass: const _FakeGlass(),
      ),
    );
    expect(find.byKey(_surface), findsNWidgets(2));
    final State<StatefulWidget> field = tester.state(find.byType(TextField));

    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsNothing);
    expect(tester.state(find.byType(TextField)), same(field));

    tester.state<ScaffoldState>(find.byType(Scaffold)).closeDrawer();
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsNWidgets(2));
    expect(tester.state(find.byType(TextField)), same(field));
  });
}
