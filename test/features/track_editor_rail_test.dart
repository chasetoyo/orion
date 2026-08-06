import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/layout_draft.dart';
import 'package:orion/features/tracks/presentation/widgets/track_editor_rail.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/widgets/rl_icon_button.dart';

const GeoPoint _a = GeoPoint(latitude: 39.2350, longitude: -77.9720);
const GeoPoint _b = GeoPoint(latitude: 39.2360, longitude: -77.9700);

Widget _host({
  required bool isExpanded,
  LayoutDraft draft = const LayoutDraft(),
  TrackEditorTool tool = TrackEditorTool.start,
  ValueChanged<MarkRef>? onMarkSelected,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    home: Scaffold(
      body: TrackEditorRail(
        draft: draft,
        tool: tool,
        isExpanded: isExpanded,
        onToolChanged: (TrackEditorTool _) {},
        onMarkSelected: onMarkSelected ?? (MarkRef _) {},
        onToggleExpanded: () {},
        onDeleteSelected: () {},
      ),
    ),
  );
}

void main() {
  testWidgets('collapsed, it is four icons and nothing else', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isExpanded: false));

    // Four tools plus the expand toggle.
    expect(find.byType(RlIconButton), findsNWidgets(5));
    expect(find.text('Corners'), findsNothing);
  });

  testWidgets('expanded, each tool shows how many marks it has', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        isExpanded: true,
        draft: const LayoutDraft()
            .placeAt(_a, TrackEditorTool.corners)
            .placeAt(_b, TrackEditorTool.corners),
        tool: TrackEditorTool.corners,
      ),
    );

    expect(find.text('Corners'), findsOneWidget);
    expect(find.text('2 corners'), findsOneWidget);
  });

  testWidgets('the active tool lists its marks, and tapping one selects it', (
    WidgetTester tester,
  ) async {
    // A mark panned off screen has to be reachable some other way, or it
    // cannot be deleted at all.
    MarkRef? selected;
    await tester.pumpWidget(
      _host(
        isExpanded: true,
        draft: const LayoutDraft()
            .placeAt(_a, TrackEditorTool.corners)
            .placeAt(_b, TrackEditorTool.corners),
        tool: TrackEditorTool.corners,
        onMarkSelected: (MarkRef ref) => selected = ref,
      ),
    );

    expect(find.text('Corner 1'), findsOneWidget);
    expect(find.text('Corner 2'), findsOneWidget);

    await tester.tap(find.text('Corner 2'));
    await tester.pump();

    expect(selected, const MarkRef(kind: MarkKind.corner, index: 1));
  });

  testWidgets('only the selected mark offers a delete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        isExpanded: true,
        draft: const LayoutDraft()
            .placeAt(_a, TrackEditorTool.corners)
            .placeAt(_b, TrackEditorTool.corners)
            .selectAt(_b, toleranceMetres: 25),
        tool: TrackEditorTool.corners,
      ),
    );

    expect(find.bySemanticsLabel('Delete mark'), findsOneWidget);
  });
}
