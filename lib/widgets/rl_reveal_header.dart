import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';

/// Controls laid over a scroll view that leave as the list scrolls down and
/// return on the first upward movement, wherever in the list that happens.
///
/// Flutter's floating `SliverPersistentHeader` was tried first and did not
/// bring the header back on iOS until the list was back at the top, so the
/// direction is tracked here instead. The scroll view must reserve [band]
/// at its top (see [RlRevealHeader.spacer]) so the controls rest over empty
/// space at offset zero and over the rows anywhere else. Controls paint their
/// own surface, so nothing is drawn behind them.
class RlRevealHeader extends StatefulWidget {
  const RlRevealHeader({
    required this.top,
    required this.height,
    required this.controls,
    required this.child,
    super.key,
  });

  /// Inset around the controls. The band reserved in the list is this plus
  /// the controls' own height.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(
    AppSpacing.gutter,
    AppSpacing.md + AppSpacing.xxs,
    AppSpacing.gutter,
    AppSpacing.sm,
  );

  /// The sliver that holds the controls' place at the top of the list.
  static Widget spacer(double height) =>
      SliverToBoxAdapter(child: SizedBox(height: height + padding.vertical));

  /// Distance from the top of this widget to the controls, i.e. the height of
  /// whatever stays pinned above them.
  final double top;

  /// Height of [controls] themselves, without [padding].
  final double height;

  final Widget controls;

  /// The scroll view.
  final Widget child;

  @override
  State<RlRevealHeader> createState() => _RlRevealHeaderState();
}

class _RlRevealHeaderState extends State<RlRevealHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: AppDurations.quick,
    value: 1,
  );

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _show() {
    if (_reveal.status != AnimationStatus.forward && _reveal.value < 1) {
      _reveal.forward();
    }
  }

  void _hide() {
    if (_reveal.status != AnimationStatus.reverse && _reveal.value > 0) {
      _reveal.reverse();
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final ScrollMetrics m = n.metrics;
    if (m.pixels <= 0) {
      _show();
      return false;
    }
    if (n is! ScrollUpdateNotification) return false;
    final double delta = n.scrollDelta ?? 0;
    // Any upward finger movement brings it back, but the spring-back after
    // bouncing off the bottom is the list moving, not the driver asking.
    if (delta < 0 && n.dragDetails != null && m.pixels <= m.maxScrollExtent) {
      _show();
    } else if (delta > 0 && m.pixels > widget.height) {
      _hide();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.child,
        ),
        Positioned(
          top: widget.top,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _reveal,
            builder: (BuildContext context, Widget? controls) {
              if (_reveal.value == 0) return const SizedBox.shrink();
              final double t = Curves.easeOut.transform(_reveal.value);
              return IgnorePointer(
                ignoring: _reveal.status == AnimationStatus.reverse,
                child: Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, -(1 - t) * 24),
                    child: controls,
                  ),
                ),
              );
            },
            child: Padding(
              padding: RlRevealHeader.padding,
              child: SizedBox(height: widget.height, child: widget.controls),
            ),
          ),
        ),
      ],
    );
  }
}
