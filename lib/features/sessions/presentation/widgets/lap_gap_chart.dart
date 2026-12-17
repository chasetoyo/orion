import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_pressable.dart';

/// Each lap's gap to the best, as a bar. Tap a bar to read that lap's time and
/// gap in the header; tap it again, or another, to move or clear the choice.
///
/// Banded by percentage rather than seconds so a long circuit and a kart track
/// read alike; the bar's height saturates at two seconds, where a longer bar
/// would only crush the rest.
///
/// Only the best lap is green. Everything else is the accent at three strengths,
/// so the chart does not borrow red and green, which are lap deltas elsewhere,
/// and does not read as a flag.
class LapGapChart extends StatefulWidget {
  const LapGapChart({required this.laps, required this.best, super.key});

  final List<StoredLap> laps;
  final StoredLap? best;

  static const double barArea = 124;
  static const int _saturationMs = 2000;

  @override
  State<LapGapChart> createState() => _LapGapChartState();
}

class _LapGapChartState extends State<LapGapChart> {
  int? _selected;

  void _toggle(int lapNumber) {
    setState(() => _selected = _selected == lapNumber ? null : lapNumber);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? bestMs = widget.best?.durationMs;

    final List<StoredLap> shown = widget.laps
        .where((StoredLap lap) => lap.durationMs != null)
        .toList();
    final StoredLap? picked = <StoredLap?>[
      for (final StoredLap lap in shown)
        if (lap.lapNumber == _selected) lap,
    ].firstOrNull;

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
            _Readout(lap: picked, bestMs: bestMs),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: LapGapChart.barArea + 24,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final StoredLap lap in shown)
                    Expanded(
                      child: _Bar(
                        lap: lap,
                        bestMs: bestMs,
                        dimmed: _selected != null && _selected != lap.lapNumber,
                        selected: _selected == lap.lapNumber,
                        onTap: () => _toggle(lap.lapNumber),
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
                  color: _tone(palette, _Band.within),
                  label: strings.lapTimesLegendWithin,
                ),
                _Key(
                  color: _tone(palette, _Band.near),
                  label: strings.lapTimesLegendNear,
                ),
                _Key(
                  color: _tone(palette, _Band.far),
                  label: strings.lapTimesLegendFar,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _Band { best, within, near, far }

_Band _bandOf(int gapMs, int bestMs) {
  if (gapMs <= 0) return _Band.best;
  final double percent = gapMs / bestMs * 100;
  if (percent < 0.5) return _Band.within;
  if (percent < 1.5) return _Band.near;
  return _Band.far;
}

Color _tone(AppPalette palette, _Band band) => switch (band) {
  _Band.best => palette.success,
  _Band.within => palette.accent,
  _Band.near => palette.accent.withValues(alpha: 0.6),
  _Band.far => palette.accent.withValues(alpha: 0.35),
};

/// The header line: the chart's title until a bar is chosen, then that lap.
class _Readout extends StatelessWidget {
  const _Readout({required this.lap, required this.bestMs});

  final StoredLap? lap;
  final int? bestMs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredLap? chosen = lap;
    final TextStyle? muted = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );

    if (chosen == null || chosen.durationMs == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(strings.lapTimesGapToBest, style: muted),
          Text(strings.lapTimesGapSaturation, style: muted),
        ],
      );
    }

    final int gap = bestMs == null ? 0 : chosen.durationMs! - bestMs!;
    final TextStyle? strong = context.typography.labelMedium?.copyWith(
      color: palette.ink,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          strings.lapTimesSelected(
            chosen.lapNumber,
            LapTime.fromMilliseconds(chosen.durationMs!).label,
          ),
          style: strong,
        ),
        Text(
          gap <= 0
              ? strings.lapTimesLegendBest
              : '+${(gap / 1000).toStringAsFixed(3)}',
          style: strong,
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.lap,
    required this.bestMs,
    required this.dimmed,
    required this.selected,
    required this.onTap,
  });

  final StoredLap lap;
  final int? bestMs;
  final bool dimmed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int best = bestMs ?? lap.durationMs!;
    final int gapMs = lap.durationMs! - best;
    final double fraction = (gapMs / LapGapChart._saturationMs).clamp(0.0, 1.0);
    final Color tone = _tone(palette, _bandOf(gapMs, best));

    return RlPressable(
      onPressed: onTap,
      scale: 1,
      darkenOnPress: false,
      semanticLabel: context.strings.lapTimesSelected(
        lap.lapNumber,
        LapTime.fromMilliseconds(lap.durationMs!).label,
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: dimmed ? 0.4 : 1,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SizedBox(
                height: LapGapChart.barArea,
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
              '${lap.lapNumber}',
              style: context.typography.labelSmall?.copyWith(
                color: selected ? palette.ink : palette.inkMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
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
