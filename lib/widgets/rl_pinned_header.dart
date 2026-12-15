import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A header that stays at the top of a list while the content scrolls under
/// it, such as a tab's title.
///
/// It is painted with the canvas, because the rows pass beneath it. Unlike
/// [RlFloatingHeaderDelegate] it never leaves, so only the controls below it
/// have to come and go.
class RlPinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  const RlPinnedHeaderDelegate({required this.child, required this.height});

  final Widget child;
  final double height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: context.palette.canvas,
      child: Align(alignment: Alignment.topCenter, child: child),
    );
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(RlPinnedHeaderDelegate oldDelegate) =>
      oldDelegate.child != child || oldDelegate.height != height;
}
