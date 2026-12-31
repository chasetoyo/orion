import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';

/// A card that slides left under the finger while a solid button, a touch
/// slimmer and rounder than the card, stretches to fill the space it leaves.
///
/// Deliberately **not** [Dismissible]. Dismissible's model is "the gesture
/// removes the row, and `confirmDismiss` may veto it", which puts the row's
/// existence in the widget layer. Here the row's existence belongs to the
/// server: a removal is only real once the API has agreed. So a full swipe
/// only stands the button where the card was and asks [onTriggered]; the card
/// slides back unless the answer is that it is gone, and the row itself leaves
/// when the list rebuilds without it.
///
/// One drag direction, right-to-left. There is nothing to reveal on the other
/// side.
class RlSwipeAction extends StatefulWidget {
  const RlSwipeAction({
    required this.child,
    required this.onTriggered,
    required this.actionLabel,
    this.cardInsets = EdgeInsets.zero,
    this.cardRadius = AppRadii.xl,
    this.glyph = RlGlyphs.trash,
    super.key,
  });

  final Widget child;

  /// Asked once per swipe, when the button has taken the card's place. True
  /// leaves it there, because the row is about to go; false brings the card
  /// back.
  final Future<bool> Function() onTriggered;

  /// The action's name for screen readers. The button itself is only a glyph.
  final String actionLabel;

  /// The space [child] keeps around its card, so the button lines up with the
  /// card rather than with the row.
  final EdgeInsets cardInsets;

  /// The card's corner radius, which the button's is taken from.
  final double cardRadius;

  final RlGlyphs glyph;

  @override
  State<RlSwipeAction> createState() => _RlSwipeActionState();
}

class _RlSwipeActionState extends State<RlSwipeAction>
    with SingleTickerProviderStateMixin {
  /// How much of the row's width must be pulled aside to arm the action.
  static const double _triggerFraction = 1 / 3;

  /// A flick this fast, in logical pixels a second, counts from
  /// [_flingFraction] on.
  static const double _flingVelocity = 700;
  static const double _flingFraction = 0.1;

  /// How much slimmer than the card the button is, above and below, and how
  /// much rounder. Enough to read as a button beside the card rather than as
  /// a second card.
  static const double _trim = AppSpacing.xs + AppSpacing.xxs;
  static const double _extraRadius = AppRadii.md;

  /// How far the card has gone, as a fraction of the row's width.
  ///
  /// Built eagerly, not `late final` with an initializer. A lazily-created
  /// controller that no one ever touched would be *constructed* by `dispose`,
  /// and `createTicker` looks up `TickerMode` on an element that is already
  /// deactivated by then — which is every card the user never swiped.
  late final AnimationController _travel;

  bool _armed = false;

  /// Set from the release until the action is answered, so a second swipe
  /// can't ask twice.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _travel = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double width) {
    if (_busy) return;
    // Assigning also stops a slide back that is still running, so the card
    // can be caught on its way.
    _travel.value -= details.delta.dx / width;
    _setArmed(_travel.value >= _triggerFraction);
  }

  void _setArmed(bool armed) {
    if (armed == _armed) return;
    setState(() => _armed = armed);
    // Ticks the moment the action becomes available, so the driver can feel
    // the commit point without watching the screen.
    if (armed) AppHaptics.selection();
  }

  void _onDragEnd(DragEndDetails details) {
    if (_busy) return;
    final double velocity = details.velocity.pixelsPerSecond.dx;
    final bool flungOpen =
        velocity <= -_flingVelocity && _travel.value >= _flingFraction;
    final bool flungShut = velocity >= _flingVelocity;
    if (flungOpen || (_armed && !flungShut)) {
      AppHaptics.action();
      _trigger();
    } else {
      _slideBack();
    }
  }

  void _slideBack() {
    if (_busy) return;
    _setArmed(false);
    _travel.animateTo(
      0,
      duration: AppDurations.quick,
      curve: AppCurves.standard,
    );
  }

  Future<void> _trigger() async {
    _busy = true;
    _setArmed(true);
    bool gone = false;
    try {
      await _travel.animateTo(
        1,
        duration: AppDurations.quick,
        curve: AppCurves.standard,
      );
      if (!mounted) return;
      gone = await widget.onTriggered();
    } finally {
      if (mounted && !gone) {
        _busy = false;
        _slideBack();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        // Without this the action is reachable only by a drag, which a screen
        // reader user cannot perform.
        CustomSemanticsAction(label: widget.actionLabel): () {
          if (!_busy) _trigger();
        },
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          return GestureDetector(
            onHorizontalDragUpdate: (DragUpdateDetails details) =>
                _onDragUpdate(details, width),
            onHorizontalDragEnd: _onDragEnd,
            onHorizontalDragCancel: _slideBack,
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: _travel,
              child: widget.child,
              builder: (BuildContext context, Widget? child) =>
                  _slid(width, child!),
            ),
          );
        },
      ),
    );
  }

  Widget _slid(double width, Widget child) {
    final double offset = _travel.value * width;
    final EdgeInsets insets = widget.cardInsets;
    // Follows the card's trailing edge at a small gap, and stops where the
    // card began. Only the uncovered strip is painted: a panel behind the row
    // would need the row opaque on top of it, and it isn't.
    final double buttonWidth = math.min(
      offset - AppSpacing.sm,
      width - insets.horizontal,
    );

    return ClipRect(
      // On a tablet the row is narrower than the screen, and the card should
      // leave its column rather than cross the margin.
      clipBehavior: offset > 0 ? Clip.hardEdge : Clip.none,
      child: Stack(
        children: <Widget>[
          if (buttonWidth > 0)
            Positioned(
              top: insets.top + _trim,
              bottom: insets.bottom + _trim,
              right: insets.right,
              width: buttonWidth,
              child: _ActionButton(
                glyph: widget.glyph,
                radius: widget.cardRadius + _extraRadius,
                width: buttonWidth,
                armed: _armed,
              ),
            ),
          Transform.translate(offset: Offset(-offset, 0), child: child),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.glyph,
    required this.radius,
    required this.width,
    required this.armed,
  });

  static const double _glyphSize = 26;

  final RlGlyphs glyph;
  final double radius;
  final double width;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.destructiveFill,
        borderRadius: BorderRadius.all(Radius.circular(radius)),
      ),
      child: Opacity(
        // Arrives with the room for it, rather than squeezed into a sliver.
        opacity: ((width - _glyphSize) / _glyphSize).clamp(0.0, 1.0),
        child: OverflowBox(
          minWidth: _glyphSize,
          maxWidth: math.max(width, _glyphSize),
          child: Center(
            child: AnimatedScale(
              // Grows as the action arms, so the commit point is visible as
              // well as felt.
              scale: armed ? 1.0 : 0.8,
              duration: AppDurations.instant,
              curve: AppCurves.standard,
              child: RlGlyph(
                glyph,
                size: _glyphSize,
                color: palette.onDestructiveFill,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
