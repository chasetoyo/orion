import 'package:material_ui/material_ui.dart';

import '../core/localization/strings_context.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';
import 'rl_pressable.dart';

/// A scrolling column that says when there is more of it.
///
/// For a panel under something fixed, such as a map, where nothing else about
/// the page suggests the lower half moves. The bottom edge fades while there is
/// more below, and a pill offers the way down until the driver has scrolled.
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
  static const double _fade = 40;

  final ScrollController _controller = ScrollController();
  bool _moreBelow = false;
  bool _atTop = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// [depth] is above zero for a list inside this one.
  bool _read(ScrollMetrics metrics, int depth) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    // A sliver of overflow is not worth pointing at.
    final bool moreBelow = metrics.extentAfter > AppSpacing.sm;
    final bool atTop = metrics.extentBefore <= AppSpacing.sm;
    if (moreBelow != _moreBelow || atTop != _atTop) {
      setState(() {
        _moreBelow = moreBelow;
        _atTop = atTop;
      });
    }
    return false;
  }

  void _down() {
    final ScrollPosition position = _controller.position;
    final double to = (position.pixels + position.viewportDimension * 0.8)
        .clamp(0, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(to);
    } else {
      position.animateTo(
        to,
        duration: AppDurations.standard,
        curve: AppCurves.standard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool offer = _moreBelow && _atTop;
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (ScrollMetricsNotification n) =>
              _read(n.metrics, n.depth),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (ScrollUpdateNotification n) =>
                _read(n.metrics, n.depth),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (Rect box) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.black,
                  _moreBelow ? Colors.transparent : Colors.black,
                ],
                stops: <double>[(1 - _fade / box.height).clamp(0.0, 1.0), 1],
              ).createShader(box),
              child: SingleChildScrollView(
                controller: _controller,
                padding: widget.padding,
                child: widget.child,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: !offer,
            child: ExcludeSemantics(
              excluding: !offer,
              child: AnimatedOpacity(
                opacity: offer ? 1 : 0,
                duration: AppDurations.quick,
                child: Center(child: _Pill(onPressed: _down)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String label = context.strings.scrollForMore;
    return RlPressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Padding(
        // Part of the target, not of the pill.
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceRaised,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadii.pill),
            ),
            border: Border.all(color: palette.hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs + AppSpacing.xxs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(label, style: context.typography.labelMedium),
                const SizedBox(width: AppSpacing.xs),
                RlGlyph(RlGlyphs.chevronDown, size: 14, color: palette.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
