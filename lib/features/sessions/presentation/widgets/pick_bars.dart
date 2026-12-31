import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/lap_scale.dart';
import 'graph_scale.dart';

/// One bar of [PickBars].
typedef PickBar = ({int number, int ms, String semanticLabel});

/// Time lost as a row of numbered bars, one of them picked. Taller lost more.
///
/// The bars share the width until they would be too thin to tap, and scroll
/// from there. The scale beside them stays put.
class PickBars extends StatefulWidget {
  const PickBars({
    required this.bars,
    required this.picked,
    required this.onPick,
    this.barWidth,
    this.height = 96,
    this.pill = false,
    super.key,
  });

  final List<PickBar> bars;

  /// The number of the bar picked.
  final int picked;
  final ValueChanged<int> onPick;

  /// The widest a bar gets. Null fills its share of the row.
  final double? barWidth;

  /// How tall the tallest bar is.
  final double height;

  /// Whether the picked number sits on a pill.
  final bool pill;

  @override
  State<PickBars> createState() => _PickBarsState();
}

class _PickBarsState extends State<PickBars> {
  static const double _narrowest = 20;
  static const double _shortest = 4;

  /// Beside the bars, for the figures on the scale.
  static const double _gutter = 30;

  /// Leaves the cut of a bar that is off the scale above all the others.
  static const double _inScaleShare = 0.75;

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Opens with the picked bar in view.
  ScrollController _scrollFor(double width, double bar) =>
      _scroll ??= ScrollController(
        initialScrollOffset: math.max(
          0,
          math.min(
            widget.bars.indexWhere((PickBar b) => b.number == widget.picked) *
                    bar -
                (width - bar) / 2,
            widget.bars.length * bar - width,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    if (widget.bars.isEmpty) return const SizedBox.shrink();
    final List<int> lost = <int>[for (final PickBar b in widget.bars) b.ms];
    final int top = math.max(1, slowestInScale(lost));
    final double scaled = lost.any((int ms) => ms > top)
        ? widget.height * _inScaleShare
        : widget.height;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double label = scaler.scale(22);

    return CustomPaint(
      painter: _ScalePainter(
        ticks: <(double, String)>[
          for (final int ms in lossTicks(0, top.toDouble(), lines: 3))
            (
              widget.height - ms / top * scaled,
              lossTickLabel(context.strings, ms),
            ),
        ],
        gutter: scaler.scale(_gutter),
        rule: palette.hairline,
        style: graphScaleStyle(context),
        scaler: scaler,
        direction: Directionality.of(context),
      ),
      child: Padding(
        padding: EdgeInsets.only(right: scaler.scale(_gutter)),
        child: _bars(palette, top: top, scaled: scaled, label: label),
      ),
    );
  }

  Widget _bars(
    AppPalette palette, {
    required int top,
    required double scaled,
    required double label,
  }) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double share = box.maxWidth / widget.bars.length;
        final double width = math.max(share, _narrowest);
        final Widget row = Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (final PickBar bar in widget.bars)
              Semantics(
                selected: bar.number == widget.picked,
                child: RlPressable(
                  semanticLabel: bar.semanticLabel,
                  darkenOnPress: false,
                  onPressed: () => widget.onPick(bar.number),
                  child: _Bar(
                    bar: bar,
                    picked: bar.number == widget.picked,
                    width: width,
                    barWidth: widget.barWidth,
                    height: bar.ms > top
                        ? widget.height
                        : math.max(_shortest, bar.ms / top * scaled),
                    isCut: bar.ms > top,
                    tallest: widget.height,
                    label: label,
                    pill: widget.pill,
                    palette: palette,
                  ),
                ),
              ),
          ],
        );
        if (share >= _narrowest) return row;
        return SingleChildScrollView(
          controller: _scrollFor(box.maxWidth, width),
          scrollDirection: Axis.horizontal,
          child: row,
        );
      },
    );
  }
}

/// Lines across behind the bars, each with its time at the right.
class _ScalePainter extends CustomPainter {
  const _ScalePainter({
    required this.ticks,
    required this.gutter,
    required this.rule,
    required this.style,
    required this.scaler,
    required this.direction,
  });

  /// How far down each is, and what it says.
  final List<(double, String)> ticks;
  final double gutter;
  final Color rule;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = rule
      ..strokeWidth = 1;
    for (final (double at, String text) in ticks) {
      canvas.drawLine(Offset(0, at), Offset(size.width - gutter, at), line);
      final TextPainter label = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      label
        ..paint(canvas, Offset(size.width - label.width, at - label.height / 2))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      !listEquals(old.ticks, ticks) ||
      old.gutter != gutter ||
      old.rule != rule ||
      old.style != style ||
      old.scaler != scaler;
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.bar,
    required this.picked,
    required this.width,
    required this.barWidth,
    required this.height,
    required this.isCut,
    required this.tallest,
    required this.label,
    required this.pill,
    required this.palette,
  });

  final PickBar bar;
  final bool picked;
  final double width;
  final double? barWidth;
  final double height;

  /// Whether it goes on past the scale, drawn as a break near its top.
  final bool isCut;
  final double tallest;
  final double label;
  final bool pill;
  final AppPalette palette;

  static const double _tip = 8;
  static const double _cut = 3;

  Widget _piece(double widest, double height) => Container(
    width: math.min(widest, barWidth ?? widest),
    height: height,
    decoration: BoxDecoration(
      color: picked ? palette.danger : palette.dataRest,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final double widest = width - AppSpacing.xs;
    return Container(
      width: width,
      height: tallest + AppSpacing.sm + label,
      // The whole column takes the tap, not only a short bar.
      color: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          if (isCut) ...<Widget>[
            _piece(widest, _tip),
            const SizedBox(height: _cut),
          ],
          _piece(widest, isCut ? height - _tip - _cut : height),
          const SizedBox(height: AppSpacing.sm),
          Container(
            height: label,
            constraints: BoxConstraints(minWidth: math.min(label, width)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: picked && pill ? palette.quietFill : null,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.pill),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${bar.number}',
                style: context.typography.labelSmall?.copyWith(
                  fontSize: 12,
                  letterSpacing: 0,
                  color: picked ? palette.ink : palette.inkMuted,
                  fontWeight: picked ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
