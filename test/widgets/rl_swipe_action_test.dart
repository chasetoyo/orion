import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/widgets/rl_glyph.dart';
import 'package:orion/widgets/rl_swipe_action.dart';

const Key _card = Key('card');
const double _width = 400;
const EdgeInsets _insets = EdgeInsets.only(left: 16, right: 16, bottom: 12);

Widget _host(Future<bool> Function() onTriggered) => MaterialApp(
  theme: AppTheme.light(),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: _width,
      child: RlSwipeAction(
        actionLabel: 'Delete',
        cardInsets: _insets,
        onTriggered: onTriggered,
        child: const Padding(
          padding: _insets,
          child: SizedBox(key: _card, width: double.infinity, height: 100),
        ),
      ),
    ),
  ),
);

/// The red button, which is in the tree only while the card is aside.
final Finder _button = find.ancestor(
  of: find.byType(RlGlyph),
  matching: find.byWidgetPredicate(
    (Widget w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color == AppColors.deltaSlower,
  ),
);

/// Holds the card [dx] to the left, past the slop a drag needs to start.
Future<TestGesture> _pull(WidgetTester tester, double dx) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(find.byType(RlSwipeAction)),
  );
  await gesture.moveBy(const Offset(-20, 0));
  await gesture.moveBy(Offset(-dx, 0));
  await tester.pump();
  return gesture;
}

void main() {
  testWidgets('the button stretches to fill what the card uncovers', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(() async => false));
    final Rect rest = tester.getRect(find.byKey(_card));
    expect(_button, findsNothing);

    final TestGesture gesture = await _pull(tester, 60);
    final Rect narrow = tester.getRect(_button);
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    final Rect wide = tester.getRect(_button);
    final Rect card = tester.getRect(find.byKey(_card));

    expect(wide.width, moreOrLessEquals(narrow.width + 120));
    expect(wide.right, rest.right);
    // A little slimmer than the card, and centred beside it.
    expect(wide.height, lessThan(rest.height));
    expect(wide.center.dy, rest.center.dy);
    expect(wide.left - card.right, moreOrLessEquals(8));
    expect(find.text('Delete'), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a short pull slides back and asks nothing', (
    WidgetTester tester,
  ) async {
    int asked = 0;
    await tester.pumpWidget(
      _host(() async {
        asked++;
        return false;
      }),
    );
    final Rect rest = tester.getRect(find.byKey(_card));

    final TestGesture gesture = await _pull(tester, 60);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(asked, 0);
    expect(tester.getRect(find.byKey(_card)), rest);
    expect(_button, findsNothing);
  });

  testWidgets('a long pull stands the button in the card until answered no', (
    WidgetTester tester,
  ) async {
    int asked = 0;
    final Completer<bool> answer = Completer<bool>();
    await tester.pumpWidget(
      _host(() {
        asked++;
        return answer.future;
      }),
    );
    final Rect rest = tester.getRect(find.byKey(_card));

    final TestGesture gesture = await _pull(tester, 180);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(tester.getRect(_button).width, rest.width);

    // A second swipe while the first is waiting asks nothing more.
    final TestGesture again = await _pull(tester, 180);
    await again.up();
    await tester.pumpAndSettle();
    expect(asked, 1);

    answer.complete(false);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_card)), rest);
    expect(_button, findsNothing);
  });

  testWidgets('the card stays away once the row is gone', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(() async => true));
    final Rect rest = tester.getRect(find.byKey(_card));

    final TestGesture gesture = await _pull(tester, 180);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.getRect(_button).width, rest.width);
  });

  testWidgets('a quick flick is enough', (WidgetTester tester) async {
    int asked = 0;
    await tester.pumpWidget(
      _host(() async {
        asked++;
        return false;
      }),
    );

    await tester.fling(find.byType(RlSwipeAction), const Offset(-100, 0), 1500);
    await tester.pumpAndSettle();

    expect(asked, 1);
  });

  testWidgets('screen readers get the action by name', (
    WidgetTester tester,
  ) async {
    int asked = 0;
    await tester.pumpWidget(
      _host(() async {
        asked++;
        return false;
      }),
    );

    final Semantics semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(RlSwipeAction),
            matching: find.byType(Semantics),
          )
          .first,
    );
    semantics.properties.customSemanticsActions![const CustomSemanticsAction(
      label: 'Delete',
    )]!();
    await tester.pumpAndSettle();

    expect(asked, 1);
  });
}
