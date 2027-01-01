import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/session_insights_providers.dart';
import '../../application/sessions_providers.dart';
import 'compared_lap.dart';

/// Both laps' time through each segment, and who won it. Nothing on a layout
/// with nothing to divide it.
class ComparisonSplits extends ConsumerWidget {
  const ComparisonSplits({
    required this.lap,
    required this.other,
    required this.otherName,
    super.key,
  });

  final LapKey lap;

  /// The compared lap. The picker only offers laps of the same layout, so the
  /// two share their segments.
  final LapKey other;
  final ComparedLap otherName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Map<int, LapTime> timesOf(LapKey key) => <int, LapTime>{
      for (final ApiLapSegment s
          in ref
                  .watch(sessionSegmentsProvider(key.sessionId))
                  .valueOrNull
                  ?.byLap[key.lapNumber] ??
              const <ApiLapSegment>[])
        s.segmentIndex: LapTime.fromMilliseconds(s.durationMs),
    };
    final Map<int, LapTime> against = timesOf(other);
    final List<(int, LapTime, LapTime)> rows = <(int, LapTime, LapTime)>[
      for (final MapEntry<int, LapTime> own in timesOf(lap).entries)
        if (against[own.key] case final LapTime reference)
          (own.key, own.value, reference),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? head = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );
    Text figure(String text, Color color) =>
        Text(text, style: AppTypography.numeric(size: 14, color: color));

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        children: <Widget>[
          _Line(
            cells: <Widget>[
              const SizedBox.shrink(),
              Text(strings.sessionSummaryLapNumber(lap.lapNumber), style: head),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(otherName.lap, style: head),
                  if (otherName.date case final String date)
                    Text(date, style: head),
                ],
              ),
              Text(strings.lapPlaybackGap, style: head),
            ],
          ),
          for (final (int index, LapTime own, LapTime reference) in rows)
            _Line(
              cells: <Widget>[
                Text(
                  strings.lapsSplitsSegment(index + 1),
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
                figure(own.shortLabel, palette.accent),
                figure(reference.shortLabel, palette.compareLap),
                figure(
                  own.deltaLabel(reference),
                  // Judged on what is printed, so 0.00 never wears a colour.
                  switch ((own.differenceTo(reference) / 10).round()) {
                    0 => palette.inkMuted,
                    < 0 => palette.success,
                    _ => palette.danger,
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.cells});

  final List<Widget> cells;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Row(
      children: <Widget>[
        for (int i = 0; i < cells.length; i++)
          Expanded(
            flex: i == 0 ? 1 : 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
              child: cells[i],
            ),
          ),
      ],
    ),
  );
}
