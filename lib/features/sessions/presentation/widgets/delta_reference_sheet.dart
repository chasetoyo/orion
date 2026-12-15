import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/session_delta_controller.dart';

/// Chooses what a lap is compared against.
///
/// The personal-best row is given equal billing with the session best on
/// purpose: it is the comparison a single-session file browser structurally
/// cannot make — the reference may live in a session driven months ago — and
/// it is the reason this screen is worth more than a lap list.
///
/// Only clean laps are offered by number. A comparison against a lap the
/// classifier rejected would be measured against traffic or a spin, and the
/// server would refuse it anyway.
Future<void> showDeltaReferenceSheet({
  required BuildContext context,
  required String sessionId,
  required List<StoredLap> cleanLaps,
  required int? examinedLapNumber,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => _DeltaReferenceSheet(
      sessionId: sessionId,
      cleanLaps: cleanLaps,
      examinedLapNumber: examinedLapNumber,
    ),
  );
}

class _DeltaReferenceSheet extends ConsumerWidget {
  const _DeltaReferenceSheet({
    required this.sessionId,
    required this.cleanLaps,
    required this.examinedLapNumber,
  });

  final String sessionId;
  final List<StoredLap> cleanLaps;
  final int? examinedLapNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final DeltaSelection selection = ref.watch(
      deltaSelectionProvider(sessionId),
    );

    void pick(DeltaReferenceChoice choice) {
      ref.read(deltaSelectionProvider(sessionId).notifier).setReference(choice);
      Navigator.of(context).pop();
    }

    return RlSheet(
      title: strings.deltaReferenceSheetTitle,
      children: <Widget>[
        RlListRow(
          label: strings.deltaReferenceSessionBest,
          subtitle: strings.deltaReferenceSessionBestDetail,
          trailing: RlRadioMark(
            selected: selection.reference == DeltaReferenceChoice.sessionBest,
          ),
          onTap: () => pick(DeltaReferenceChoice.sessionBest),
        ),
        RlListRow(
          label: strings.deltaReferencePersonalBest,
          subtitle: strings.deltaReferencePersonalBestDetail,
          trailing: RlRadioMark(
            selected: selection.reference == DeltaReferenceChoice.personalBest,
          ),
          onTap: () => pick(DeltaReferenceChoice.personalBest),
        ),
        for (final StoredLap lap in cleanLaps)
          // The examined lap is left out rather than shown disabled: a lap
          // compared against itself draws a flat line, and a row that refuses
          // a tap reads as broken.
          if (lap.lapNumber != examinedLapNumber)
            RlListRow(
              label: strings.sessionSummaryLapNumber(lap.lapNumber),
              value: lap.duration?.label,
              trailing: RlRadioMark(
                selected:
                    selection.reference ==
                    DeltaReferenceChoice.lap(lap.lapNumber),
              ),
              onTap: () => pick(DeltaReferenceChoice.lap(lap.lapNumber)),
            ),
      ],
    );
  }
}
