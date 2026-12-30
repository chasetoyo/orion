import 'package:intl/intl.dart';

/// Locale-aware date labels.
///
/// Month names and date order come from `intl`'s own locale data rather than
/// the ARB file — restating twelve month names per language is busywork, and
/// getting the ordering right (14 Mar 1993 vs Mar 14, 1993) is exactly what
/// `DateFormat` is for.
abstract final class DateFormatting {
  /// Short month name — "Mar". The day and year are irrelevant here.
  static String monthName(int month, String localeName) =>
      DateFormat.MMM(localeName).format(DateTime(2000, month));

  /// A whole date, in the locale's medium form.
  static String mediumDate(DateTime date, String localeName) =>
      DateFormat.yMMMd(localeName).format(date);

  /// The day a session was driven — "23 Dec 2026". Day first in every locale.
  static String sessionDate(DateTime date, String localeName) =>
      DateFormat('d MMM y', localeName).format(date);

  /// [sessionDate] without the year — "23 Dec". For a point on a chart of
  /// sessions.
  static String dayMonth(DateTime date, String localeName) =>
      DateFormat('d MMM', localeName).format(date);

  /// The whole month name of a date — "September".
  static String monthFull(DateTime date, String localeName) =>
      DateFormat.MMMM(localeName).format(date);

  /// Month and year — "September 2026". A section heading over a month of
  /// sessions.
  static String monthYear(DateTime date, String localeName) =>
      DateFormat.yMMMM(localeName).format(date);

  /// Time of day to the minute — "14:41" or "2:41 PM". When a drive began and
  /// ended. [use24Hour] is the phone's own setting, from
  /// `MediaQuery.alwaysUse24HourFormatOf`.
  static String clockTime(
    DateTime time,
    String localeName, {
    required bool use24Hour,
  }) => DateFormat(use24Hour ? 'HH:mm' : 'h:mm a', localeName).format(time);

  /// Time of day to the second — "14:47:05" or "2:47:05 PM". Where a replay's
  /// playhead is.
  static String clockTimeSeconds(
    DateTime time,
    String localeName, {
    required bool use24Hour,
  }) =>
      DateFormat(use24Hour ? 'HH:mm:ss' : 'h:mm:ss a', localeName).format(time);
}
