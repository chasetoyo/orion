import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_spinner.dart';

/// Picks the two laps to lay over each other on the map.
///
/// A spinner rather than two lists of rows: the pair is one decision, and
/// choosing the second lap in a separate sheet would make a driver hold the
/// first in their head while scrolling for it.
///
/// Both wheels list every lap, each over its time. Dropping the first wheel's
/// lap from the second would renumber it as the first one turns, and quietly
/// change a lap the driver had already chosen. The same lap twice is caught at
/// the button instead: a lap laid over itself draws a flat line.
///
/// Only clean, closed racing laps are offered. A comparison against a lap the
/// classifier rejected is measured against traffic or a spin, and the server
/// refuses it anyway.
Future<({int lap, int reference})?> showLapComparisonSheet({
  required BuildContext context,
  required List<StoredLap> laps,
  required int initialLap,
  required int initialReference,
}) async {
  assert(laps.length >= 2, 'a comparison needs two laps to offer');
  final AppStrings strings = context.strings;

  int indexOf(int lapNumber) => laps
      .indexWhere((StoredLap lap) => lap.lapNumber == lapNumber)
      .clamp(0, laps.length - 1);

  RlSpinnerColumn wheel(String heading) => RlSpinnerColumn(
    heading: heading,
    labels: <String>[
      for (final StoredLap lap in laps)
        strings.sessionSummaryLapNumber(lap.lapNumber),
    ],
    details: <String>[
      for (final StoredLap lap in laps) lap.duration?.label ?? '—',
    ],
  );

  final List<int>? picked = await showRlSpinnerSheet(
    context: context,
    title: strings.lapsCompareTitle,
    confirmLabel: strings.deltaAction,
    initialIndices: <int>[indexOf(initialLap), indexOf(initialReference)],
    columnsBuilder: (_) => <RlSpinnerColumn>[
      wheel(strings.lapTimesColumnLap),
      wheel(strings.lapsCompareAgainst),
    ],
    blockedLabel: (List<int> selected) =>
        selected[0] == selected[1] ? strings.lapsCompareSameLap : null,
  );

  if (picked == null) return null;
  return (lap: laps[picked[0]].lapNumber, reference: laps[picked[1]].lapNumber);
}
