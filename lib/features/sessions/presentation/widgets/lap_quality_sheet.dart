import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_sheet.dart';

/// The lap-quality vocabulary, in words.
///
/// Lives beside the sheet rather than inside a widget's `build` so the lap
/// list can label a row with the same string the sheet explains at length —
/// one source, so a chip and its explanation can't drift.
abstract final class LapQualityCopy {
  static String label(LapQuality quality, AppStrings strings) =>
      switch (quality) {
        LapQuality.clean => strings.lapQualityClean,
        LapQuality.out => strings.lapQualityOut,
        LapQuality.in_ => strings.lapQualityIn,
        LapQuality.traffic => strings.lapQualityTraffic,
        LapQuality.incident => strings.lapQualityIncident,
        LapQuality.invalid => strings.lapQualityInvalid,
        LapQuality.unclassified => strings.lapQualityUnclassified,
      };

  static String body(LapQuality quality, AppStrings strings) =>
      switch (quality) {
        LapQuality.clean => strings.lapQualityCleanBody,
        LapQuality.out => strings.lapQualityOutBody,
        LapQuality.in_ => strings.lapQualityInBody,
        LapQuality.traffic => strings.lapQualityTrafficBody,
        LapQuality.incident => strings.lapQualityIncidentBody,
        LapQuality.invalid => strings.lapQualityInvalidBody,
        LapQuality.unclassified => strings.lapQualityUnclassifiedBody,
      };
}

/// Why a lap isn't counted, on tap.
///
/// A sheet rather than a dialog, per the house rule. The server's own
/// `quality_reason` is shown beneath the localized copy when it exists — it is
/// English and unlocalized, so it supports the explanation rather than being
/// it, and a driver reading a translated build still gets a full answer
/// without it.
Future<void> showLapQualitySheet(BuildContext context, StoredLap lap) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;
      final String? serverReason = lap.qualityReason;

      return RlSheet(
        title: strings.lapQualitySheetTitle(lap.lapNumber),
        message:
            '${LapQualityCopy.label(lap.quality, strings)} — '
            '${LapQualityCopy.body(lap.quality, strings)}',
        children: <Widget>[
          if (serverReason != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                serverReason,
                textAlign: TextAlign.center,
                style: sheetContext.typography.bodySmall?.copyWith(
                  color: sheetContext.palette.inkFaint,
                ),
              ),
            ),
        ],
      );
    },
  );
}
