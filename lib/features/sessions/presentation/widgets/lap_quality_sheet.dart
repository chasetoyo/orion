import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_button.dart';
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

  static String body(
    LapQuality quality,
    AppStrings strings, {
    LapInvalidReason? reason,
  }) => switch (quality) {
    LapQuality.clean => strings.lapQualityCleanBody,
    LapQuality.out => strings.lapQualityOutBody,
    LapQuality.in_ => strings.lapQualityInBody,
    LapQuality.traffic => strings.lapQualityTrafficBody,
    LapQuality.incident => strings.lapQualityIncidentBody,
    LapQuality.invalid => switch (reason) {
      LapInvalidReason.tooFewSamples => strings.lapInvalidTooFewSamples,
      LapInvalidReason.poorGpsAccuracy => strings.lapInvalidPoorGpsAccuracy,
      LapInvalidReason.lowSampleRate => strings.lapInvalidLowSampleRate,
      LapInvalidReason.shortDistance => strings.lapInvalidShortDistance,
      LapInvalidReason.gpsLostAtLine => strings.lapInvalidGpsLostAtLine,
      null => strings.lapQualityInvalidBody,
    },
    LapQuality.unclassified => strings.lapQualityUnclassifiedBody,
  };
}

/// Why a lap isn't counted, on tap.
///
/// A sheet rather than a dialog, per the house rule. Worded here from the
/// reason code: the server's `quality_reason` is English only.
///
/// Returns true when the driver asked to play the lap.
Future<bool?> showLapQualitySheet(BuildContext context, StoredLap lap) {
  return showRlSheet<bool>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;

      return RlSheet(
        title: strings.lapQualitySheetTitle(lap.lapNumber),
        message: LapQualityCopy.body(
          lap.quality,
          strings,
          reason: lap.invalidReason,
        ),
        children: <Widget>[
          RlButton(
            label: strings.lapPlay,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
        ],
      );
    },
  );
}
