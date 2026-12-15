import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/sector_analysis.dart';

/// One sector: what it cost, what each factor scored, and the one line of
/// coaching that follows from the weakest of them.
class SectorVerdictCard extends StatelessWidget {
  const SectorVerdictCard({required this.sector, super.key});

  final SectorVerdict sector;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final SectorFactorScore? weakest = sector.weakest;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: palette.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    strings.analysisSector(sector.index + 1),
                    style: context.typography.titleSmall,
                  ),
                ),
                Text(
                  sector.duration.label,
                  style: AppTypography.numeric(size: 16, color: palette.ink),
                ),
                const SizedBox(width: AppSpacing.sm),
                RlScoreChip(score: sector.score),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            _Delta(deltaMs: sector.deltaMs),
            const SizedBox(height: AppSpacing.md),
            for (final SectorFactorScore factor in sector.factors)
              _FactorRow(
                factor: factor,
                // The weakest factor is what the coaching line below is
                // about, so it is picked out rather than left to be found.
                isFocus: factor.factor == weakest?.factor,
              ),
            if (weakest != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                _coaching(strings, weakest),
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.ink,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The coaching sentence for a factor, keyed on whether it is costing time.
  ///
  /// Copy lives in the ARB and is chosen here rather than in the analysis
  /// layer, which deals in numbers and must not carry English.
  static String _coaching(AppStrings strings, SectorFactorScore factor) {
    final bool behind = factor.hasDelta ? factor.deltaMs > 0 : factor.score < 8;
    final String yours = _value(factor, factor.yours);
    final String reference = _value(factor, factor.reference);

    return switch (factor.factor) {
      SectorFactor.braking =>
        behind
            ? strings.analysisBrakingBehind(yours, reference)
            : strings.analysisBrakingAhead(yours),
      SectorFactor.cornering =>
        behind
            ? strings.analysisCorneringBehind(yours, reference)
            : strings.analysisCorneringAhead(yours),
      SectorFactor.exit =>
        behind
            ? strings.analysisExitBehind(yours, reference)
            : strings.analysisExitAhead(yours),
      SectorFactor.consistency =>
        behind
            ? strings.analysisConsistencyBehind(yours)
            : strings.analysisConsistencyAhead(yours),
      SectorFactor.line =>
        behind
            ? strings.analysisLineBehind(yours)
            : strings.analysisLineAhead(yours),
    };
  }

  /// A factor's measurement, in the unit that factor is measured in.
  static String _value(SectorFactorScore factor, double value) {
    return switch (factor.factor) {
      SectorFactor.braking => value.toStringAsFixed(2),
      SectorFactor.cornering || SectorFactor.exit => '${value.round()} mph',
      SectorFactor.consistency => '${value.toStringAsFixed(1)}%',
      SectorFactor.line => '${value.toStringAsFixed(1)}m',
    };
  }
}

class _Delta extends StatelessWidget {
  const _Delta({required this.deltaMs});

  final int deltaMs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Text(
      LapTime.fromMilliseconds(deltaMs).deltaLabel(const LapTime.zero()),
      style: AppTypography.numeric(
        size: 14,
        color: deltaMs > 0 ? palette.danger : palette.success,
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({required this.factor, required this.isFocus});

  final SectorFactorScore factor;
  final bool isFocus;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _label(strings, factor.factor),
              style: context.typography.bodyMedium?.copyWith(
                color: isFocus ? palette.ink : palette.inkMuted,
                fontWeight: isFocus ? FontWeight.w600 : null,
              ),
            ),
          ),
          if (factor.hasDelta)
            Text(
              LapTime.fromMilliseconds(
                factor.deltaMs,
              ).deltaLabel(const LapTime.zero()),
              style: AppTypography.numeric(
                size: 13,
                color: factor.deltaMs > 0 ? palette.danger : palette.inkFaint,
              ),
            ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(width: 92, child: _ScoreBar(score: factor.score)),
        ],
      ),
    );
  }

  static String _label(AppStrings strings, SectorFactor factor) {
    return switch (factor) {
      SectorFactor.braking => strings.analysisFactorBraking,
      SectorFactor.cornering => strings.analysisFactorCornering,
      SectorFactor.exit => strings.analysisFactorExit,
      SectorFactor.consistency => strings.analysisFactorConsistency,
      SectorFactor.line => strings.analysisFactorLine,
    };
  }
}

/// A factor's score as a filled track — comparable down the column at a
/// glance in a way five separate numbers are not.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tone = score >= 8
        ? palette.scoreHigh
        : score >= 5
        ? palette.scoreMid
        : palette.scoreLow;

    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
      child: Stack(
        children: <Widget>[
          Container(height: 6, color: palette.hairline),
          FractionallySizedBox(
            widthFactor: (score / 10).clamp(0, 1),
            child: Container(height: 6, color: tone),
          ),
        ],
      ),
    );
  }
}
