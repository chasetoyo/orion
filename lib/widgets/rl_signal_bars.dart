import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// Five bars climbing left to right, [lit] of them in [color].
///
/// Painted rather than drawn from an asset so it takes the link tone it is
/// given and scales with the card it sits in. The unlit bars stay put instead
/// of disappearing: a meter that loses its last two bars on a weak fix would
/// change width, and the thing beside it would move.
class RlSignalBars extends StatelessWidget {
  const RlSignalBars({
    required this.lit,
    required this.color,
    this.semanticLabel,
    super.key,
  });

  /// How many bars are on, 0–[barCount]. Clamped, so a satellite count that
  /// grows past what the meter can show simply fills it.
  final int lit;

  final Color color;
  final String? semanticLabel;

  static const int barCount = 5;
  static const List<double> _heights = <double>[16, 24, 33, 42, 50];
  static const double _barWidth = 8;
  static const double _gap = 5;

  static double get _width => barCount * _barWidth + (barCount - 1) * _gap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: _width,
        height: _heights.last,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (int index, double height) in _heights.indexed) ...[
              if (index > 0) const SizedBox(width: _gap),
              Container(
                width: _barWidth,
                height: height,
                decoration: BoxDecoration(
                  color: index < lit ? color : palette.hairline,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.xs),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
