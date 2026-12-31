import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../settings/application/units_controller.dart';

/// The turn being driven: what it cost, and how the lap went through it. With
/// a second lap, both are given, each in its own colour.
class TurnPanel extends StatelessWidget {
  const TurnPanel({
    required this.corner,
    required this.onPrevious,
    required this.onNext,
    this.other,
    this.comparing = false,
    this.costMs,
    super.key,
  });

  final ApiLapCorner corner;

  /// The compared lap through the same turn. Null while [comparing] when that
  /// lap was never measured here.
  final ApiLapCorner? other;
  final bool comparing;
  final double? costMs;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? costMs = this.costMs;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: <Widget>[
                    Text(
                      strings.turnNumber(corner.cornerIndex + 1),
                      style: context.typography.titleLarge,
                    ),
                    if (costMs != null) ...<Widget>[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        LapTime.fromMilliseconds(
                          costMs.round(),
                        ).deltaLabel(const LapTime.zero()),
                        style: AppTypography.numeric(
                          size: 20,
                          color: deltaInk(palette, costMs),
                        ),
                      ),
                    ],
                  ],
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
        TurnFacts(corner: corner, other: other, comparing: comparing),
      ],
    );
  }
}

/// How a lap went through a turn: speed in, at the slowest and out, and where
/// it braked. With a second lap, both, each in its own colour.
class TurnFacts extends ConsumerWidget {
  const TurnFacts({
    required this.corner,
    required this.other,
    required this.comparing,
    super.key,
  });

  final ApiLapCorner corner;

  /// See [TurnPanel.other].
  final ApiLapCorner? other;
  final bool comparing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final bool imperial = units == UnitSystem.imperial;
    final String speedUnit = imperial
        ? strings.unitMphShort
        : strings.unitKphShort;

    String speed(double? mph) => switch (mph) {
      null => strings.gpsValueUnknown,
      final double v =>
        '${imperial ? Speed.fromMph(v).wholeMph : Speed.fromMph(v).wholeKph}',
    };
    String braking(double? metres) => switch (metres) {
      null => strings.turnNoBraking,
      final double v =>
        (imperial ? Distance.fromMetres(v).feet : v).round().toString(),
    };
    _Fact fact(
      String label,
      String unit,
      double? Function(ApiLapCorner) read,
      String Function(double?) shown,
    ) {
      final ApiLapCorner? other = this.other;
      final double? own = read(corner);
      final double? against = other == null ? null : read(other);
      return _Fact(
        label: label,
        value: shown(own),
        other: !comparing
            ? null
            : other == null
            ? strings.gpsValueUnknown
            : shown(against),
        // Said once, and not at all beside two words.
        unit: own == null && against == null ? '' : unit,
      );
    }

    return Row(
      children: <Widget>[
        for (final _Fact f in <_Fact>[
          fact(
            strings.turnEntry,
            speedUnit,
            (ApiLapCorner c) => c.entrySpeedMph,
            speed,
          ),
          fact(
            strings.turnSlowest,
            speedUnit,
            (ApiLapCorner c) => c.minSpeedMph,
            speed,
          ),
          fact(
            strings.turnExit,
            speedUnit,
            (ApiLapCorner c) => c.exitSpeedMph,
            speed,
          ),
          fact(
            strings.turnBrakesAt,
            imperial ? strings.unitFeetShort : strings.unitMetresShort,
            (ApiLapCorner c) => c.brakePointM,
            braking,
          ),
        ])
          Expanded(child: f),
      ],
    );
  }
}

/// Green ahead, red behind, and neither for what prints as 0.00.
Color deltaInk(AppPalette palette, double ms) => switch ((ms / 10).round()) {
  0 => palette.inkMuted,
  < 0 => palette.success,
  _ => palette.danger,
};

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    required this.other,
    required this.unit,
  });

  final String label;
  final String value;
  final String? other;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? other = this.other;
    final TextStyle? quiet = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );
    Widget figure(String text, Color color) => Text(
      text,
      style: AppTypography.numeric(
        size: 20,
        color: color,
      ).copyWith(height: 1.2),
    );
    return Semantics(
      container: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: quiet),
            Row(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    figure(value, other == null ? palette.ink : palette.accent),
                    if (other != null) figure(other, palette.compareLap),
                  ],
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(unit, style: quiet),
              ],
            ),
          ],
        ),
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
