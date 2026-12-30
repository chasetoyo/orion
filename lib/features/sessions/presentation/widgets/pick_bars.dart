import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/lap_scale.dart';

/// One bar of [PickBars].
typedef PickBar = ({int number, int ms, String semanticLabel});

/// Time lost as a row of numbered bars, one of them picked. Taller lost more.
///
/// The bars share the width until they would be too thin to tap, and scroll
/// from there.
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
  static const double _narrowest = 22;
  static const double _shortest = 4;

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
    final double label = MediaQuery.textScalerOf(context).scale(22);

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
