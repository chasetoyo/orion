import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A row that reveals a destructive action when dragged sideways, then springs
/// back and hands the decision to the caller.
///
/// Deliberately **not** [Dismissible]. Dismissible's model is "the gesture
/// removes the row, and `confirmDismiss` may veto it", which puts the row's
/// existence in the widget layer. Here the row's existence belongs to the
/// server: a removal is only real once the API has agreed, and until then the
/// card must not move. So the drag is an *affordance* — it opens a sheet and
/// always releases — and nothing disappears until the list rebuilds without it.
///
/// One drag direction, right-to-left, and no dismissal threshold. There is
/// nothing to reveal on the other side, and a row that can be flung away would
/// promise a deletion this screen cannot guarantee.
class RlSwipeAction extends StatefulWidget {
  const RlSwipeAction({
    required this.child,
    required this.onTriggered,
    required this.actionLabel,
    this.icon = Icons.delete_outline_rounded,
    super.key,
  });

  final Widget child;

  /// Fired once per drag, when the finger lifts past [_triggerFraction].
  final VoidCallback onTriggered;

  /// Announced to screen readers, and shown beside [icon] when there is room.
  final String actionLabel;

  final IconData icon;

  @override
  State<RlSwipeAction> createState() => _RlSwipeActionState();
}

class _RlSwipeActionState extends State<RlSwipeAction>
    with SingleTickerProviderStateMixin {
  /// How far the row can be pulled, in logical pixels.
  static const double _maxDrag = 96;

  /// Fraction of [_maxDrag] the finger must pass to arm the action.
  static const double _triggerFraction = 0.55;

  /// Built eagerly, not `late final`. A lazily-created controller that no one
  /// ever touched would be *constructed* by `dispose`, and `createTicker`
  /// looks up `TickerMode` on an element that is already deactivated by then —
  /// which is every card the user never swiped.
  late final AnimationController _controller;

  double _offset = 0;
  bool _armed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.quick,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      // Leftward only, clamped. Rubber-banding past the limit would suggest
      // a fling-to-delete that this widget deliberately does not offer.
      _offset = (_offset + details.delta.dx).clamp(-_maxDrag, 0.0);
      final bool armed = _offset.abs() >= _maxDrag * _triggerFraction;
      if (armed != _armed) {
        _armed = armed;
        // Ticks the moment the action becomes available, so the driver can
        // feel the commit point without watching the screen.
        if (armed) AppHaptics.selection();
      }
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final bool trigger = _armed;
    _springBack();
    if (trigger) {
      AppHaptics.action();
      widget.onTriggered();
    }
  }

  void _springBack() {
    final double from = _offset;
    _controller
      ..reset()
      ..addListener(_tick)
      ..forward();
    _springFrom = from;
    setState(() => _armed = false);
  }

  double _springFrom = 0;

  void _tick() {
    final double t = AppCurves.standard.transform(_controller.value);
    setState(() => _offset = _springFrom * (1 - t));
    if (_controller.isCompleted) {
      _controller.removeListener(_tick);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double progress = (_offset.abs() / _maxDrag).clamp(0.0, 1.0);

    return Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        // Without this the action is reachable only by a drag, which a screen
        // reader user cannot perform.
        CustomSemanticsAction(label: widget.actionLabel): widget.onTriggered,
      },
      child: GestureDetector(
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: <Widget>[
            // Confined to the strip the row has actually uncovered, rather
            // than filling behind it. A full-width panel would need the row
            // painted opaque on top of it, and a flat rectangle of `canvas`
            // per row is visibly not the page's gradient backdrop — which is
            // exactly what made this list read differently from every other
            // one in the app.
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: _offset.abs(),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerRight,
                  minWidth: _maxDrag,
                  maxWidth: _maxDrag,
                  child: _ActionPanel(
                    icon: widget.icon,
                    label: widget.actionLabel,
                    progress: progress,
                    armed: _armed,
                    palette: palette,
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(_offset, 0),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.icon,
    required this.label,
    required this.progress,
    required this.armed,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final double progress;
  final bool armed;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.10 * progress),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: AnimatedScale(
            // Grows as the action arms, so the commit point is visible as
            // well as felt.
            scale: armed ? 1.0 : 0.85,
            duration: AppDurations.instant,
            curve: AppCurves.standard,
            child: Opacity(
              opacity: progress,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 20, color: palette.danger),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    label,
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.danger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
