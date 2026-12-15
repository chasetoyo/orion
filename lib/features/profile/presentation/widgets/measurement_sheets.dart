import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_spinner.dart';
import '../../application/gender.dart';

/// The spinner sheets behind the editor's measurement rows.
///
/// Each opens with a sensible starting position when nothing is set yet — 5'10"
/// and 160 lb — so the wheels never begin at the bottom of their range.
abstract final class MeasurementSheets {
  /// Two wheels in imperial (feet, inches), one in metric (centimetres).
  static Future<Height?> height({
    required BuildContext context,
    required UnitSystem system,
    Height? current,
  }) async {
    final AppStrings strings = context.strings;
    final Height start = current ?? const Height.defaultValue();

    if (system == UnitSystem.metric) {
      final List<int> values = MeasurementRanges.centimetres;
      final List<int>? picked = await showRlSpinnerSheet(
        context: context,
        title: strings.profileHeightSheetTitle,
        confirmLabel: strings.actionDone,
        initialIndices: <int>[
          MeasurementRanges.indexOfNearest(values, start.wholeCentimetres),
        ],
        columnsBuilder: (List<int> _) => <RlSpinnerColumn>[
          RlSpinnerColumn(
            labels: <String>[for (final int v in values) '$v'],
            suffix: strings.unitCentimetresShort,
          ),
        ],
      );
      if (picked == null) return null;
      return Height.fromCentimetres(values[picked.first].toDouble());
    }

    final List<int> feet = MeasurementRanges.feet;
    const List<int> inches = MeasurementRanges.inches;
    final List<int>? picked = await showRlSpinnerSheet(
      context: context,
      title: strings.profileHeightSheetTitle,
      confirmLabel: strings.actionDone,
      initialIndices: <int>[
        MeasurementRanges.indexOfNearest(feet, start.feet),
        MeasurementRanges.indexOfNearest(inches, start.inches),
      ],
      columnsBuilder: (List<int> _) => <RlSpinnerColumn>[
        RlSpinnerColumn(
          labels: <String>[for (final int v in feet) '$v'],
          suffix: strings.unitFeetShort,
          alignment: Alignment.centerRight,
        ),
        RlSpinnerColumn(
          labels: <String>[for (final int v in inches) '$v'],
          suffix: strings.unitInchesShort,
          alignment: Alignment.centerRight,
        ),
      ],
    );
    if (picked == null) return null;
    return Height.fromFeetInches(
      feet: feet[picked[0]],
      inches: inches[picked[1]],
    );
  }

  static Future<Weight?> weight({
    required BuildContext context,
    required UnitSystem system,
    Weight? current,
  }) async {
    final AppStrings strings = context.strings;
    final Weight start = current ?? const Weight.defaultValue();
    final bool metric = system == UnitSystem.metric;

    final List<int> values = metric
        ? MeasurementRanges.kilograms
        : MeasurementRanges.pounds;
    final int startValue = metric ? start.wholeKilograms : start.wholePounds;

    final List<int>? picked = await showRlSpinnerSheet(
      context: context,
      title: strings.profileWeightSheetTitle,
      confirmLabel: strings.actionDone,
      initialIndices: <int>[
        MeasurementRanges.indexOfNearest(values, startValue),
      ],
      columnsBuilder: (List<int> _) => <RlSpinnerColumn>[
        RlSpinnerColumn(
          labels: <String>[for (final int v in values) '$v'],
          suffix: metric ? strings.unitKilogramsShort : strings.unitPoundsShort,
        ),
      ],
    );
    if (picked == null) return null;

    final int value = values[picked.first];
    return metric
        ? Weight.fromKilograms(value.toDouble())
        : Weight.fromPounds(value);
  }

  /// Three wheels. The day column is rebuilt from the selected month and year,
  /// so 31 February is not offerable.
  static Future<DateTime?> birthday({
    required BuildContext context,
    DateTime? current,
  }) async {
    final AppStrings strings = context.strings;
    final DateTime now = DateTime.now();
    final List<int> years = MeasurementRanges.years(now);
    const List<int> months = MeasurementRanges.months;

    // Nothing set yet: start somewhere plausible rather than at a boundary.
    final DateTime start = current ?? DateTime(now.year - 30);

    // Column order is month, day, year throughout — indices in and out are
    // keyed to that, so nothing has to be reordered.
    const int monthColumn = 0;
    const int dayColumn = 1;
    const int yearColumn = 2;

    List<int> daysFor(List<int> selected) => MeasurementRanges.days(
      years[selected[yearColumn]],
      months[selected[monthColumn]],
    );

    final List<int>? picked = await showRlSpinnerSheet(
      context: context,
      title: strings.profileBirthdaySheetTitle,
      confirmLabel: strings.actionDone,
      initialIndices: <int>[
        MeasurementRanges.indexOfNearest(months, start.month),
        start.day - 1,
        MeasurementRanges.indexOfNearest(years, start.year),
      ],
      columnsBuilder: (List<int> selected) => <RlSpinnerColumn>[
        RlSpinnerColumn(
          labels: <String>[
            for (final int v in months)
              DateFormatting.monthName(v, strings.localeName),
          ],
          flex: 5,
        ),
        RlSpinnerColumn(
          labels: <String>[for (final int v in daysFor(selected)) '$v'],
          flex: 3,
        ),
        RlSpinnerColumn(
          labels: <String>[for (final int v in years) '$v'],
          flex: 4,
        ),
      ],
    );
    if (picked == null) return null;
    return DateTime(
      years[picked[yearColumn]],
      months[picked[monthColumn]],
      picked[dayColumn] + 1,
    );
  }

  static Future<Gender?> gender({
    required BuildContext context,
    Gender? current,
  }) {
    final AppStrings strings = context.strings;
    return showRlSheet<Gender>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.profileGenderSheetTitle,
        children: <Widget>[
          for (final Gender option in Gender.values)
            RlListRow(
              label: option.label(strings),
              tone: option == current ? context.palette.accent : null,
              // One of a fixed set, so the row shows what is chosen rather
              // than a chevron promising somewhere further to go.
              trailing: RlRadioMark(selected: option == current),
              onTap: () => Navigator.of(sheetContext).pop(option),
            ),
        ],
      ),
    );
  }
}
