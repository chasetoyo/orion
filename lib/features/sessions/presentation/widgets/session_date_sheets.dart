import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_spinner.dart';

/// A single calendar-date spinner sheet, for the sessions custom date range.
///
/// Separate from `MeasurementSheets.birthday`: that picker's year range is
/// age-based (13–100 years old), which is the wrong window for "when was
/// this session". This one spans a plain window of recent years, and both
/// [earliest] and [latest] can bound it — the "to" picker is given the
/// already-chosen "from" date as [earliest], so an end date before the start
/// is never offerable in the first place rather than being validated away
/// after the fact.
abstract final class SessionDateSheets {
  static Future<DateTime?> pick({
    required BuildContext context,
    required String title,
    DateTime? current,
    DateTime? earliest,
    DateTime? latest,
  }) async {
    final AppStrings strings = context.strings;
    final DateTime now = DateTime.now();
    // Five years back covers a track-day driver's whole history without the
    // year wheel becoming unreasonably long.
    final DateTime lower = earliest ?? DateTime(now.year - 5);
    final DateTime upper = latest ?? now;

    final List<int> years = <int>[
      for (int y = lower.year; y <= upper.year; y++) y,
    ];

    List<int> monthsFor(int year) {
      Iterable<int> months = MeasurementRanges.months;
      if (year == lower.year) {
        months = months.where((int m) => m >= lower.month);
      }
      if (year == upper.year) {
        months = months.where((int m) => m <= upper.month);
      }
      return months.toList();
    }

    List<int> daysFor(int year, int month) {
      Iterable<int> days = MeasurementRanges.days(year, month);
      if (year == lower.year && month == lower.month) {
        days = days.where((int d) => d >= lower.day);
      }
      if (year == upper.year && month == upper.month) {
        days = days.where((int d) => d <= upper.day);
      }
      return days.toList();
    }

    // Nothing set yet: land on the upper bound (usually "today") rather than
    // a boundary that might not even be selectable.
    final DateTime rawStart = current ?? upper;
    final int startYear = rawStart.year.clamp(lower.year, upper.year);
    final List<int> startMonths = monthsFor(startYear);
    final int startMonthIndex = MeasurementRanges.indexOfNearest(
      startMonths,
      rawStart.month,
    );
    final List<int> startDays = daysFor(
      startYear,
      startMonths[startMonthIndex],
    );
    final int startDayIndex = (rawStart.day - 1).clamp(0, startDays.length - 1);

    const int monthColumn = 0;
    const int dayColumn = 1;
    const int yearColumn = 2;

    final List<int>? picked = await showRlSpinnerSheet(
      context: context,
      title: title,
      confirmLabel: strings.actionDone,
      initialIndices: <int>[
        startMonthIndex,
        startDayIndex,
        MeasurementRanges.indexOfNearest(years, startYear),
      ],
      columnsBuilder: (List<int> selected) {
        final int year = years[selected[yearColumn]];
        final List<int> months = monthsFor(year);
        final int month =
            months[selected[monthColumn].clamp(0, months.length - 1)];
        final List<int> days = daysFor(year, month);

        return <RlSpinnerColumn>[
          RlSpinnerColumn(
            labels: <String>[
              for (final int m in months)
                DateFormatting.monthName(m, strings.localeName),
            ],
            flex: 5,
          ),
          RlSpinnerColumn(
            labels: <String>[for (final int d in days) '$d'],
            flex: 3,
          ),
          RlSpinnerColumn(
            labels: <String>[for (final int y in years) '$y'],
            flex: 4,
          ),
        ];
      },
    );
    if (picked == null) return null;

    final int year = years[picked[yearColumn]];
    final List<int> months = monthsFor(year);
    final int month = months[picked[monthColumn].clamp(0, months.length - 1)];
    final List<int> days = daysFor(year, month);
    final int day = days[picked[dayColumn].clamp(0, days.length - 1)];
    return DateTime(year, month, day);
  }
}
