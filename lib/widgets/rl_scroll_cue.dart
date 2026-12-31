import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A scrolling column with a bar down its right side whenever there is more of
/// it than fits.
///
/// For a panel under something fixed, such as a map, where nothing else about
/// the page suggests the lower half moves. The bar stays up rather than fading
/// after a scroll, because its job is to say so before the first one.
class RlScrollCue extends StatefulWidget {
  const RlScrollCue({
    required this.child,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  State<RlScrollCue> createState() => _RlScrollCueState();
}

class _RlScrollCueState extends State<RlScrollCue> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: _controller,
    thumbVisibility: true,
    // It only shows the way. Taking touches would steal a drag along a graph.
    interactive: false,
    thickness: AppSpacing.xs,
    radius: const Radius.circular(AppRadii.xs),
    crossAxisMargin: AppSpacing.xs,
    mainAxisMargin: AppSpacing.xs,
    thumbColor: context.palette.inkMuted,
    child: SingleChildScrollView(
      controller: _controller,
      padding: widget.padding,
      child: widget.child,
    ),
  );
}
