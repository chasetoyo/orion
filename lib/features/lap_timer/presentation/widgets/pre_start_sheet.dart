import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/session_readiness.dart';

/// What the driver decided when told their hardware was not all there.
enum PreStartChoice {
  start,

  /// Start, and never ask again.
  startAndSilence,

  /// Go and fix it instead.
  pair,
}

/// Warns, once, before a session that will record less than it could.
///
/// Returns null when dismissed, which is **not** consent to start. Backing out
/// of a warning is the clearest way a driver can say "wait".
Future<PreStartChoice?> showPreStartSheet({
  required BuildContext context,
  required SessionReadiness readiness,
}) {
  final AppStrings strings = context.strings;

  return showRlSheet<PreStartChoice>(
    context: context,
    builder: (BuildContext sheetContext) => RlSheet(
      title: strings.timerWarnTitle,
      message: preStartMessage(strings, readiness),
      children: <Widget>[
        RlButton(
          label: strings.timerWarnStartAnyway,
          onPressed: () => Navigator.of(sheetContext).pop(PreStartChoice.start),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.timerWarnPair,
          variant: RlButtonVariant.secondary,
          onPressed: () => Navigator.of(sheetContext).pop(PreStartChoice.pair),
        ),
        const SizedBox(height: AppSpacing.md),
        // A ghost third button rather than a checkbox. Sheets in this app are
        // action columns; a control that changes what the button above it
        // means would be a form in a place that has none.
        RlButton(
          label: strings.timerWarnSilence,
          variant: RlButtonVariant.ghost,
          onPressed: () =>
              Navigator.of(sheetContext).pop(PreStartChoice.startAndSilence),
        ),
      ],
    ),
  );
}

/// Names only what is actually wrong.
///
/// The reason readiness is a list of slots rather than a bool: a driver with a
/// live RaceBox and a dead adapter should not be told their GPS is a problem.
String preStartMessage(AppStrings strings, SessionReadiness readiness) {
  return <String>[
    for (final ReadySlot slot in readiness.notReady)
      switch (slot.kind) {
        ReadySlotKind.gps => strings.timerWarnPhoneGps,
        ReadySlotKind.vehicle => strings.timerWarnNoVehicle,
      },
  ].join('\n\n');
}
