import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/grip_directions.dart';
import 'grip_petals.dart';
import 'score_readout.dart';

/// How much grip the car used in each of eight directions, as wedges against
/// the session's peak. Tapping one reads out its number above the wheel, and
/// tapping it again goes back to the peak.
///
/// Opens on the peak of every direction, because that is the figure on the card
/// that leads here.
///
/// The wedges come from the envelope the Control score is computed from, so a
/// short one is the reason the score is low.
class GgPlot extends StatefulWidget {
  const GgPlot({required this.gg, this.peakG, super.key});

  final ApiSessionGg gg;

  /// Overrides the response's own peak, for a screen already showing the
  /// summary's figure.
  final double? peakG;

  @override
  State<GgPlot> createState() => _GgPlotState();
}

class _GgPlotState extends State<GgPlot> {
  static const double _maxSize = 340;

  /// Room outside the rim for the side labels.
  static const double _inset = 26;

  /// Null shows the figure for every direction.
  GripDirection? _picked;

  void _pick(GripDirection direction) {
    AppHaptics.selection();
    setState(() => _picked = direction == _picked ? null : direction);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ApiSessionGg gg = widget.gg;
    final double? peak = widget.peakG ?? gg.measuredPeakG;
    final List<double> reached = gripByDirection(gg.sectors);
    final GripDirection? selected = _picked;
    String figure(double value) =>
        value <= 0 ? '—' : strings.scoreG(value.toStringAsFixed(2));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScoreReadout(
          label: switch (selected) {
            null => strings.ggPeak,
            final GripDirection d when gg.aligned => strings.ggPeakDirection(
              d.name,
            ),
            _ => strings.ggPeakUnaligned,
          },
          value: figure(selected == null ? peak ?? 0 : reached[selected.index]),
          // Not as a share: both are 95th percentiles, of different samples,
          // so one direction can pass the overall figure.
          aside: peak == null || selected == null
              ? null
              : strings.ggPeakOverall(peak.toStringAsFixed(2)),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxSize),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: _Selectable(
                      label: peak == null
                          ? strings.scoreGgDiagramLabelNoPeak
                          : strings.scoreGgDiagramLabel(
                              peak.toStringAsFixed(2),
                            ),
                      selected: selected,
                      describe: (GripDirection? direction) => direction == null
                          ? strings.ggPeak
                          : gg.aligned
                          ? strings.ggDirection(direction.name)
                          : figure(reached[direction.index]),
                      onSelected: _pick,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: GripWheelPainter(
                          reached: reached,
                          peakG: peak,
                          selected: selected,
                          restingAlpha: selected == null ? 0.75 : 0.45,
                          palette: palette,
                          background: palette.canvas,
                          inset: _inset,
                        ),
                      ),
                    ),
                  ),
                  // Without the car's axes the sides have no names.
                  if (gg.aligned) ...<Widget>[
                    _SideLabel(strings.scoreGgAccel, Alignment.topCenter, 0),
                    _SideLabel(strings.scoreGgRight, Alignment.centerRight, 1),
                    _SideLabel(strings.scoreGgBrake, Alignment.bottomCenter, 0),
                    _SideLabel(strings.scoreGgLeft, Alignment.centerLeft, 3),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (!gg.aligned) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(strings.ggNoteUnaligned, style: context.typography.bodySmall),
        ],
      ],
    );
  }
}

/// A side of the wheel, named outside its rim.
class _SideLabel extends StatelessWidget {
  const _SideLabel(this.text, this.alignment, this.quarterTurns);

  final String text;
  final Alignment alignment;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: RotatedBox(
            quarterTurns: quarterTurns,
            child: Text(
              text,
              // The room outside the rim is fixed, so the label can't grow.
              textScaler: TextScaler.noScaling,
              style: context.typography.labelSmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Picks the direction under a tap. A screen reader steps round the circle
/// instead, because eight wedges in one painting are not eight targets to it.
class _Selectable extends StatelessWidget {
  const _Selectable({
    required this.label,
    required this.selected,
    required this.describe,
    required this.onSelected,
    required this.child,
  });

  final String label;
  final GripDirection? selected;

  /// What a screen reader says for a wedge, or for none.
  final String Function(GripDirection?) describe;
  final ValueChanged<GripDirection> onSelected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const List<GripDirection> all = GripDirection.values;
    final int at = selected?.index ?? -1;
    final GripDirection next = all[(at + 1) % all.length];
    final GripDirection previous =
        all[at < 0 ? all.length - 1 : (at - 1) % all.length];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Semantics(
        label: label,
        value: describe(selected),
        increasedValue: describe(next),
        decreasedValue: describe(previous),
        onIncrease: () => onSelected(next),
        onDecrease: () => onSelected(previous),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (TapUpDetails tap) {
            final Offset from =
                tap.localPosition - box.biggest.center(Offset.zero);
            onSelected(directionAtOffset(from.dx, from.dy));
          },
          child: child,
        ),
      ),
    );
  }
}
