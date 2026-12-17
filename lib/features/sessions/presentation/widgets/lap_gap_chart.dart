import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_pressable.dart';

/// One row per lap: number, time, a bar, and the gap to the best. The fastest
/// lap has the longest bar, so the lap to beat is the one that stands out.
///
/// The bars run from the best lap to the slowest *regular* lap, so a 0.2s
/// spread and a 3s spread both fill the chart. Out and in laps sit outside
/// that range by nature; they are muted and held to a stub so they can't
/// squash the rest.
///
/// Three looks only: best (green), regular (accent), out or in (muted). Red and
/// green are lap deltas elsewhere in the app, so nothing here borrows red.
class LapGapChart extends StatelessWidget {
  const LapGapChart({
    required this.laps,
    required this.best,
    this.onLapTap,
    this.maxRows,
    super.key,
  });

  final List<StoredLap> laps;
  final StoredLap? best;

  /// Opens a lap. Rows are inert without it.
  final ValueChanged<int>? onLapTap;

  /// Shows only the latest laps past this many. The table behind "All laps"
  /// has the rest.
  final int? maxRows;

  /// Where the slowest regular lap's bar ends, as a share of the track. The
  /// best lap is 1; this keeps the slowest from vanishing.
  static const double _floor = 0.28;

  /// Out and in laps, whatever their time.
  static const double _stub = 0.12;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<StoredLap> closed = laps
        .where((StoredLap lap) => lap.durationMs != null)
        .toList();
    final int cap = maxRows ?? closed.length;
    final List<StoredLap> shown = closed.length > cap
        ? closed.sublist(closed.length - cap)
        : closed;

    final int? bestMs = best?.durationMs;
    final List<int> regular = <int>[
      for (final StoredLap lap in closed)
        if (!_isEdge(lap)) lap.durationMs!,
    ];
    final int slowMs = regular.isEmpty
        ? (bestMs ?? 0)
        : regular.reduce((int a, int b) => a > b ? a : b);

    final TextStyle? muted = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(strings.lapTimesFasterLonger, style: muted),
                  if (shown.length < closed.length)
                    Text(
                      strings.lapTimesLatest(shown.length, closed.length),
                      style: muted,
                    ),
                ],
              ),
            ),
            for (final StoredLap lap in shown)
              _LapRow(
                lap: lap,
                bestMs: bestMs,
                slowMs: slowMs,
                isBest: lap.id == best?.id,
                onTap: onLapTap == null ? null : () => onLapTap!(lap.lapNumber),
              ),
          ],
        ),
      ),
    );
  }
}

/// Out and in laps, which no one races against.
bool _isEdge(StoredLap lap) =>
    lap.isOutLap ||
    lap.quality == LapQuality.out ||
    lap.quality == LapQuality.in_;

class _LapRow extends StatelessWidget {
  const _LapRow({
    required this.lap,
    required this.bestMs,
    required this.slowMs,
    required this.isBest,
    required this.onTap,
  });

  final StoredLap lap;
  final int? bestMs;
  final int slowMs;
  final bool isBest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int duration = lap.durationMs!;
    final int best = bestMs ?? duration;
    final bool edge = _isEdge(lap);

    final int range = slowMs - best;
    final double share = edge
        ? LapGapChart._stub
        : range <= 0
        ? 1
        : (LapGapChart._floor +
                  (1 - LapGapChart._floor) * (slowMs - duration) / range)
              .clamp(LapGapChart._floor, 1.0);

    final Color tone = isBest
        ? palette.success
        : edge
        ? palette.inkMuted.withValues(alpha: 0.35)
        : palette.accent;

    final String trailing = isBest
        ? strings.lapTimesLegendBest
        : lap.quality == LapQuality.in_
        ? strings.lapQualityIn
        : edge
        ? strings.lapQualityOut
        : '+${((duration - best) / 1000).toStringAsFixed(3)}';

    final TextStyle? small = context.typography.labelSmall;
    return RlPressable(
      onPressed: onTap,
      scale: 1,
      highlight: palette.hairline,
      highlightRadius: AppRadii.sm,
      semanticLabel:
          '${lap.lapNumber} ${LapTime.fromMilliseconds(duration).label}',
      child: SizedBox(
        height: 36,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 22,
              child: Text(
                '${lap.lapNumber}',
                textAlign: TextAlign.end,
                style: small?.copyWith(
                  color: isBest ? palette.ink : palette.inkMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 68,
              child: Text(
                LapTime.fromMilliseconds(duration).label,
                style: context.typography.labelMedium?.copyWith(
                  color: edge ? palette.inkMuted : palette.ink,
                  fontWeight: isBest ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: share,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tone,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadii.xs),
                    ),
                  ),
                  child: const SizedBox(height: 18),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 56,
              child: Text(
                trailing,
                textAlign: TextAlign.end,
                style: small?.copyWith(
                  color: isBest ? palette.success : palette.inkMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
