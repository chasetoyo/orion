import 'package:flutter/material.dart';
// FloatingHeaderSnapConfiguration lives in rendering and isn't re-exported by
// material — it is normally reached only through SliverAppBar.
import 'package:flutter/rendering.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A header that gets out of the way as you scroll down and returns the moment
/// you scroll back up.
///
/// This is a [SliverPersistentHeaderDelegate] rather than a `SliverAppBar`.
/// `SliverAppBar` is the same mechanism wrapped in Material app-bar chrome —
/// title layout, leading button, elevation, tint — none of which is wanted
/// here, and all of which the house rules keep out of feature code. Using the
/// delegate directly gives the floating behaviour and nothing else.
///
/// Wrap in `SliverPersistentHeader(floating: true, delegate: …)`.
class RlFloatingHeaderDelegate extends SliverPersistentHeaderDelegate {
  RlFloatingHeaderDelegate({
    required this.child,
    required this.height,
    required this.vsync,
  });

  final Widget child;

  /// Height of [child] itself. The padding around it is added on top — see
  /// [maxExtent].
  final double height;

  /// The inset around [child]. Named rather than inlined because the extent
  /// has to add it back: a sliver header's extent is the whole band, padding
  /// included, and the child gets whatever is left.
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppSpacing.gutter,
    AppSpacing.sm,
    AppSpacing.gutter,
    AppSpacing.md,
  );

  /// Drives the snap animation. A floating header with a [snapConfiguration]
  /// silently refuses to come back without one — the base class returns null,
  /// which is why this is required rather than optional.
  @override
  final TickerProvider vsync;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final AppPalette palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas,
        // The rule only appears once content has scrolled beneath, so the
        // header reads as part of the page until it needs to separate.
        border: Border(
          bottom: BorderSide(
            color: overlapsContent || shrinkOffset > 0
                ? palette.hairline
                : Colors.transparent,
          ),
        ),
      ),
      child: Padding(padding: _padding, child: child),
    );
  }

  /// [height] plus the padding, because a sliver header's extent is the whole
  /// band. Returning just [height] was silently crushing the child: the search
  /// field asks for 46pt and was handed 26, so it and the sort chip beside it
  /// came out squeezed on every phone.
  @override
  double get maxExtent => height + _padding.vertical;

  @override
  double get minExtent => maxExtent;

  /// Without this the header follows the finger and can sit half-shown. With
  /// it, releasing snaps it fully in or fully out.
  @override
  FloatingHeaderSnapConfiguration? get snapConfiguration =>
      FloatingHeaderSnapConfiguration(
        curve: Curves.easeOut,
        duration: AppDurations.quick,
      );

  @override
  bool shouldRebuild(RlFloatingHeaderDelegate oldDelegate) =>
      oldDelegate.child != child ||
      oldDelegate.height != height ||
      oldDelegate.vsync != vsync;
}
