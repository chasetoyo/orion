import 'package:material_ui/material_ui.dart';

import 'rl_backdrop.dart';

/// [Scaffold] with the app backdrop already applied and the Material surface
/// colour cleared, so every screen composes the same way.
class RlScaffold extends StatelessWidget {
  const RlScaffold({
    required this.body,
    this.appBar,
    this.drawer,
    this.bottomBar,
    this.showBackdropLines = false,
    this.resizeToAvoidBottomInset = true,
    this.floatBottomBar = false,
    super.key,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? drawer;
  final Widget? bottomBar;
  final bool showBackdropLines;
  final bool resizeToAvoidBottomInset;

  /// Whether [bottomBar] is a floating capsule that content should scroll
  /// beneath, rather than a docked bar the body stops short of. Only
  /// [RlTabBar] wants this — the action bars other screens pass through
  /// [bottomBar] still dock normally.
  final bool floatBottomBar;

  @override
  Widget build(BuildContext context) {
    return RlBackdrop(
      showLines: showBackdropLines,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        // The tab bar floats as an inset capsule rather than docking to the
        // bottom edge, so the body extends beneath it instead of stopping
        // short.
        extendBody: floatBottomBar,
        drawer: drawer,
        // The drawer is opened from the title bar's menu button; an edge swipe
        // would fight the map and chart gestures on the content screens.
        drawerEnableOpenDragGesture: false,
        appBar: appBar,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: body,
        ),
        bottomNavigationBar: bottomBar,
      ),
    );
  }
}
