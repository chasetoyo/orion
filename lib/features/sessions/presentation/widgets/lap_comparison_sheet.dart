import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_spinner.dart';

/// Picks the two laps to lay over each other on the map.
///
/// A spinner rather than two lists of rows: the pair is one decision, and
/// choosing the second lap in a separate sheet would make a driver hold the
/// first in their head while scrolling for it.
///
/// The second wheel names its own role — *vs lap 5* — so neither column needs
/// a heading, and the second never offers the lap the first has already taken:
/// a lap laid over itself draws a flat line.
///
/// Only clean, closed racing laps are offered. A comparison against a lap the
/// classifier rejected is measured against traffic or a spin, and the server
/// refuses it anyway.
Future<({int lap, int reference})?> showLapComparisonSheet({
  required BuildContext context,
  required List<int> lapNumbers,
  required int initialLap,
  required int initialReference,
}) async {
  assert(lapNumbers.length >= 2, 'a comparison needs two laps to offer');
  final AppStrings strings = context.strings;

  List<int> referencesFor(int lapIndex) => <int>[
    for (int i = 0; i < lapNumbers.length; i++)
      if (i != lapIndex) lapNumbers[i],
  ];

  final int lapIndex = lapNumbers
      .indexOf(initialLap)
      .clamp(0, lapNumbers.length - 1);
  final int referenceIndex = referencesFor(
    lapIndex,
  ).indexOf(initialReference).clamp(0, lapNumbers.length - 2);

  final List<int>? picked = await showRlSpinnerSheet(
    context: context,
    title: strings.lapsCompareTitle,
    confirmLabel: strings.deltaAction,
    initialIndices: <int>[lapIndex, referenceIndex],
    columnsBuilder: (List<int> selected) => <RlSpinnerColumn>[
      RlSpinnerColumn(
        labels: <String>[
          for (final int lap in lapNumbers)
            strings.sessionSummaryLapNumber(lap),
        ],
      ),
      RlSpinnerColumn(
        labels: <String>[
          for (final int lap in referencesFor(selected[0]))
            strings.lapsCompareVersus(lap),
        ],
      ),
    ],
  );

  if (picked == null) return null;
  final List<int> references = referencesFor(picked[0]);
  return (lap: lapNumbers[picked[0]], reference: references[picked[1]]);
}
