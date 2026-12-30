import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scroll_cue.dart';
import '../../application/lap_turns.dart';
import 'turn_panel.dart';

/// What a turn cost against the compared lap, in milliseconds. Null with
/// nothing to go by.
typedef TurnCost = ({int number, double? ms});

/// One turn on its own: where, how fast, and what it cost, with every other
/// turn along the bottom to go to.
class TurnCloseUp extends StatelessWidget {
  const TurnCloseUp({
    required this.turn,
    required this.other,
    required this.comparing,
    required this.costs,
    required this.map,
    required this.legend,
    required this.graph,
    required this.onTurn,
    required this.onPrevious,
    required this.onNext,
    required this.onWhole,
    super.key,
  });

  final LapTurn turn;

  /// The compared lap through it. Null when that lap was never measured here.
  final ApiLapCorner? other;
  final bool comparing;

  /// One for each turn, in lap order.
  final List<TurnCost> costs;
  final Widget map;

  /// What the colours on [map] mean.
  final Widget legend;
  final Widget graph;
  final ValueChanged<int> onTurn;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  /// Goes back to the whole lap.
  final VoidCallback onWhole;

  /// Shorter than this and it scrolls instead.
  static const double _leastHeight = 420;

  @override
  Widget build(BuildContext context) {
    double? costMs;
    for (final TurnCost cost in costs) {
      if (cost.number == turn.number) costMs = cost.ms;
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints panel) => RlScrollCue(
        child: SizedBox(
          height: math.max(_leastHeight, panel.maxHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Title(
                number: turn.number,
                costMs: costMs,
                onPrevious: onPrevious,
                onNext: onNext,
                onWhole: onWhole,
              ),
              Expanded(flex: 4, child: map),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                  vertical: AppSpacing.xs,
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(fit: BoxFit.scaleDown, child: legend),
                ),
              ),
              Expanded(flex: 5, child: graph),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  AppSpacing.md,
                ),
                child: TurnFacts(
                  corner: turn.corner,
                  other: other,
                  comparing: comparing,
                ),
              ),
              TurnCostStrip(
                costs: costs,
                selected: turn.number,
                onTurn: onTurn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({
    required this.number,
    required this.costMs,
    required this.onPrevious,
    required this.onNext,
    required this.onWhole,
  });

  final int number;
  final double? costMs;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onWhole;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? costMs = this.costMs;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: <Widget>[
                  Text(
                    strings.turnNumber(number),
                    style: context.typography.titleLarge,
                  ),
                  if (costMs != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      turnCostLabel(strings, costMs),
                      style: AppTypography.numeric(
                        size: 16,
                        color: deltaInk(palette, costMs),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          RlPressable(
            onPressed: onWhole,
            highlightRadius: AppRadii.sm,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.md,
              ),
              child: Text(
                strings.playbackWholeLap,
                style: context.typography.labelLarge?.copyWith(
                  color: palette.accent,
                ),
              ),
            ),
          ),
          for (final (RlGlyphs glyph, String label, VoidCallback onPressed)
              in <(RlGlyphs, String, VoidCallback)>[
                (RlGlyphs.chevronLeft, strings.turnPrevious, onPrevious),
                (RlGlyphs.chevronRight, strings.turnNext, onNext),
              ])
            RlIconButton.plain(
              icon: RlGlyph(glyph, size: 20, color: palette.ink),
              semanticLabel: label,
              onPressed: onPressed,
            ),
        ],
      ),
    );
  }
}

/// [ms] in words, so it does not rest on its colour.
String turnCostLabel(AppStrings strings, double ms) {
  final int hundredths = (ms / 10).round();
  if (hundredths == 0) return strings.turnCostEven;
  final String seconds = (hundredths.abs() / 100).toStringAsFixed(2);
  return hundredths > 0
      ? strings.turnCostLost(seconds)
      : strings.turnCostGained(seconds);
}

/// Every turn in lap order, with a bar up for time lost in it and down for
/// time gained. A lap on its own has only the numbers.
class TurnCostStrip extends StatelessWidget {
  const TurnCostStrip({
    required this.costs,
    required this.selected,
    required this.onTurn,
    super.key,
  });

  final List<TurnCost> costs;
  final int selected;
  final ValueChanged<int> onTurn;

  static const double _bar = 24;

  /// Narrower than this and the strip scrolls sideways instead.
  static const double _leastWidth = 20;

  /// Two laps that never differ by more than this have short bars.
  static const double _leastScaleMs = 50;

  @override
  Widget build(BuildContext context) {
    final bool hasBars = costs.any((TurnCost c) => c.ms != null);
    double most = _leastScaleMs;
    for (final TurnCost cost in costs) {
      most = math.max(most, cost.ms?.abs() ?? 0);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = math.max(
          _leastWidth,
          (box.maxWidth - AppSpacing.md * 2) / costs.length,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: <Widget>[
              for (final TurnCost cost in costs)
                SizedBox(
                  width: width,
                  child: _TurnBar(
                    cost: cost,
                    height: hasBars ? _bar : 0,
                    share: (cost.ms ?? 0) / most,
                    selected: cost.number == selected,
                    onTap: () => onTurn(cost.number),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TurnBar extends StatelessWidget {
  const _TurnBar({
    required this.cost,
    required this.height,
    required this.share,
    required this.selected,
    required this.onTap,
  });

  final TurnCost cost;

  /// The tallest a bar stands, either way. Zero draws none.
  final double height;

  /// How much of [height] this one takes, below zero for time gained.
  final double share;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? ms = cost.ms;
    return Semantics(
      button: true,
      selected: selected,
      label: <String>[
        strings.turnNumber(cost.number),
        if (ms != null) turnCostLabel(strings, ms),
      ].join(', '),
      excludeSemantics: true,
      child: RlPressable(
        onPressed: onTap,
        highlightRadius: AppRadii.sm,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: selected ? palette.selectedWash : null,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (height > 0) ...<Widget>[
                _half(
                  Alignment.bottomCenter,
                  share > 0 ? share : 0,
                  palette.danger,
                ),
                Container(height: 1, color: palette.inkFaint),
                _half(
                  Alignment.topCenter,
                  share < 0 ? -share : 0,
                  palette.success,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${cost.number}',
                    style: AppTypography.numeric(
                      size: 13,
                      color: selected ? palette.ink : palette.inkMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _half(Alignment from, double share, Color color) => SizedBox(
    height: height,
    child: Align(
      alignment: from,
      child: FractionallySizedBox(
        widthFactor: 0.6,
        heightFactor: share,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
          ),
        ),
      ),
    ),
  );
}
