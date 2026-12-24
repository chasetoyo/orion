import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';

/// A tab's frame: a fixed [header] (the title row), and below it a scroll view
/// with controls laid over it that leave as the list scrolls down and return
/// when the driver scrolls back up, wherever in the list that happens.
///
/// The header lives outside the scroll view on purpose. As a pinned sliver it
/// stayed put while scrolling but still rode the rubber-band at the top,
/// sliding down under the controls. Out here only the rows can move.
///
/// Flutter's floating `SliverPersistentHeader` was tried first and did not
/// bring the header back on iOS until the list was back at the top, so the
/// direction is tracked here instead. The scroll view must reserve [band]
/// at its top (see [RlRevealHeader.spacer]) so the controls rest over empty
/// space at offset zero and over the rows anywhere else. Controls paint their
/// own surface, so nothing is drawn behind them.
class RlRevealHeader extends StatefulWidget {
  const RlRevealHeader({
    required this.header,
    required this.headerHeight,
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

  /// The strip at the top of the list that controls of [height] rest over.
  static double band(double height) => height + padding.vertical;

  /// The sliver that holds the controls' place at the top of the list.
  static Widget spacer(double height) =>
      SliverToBoxAdapter(child: SizedBox(height: band(height)));

  /// The fixed title row. Left unpainted so the screen backdrop shows through.
  final Widget header;

  /// Height of [header].
  final double headerHeight;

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
    duration: AppDurations.standard,
    value: 1,
  );

  /// Signed distance scrolled in the current direction. The controls only
  /// change state once this passes a threshold, so a wobbling finger or the
  /// tail of a fling cannot make them flash in and out.
  double _travel = 0;

  static const double _hideAfter = 36;
  static const double _showAfter = 1;

  /// How far below the title the list fades in.
  static const double _fade = AppSpacing.xl;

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
    if (n is ScrollStartNotification) _travel = 0;
    if (m.pixels <= 0) {
      _travel = 0;
      _show();
      return false;
    }
    if (n is! ScrollUpdateNotification) return false;
    // Rubber-banding past either end is the list springing, not the driver
    // asking for anything.
    if (m.pixels > m.maxScrollExtent) return false;
    final double delta = n.scrollDelta ?? 0;
    if (delta == 0) return false;
    if (delta.sign != _travel.sign) _travel = 0;
    _travel += delta;
    if (_travel < -_showAfter && n.dragDetails != null) {
      _show();
    } else if (_travel > _hideAfter && m.pixels > widget.height) {
      _hide();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        // Unpainted: the list is clipped below this row, so nothing passes
        // under it, and the screen's own backdrop shows through unbroken.
        SizedBox(
          height: widget.headerHeight,
          width: double.infinity,
          child: Align(alignment: Alignment.topCenter, child: widget.header),
        ),
        Expanded(
          // Stack only clips layout overflow, not a translated child, so the
          // slide needs its own clip to tuck under the title.
          child: ClipRect(
            child: Stack(
              children: <Widget>[
                NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  // Rows dissolve into the title area instead of being sliced
                  // by the clip. A mask rather than a painted gradient,
                  // because the backdrop behind is itself a gradient and no
                  // single colour would match it.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (Rect bounds) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const <Color>[
                        Color(0x00FFFFFF),
                        Color(0xFFFFFFFF),
                      ],
                      stops: <double>[0, _fade / bounds.height],
                    ).createShader(bounds),
                    child: widget.child,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: _reveal,
                    builder: (BuildContext context, Widget? controls) {
                      if (_reveal.value == 0) return const SizedBox.shrink();
                      // Slides, never fades: the controls paint their own
                      // surface, and while they were translucent the rows
                      // behind them showed through mid-animation. Fully out
                      // they sit above the list's top edge, which clips them,
                      // so they tuck in under the title.
                      final double t = Curves.easeOutCubic.transform(
                        _reveal.value,
                      );
                      return IgnorePointer(
                        ignoring: _reveal.status == AnimationStatus.reverse,
                        child: Transform.translate(
                          offset: Offset(
                            0,
                            -(1 - t) * RlRevealHeader.band(widget.height),
                          ),
                          child: controls,
                        ),
                      );
                    },
                    child: Padding(
                      padding: RlRevealHeader.padding,
                      child: SizedBox(
                        height: widget.height,
                        child: widget.controls,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
