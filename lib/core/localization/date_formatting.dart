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

  /// Day and month, no year — "14 Mar". For axis ends and readouts, where the
  /// year costs a third of the width and the surrounding chart already says
  /// which season is being looked at.
  static String shortDate(DateTime date, String localeName) =>
      DateFormat.MMMd(localeName).format(date);
}
