import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';

/// Centres its child and stops it growing past [AppSpacing.readableWidth].
///
/// On a phone this is a no-op — the constraint is wider than the screen — so it
/// costs nothing to wrap a body in it. On a tablet, a foldable, or a phone in
/// landscape it is the difference between a designed column and a row of text
/// with a hundred points of nothing in the middle.
///
/// Wrap the *content*, not the scroll view: the scrollbar and the pull-to-
/// refresh gesture should still span the full width.
class RlPageWidth extends StatelessWidget {
  const RlPageWidth({required this.child, this.maxWidth, super.key});

  final Widget child;

  /// Defaults to [AppSpacing.readableWidth].
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? AppSpacing.readableWidth,
        ),
        child: child,
      ),
    );
  }
}

/// The sliver form of [RlPageWidth], for bodies built as a [CustomScrollView].
///
/// [SliverConstrainedCrossAxis] alone would pin the content to the left edge,
/// so this pairs it with [SliverCrossAxisGroup] padding to keep the column
/// centred the way the box version does.
class RlSliverPageWidth extends StatelessWidget {
  const RlSliverPageWidth({required this.sliver, this.maxWidth, super.key});

  final Widget sliver;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final double limit = maxWidth ?? AppSpacing.readableWidth;
    final double width = MediaQuery.sizeOf(context).width;
    if (width <= limit) return sliver;

    final double inset = (width - limit) / 2;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: sliver,
    );
  }
}
