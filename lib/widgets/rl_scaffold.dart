import 'package:material_ui/material_ui.dart';

import 'rl_backdrop.dart';
import 'rl_glass.dart';

/// [Scaffold] with the app backdrop already applied and the Material surface
/// colour cleared, so every screen composes the same way.
class RlScaffold extends StatefulWidget {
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
  State<RlScaffold> createState() => _RlScaffoldState();
}

class _RlScaffoldState extends State<RlScaffold> {
  /// Native glass steps aside while the drawer covers it. It hides itself
  /// under a pushed route, but a drawer is not a route, and the material's
  /// shadow and highlights can show through the drawer's edge.
  bool _drawerOpen = false;

  @override
  Widget build(BuildContext context) {
    final Widget scaffold = RlBackdrop(
      showLines: widget.showBackdropLines,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
        // The tab bar floats as an inset capsule rather than docking to the
        // bottom edge, so the body extends beneath it instead of stopping
        // short.
        extendBody: widget.floatBottomBar,
        drawer: widget.drawer,
        onDrawerChanged: (bool isOpen) => setState(() => _drawerOpen = isOpen),
        appBar: widget.appBar,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: widget.body,
        ),
        bottomNavigationBar: widget.bottomBar,
      ),
    );
    if (widget.drawer == null) return scaffold;

    return RlGlassScope(
      native: _drawerOpen ? null : RlGlassScope.nativeOf(context),
      child: scaffold,
    );
  }
}
