import 'dart:ui';

import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../widgets/score_dot_chart.dart';

/// The racing laps as chart dots, the quickest flagged so each screen can
/// colour it its own way.
List<ScoreDotPoint> lapDots(
  List<StoredLap> laps, {
  required AppStrings strings,
  required Color Function(StoredLap lap, bool isBest) colorOf,
}) {
  StoredLap? best;
  for (final StoredLap lap in laps) {
    if (best == null || lap.durationMs! < best.durationMs!) best = lap;
  }
  return <ScoreDotPoint>[
    for (final StoredLap lap in laps)
      ScoreDotPoint(
        milliseconds: lap.durationMs!,
        color: colorOf(lap, identical(lap, best)),
        label: strings.scoreChartLapNumber(lap.lapNumber),
      ),
  ];
}
