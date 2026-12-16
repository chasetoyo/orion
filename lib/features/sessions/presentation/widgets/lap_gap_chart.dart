import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';

/// Each lap's gap to the best, as a bar.
///
/// Banded by percentage rather than seconds so a long circuit and a kart track
/// read alike; the bar's height saturates at two seconds, where a longer bar
/// would only crush the rest.
class LapGapChart extends StatelessWidget {
  const LapGapChart({required this.laps, required this.best, super.key});

  final List<StoredLap> laps;
  final StoredLap? best;

  static const double _barArea = 124;
  static const int _saturationMs = 2000;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? bestMs = best?.durationMs;

    final List<StoredLap> shown = laps
        .where((StoredLap lap) => lap.durationMs != null)
        .toList();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  strings.lapTimesGapToBest,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
                Text(
                  strings.lapTimesGapSaturation,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: _barArea + 24,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final StoredLap lap in shown)
                    Expanded(
                      child: _Bar(
                        number: lap.lapNumber,
                        gapMs: bestMs == null ? 0 : lap.durationMs! - bestMs,
                        bestMs: bestMs ?? 1,
                        fraction: bestMs == null
                            ? 0
                            : ((lap.durationMs! - bestMs) / _saturationMs)
                                  .clamp(0.0, 1.0),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _Key(color: palette.success, label: strings.lapTimesLegendBest),
                _Key(
                  color: palette.accent,
                  label: strings.lapTimesLegendWithin,
                ),
                _Key(color: palette.ink, label: strings.lapTimesLegendNear),
                _Key(color: palette.danger, label: strings.lapTimesLegendFar),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.number,
    required this.gapMs,
    required this.bestMs,
    required this.fraction,
  });

  final int number;
  final int gapMs;
  final int bestMs;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double percent = gapMs / bestMs * 100;
    final Color tone = gapMs <= 0
        ? palette.success
        : percent < 0.5
        ? palette.accent
        : percent < 1.5
        ? palette.ink
        : palette.danger;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: SizedBox(
            height: LapGapChart._barArea,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: fraction.clamp(0.03, 1.0),
                widthFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tone,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadii.xs),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '$number',
          style: context.typography.labelSmall?.copyWith(
            color: tone,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 8),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    );
  }
}
