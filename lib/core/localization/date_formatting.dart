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

  /// Weekday, day and month — "Sat 12 Sep". How a list names a session it
  /// has already put under its month.
  static String dayOfWeekDate(DateTime date, String localeName) =>
      DateFormat('EEE d MMM', localeName).format(date);

  /// Month and day — "Aug 17". A point on a chart whose axis is already
  /// a run of sessions.
  static String monthDay(DateTime date, String localeName) =>
      DateFormat.MMMd(localeName).format(date);

  /// Month and year — "September 2026". A section heading over a month of
  /// sessions.
  static String monthYear(DateTime date, String localeName) =>
      DateFormat.yMMMM(localeName).format(date);

  /// Time of day to the minute — "10:41". When a drive began and ended.
  static String clockTime(DateTime time, String localeName) =>
      DateFormat.Hm(localeName).format(time);

  /// Time of day to the second — "10:47:05". Where a replay's playhead is.
  static String clockTimeSeconds(DateTime time, String localeName) =>
      DateFormat.Hms(localeName).format(time);
}
