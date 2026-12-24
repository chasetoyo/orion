import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_strings.dart';

/// Declaration order is the order the filter sheet offers them in, and the
/// value names are what gets persisted — renaming one silently resets the
/// preference of anyone who had it selected.
enum SessionSort {
  /// Newest first. The default.
  date,
  dateAscending,
  trackName,
  trackNameDescending;

  String label(AppStrings strings) => switch (this) {
    SessionSort.date => strings.sessionsSortDate,
    SessionSort.dateAscending => strings.sessionsSortDateAscending,
    SessionSort.trackName => strings.sessionsSortTrackName,
    SessionSort.trackNameDescending => strings.sessionsSortTrackNameDescending,
  };

  IconData get icon => switch (this) {
    SessionSort.date => Icons.schedule_rounded,
    SessionSort.dateAscending => Icons.history_rounded,
    SessionSort.trackName => Icons.sort_by_alpha_rounded,
    SessionSort.trackNameDescending => Icons.sort_by_alpha_rounded,
  };

  /// The rows the filter sheet offers — one per ordering, not one per value.
  /// A direction pair reads as two near-identical rows and doubles the length
  /// of the list for no new choice, so the pair shares a row and flips on a
  /// second tap instead.
  static const List<SessionSort> options = <SessionSort>[date, trackName];

  /// The row this value is offered under, so a persisted "oldest first" still
  /// lights up the date row rather than nothing at all.
  SessionSort get option => switch (this) {
    SessionSort.dateAscending => SessionSort.date,
    SessionSort.trackNameDescending => SessionSort.trackName,
    _ => this,
  };

  /// The other direction of the same ordering.
  SessionSort get flipped => switch (this) {
    SessionSort.date => SessionSort.dateAscending,
    SessionSort.dateAscending => SessionSort.date,
    SessionSort.trackName => SessionSort.trackNameDescending,
    SessionSort.trackNameDescending => SessionSort.trackName,
  };

  bool get isReversible => flipped != this;

  /// What the list divides itself into under this ordering.
  ///
  /// A sort on its own only decides adjacency; three sessions from one track
  /// day still arrive as three undifferentiated rows carrying the same date.
  /// The grouping is what turns the ordering into something readable, so it
  /// follows the sort rather than being a setting of its own.
  SessionGrouping get grouping => switch (this) {
    SessionSort.date || SessionSort.dateAscending => SessionGrouping.date,
    SessionSort.trackName ||
    SessionSort.trackNameDescending => SessionGrouping.track,
  };
}

/// How the sessions list divides itself into labelled sections.
enum SessionGrouping {
  /// One flat run of rows. Used where the list is context rather than the
  /// point — the track page's own session history.
  none,

  /// One section per calendar month. A driver has a handful of track days
  /// a month at most, so a day per heading was a heading per row.
  date,

  /// One section per track.
  track,
}

/// Quick presets plus an explicit custom range, picked in the filter sheet.
enum SessionDateRange {
  any,
  last7Days,
  last30Days,
  thisYear,
  custom;

  String label(AppStrings strings) => switch (this) {
    SessionDateRange.any => strings.sessionsDateRangeAny,
    SessionDateRange.last7Days => strings.sessionsDateRangeLast7Days,
    SessionDateRange.last30Days => strings.sessionsDateRangeLast30Days,
    SessionDateRange.thisYear => strings.sessionsDateRangeThisYear,
    SessionDateRange.custom => strings.sessionsDateRangeCustom,
  };

  /// Paired with the label on every chip. The spans are all near-identical
  /// wording — "Last 7 days", "Last 30 days" — so the icon is what the eye
  /// actually lands on.
  IconData get icon => switch (this) {
    SessionDateRange.any => Icons.all_inclusive_rounded,
    SessionDateRange.last7Days => Icons.calendar_view_week_rounded,
    SessionDateRange.last30Days => Icons.calendar_view_month_rounded,
    SessionDateRange.thisYear => Icons.calendar_today_rounded,
    SessionDateRange.custom => Icons.edit_calendar_rounded,
  };
}

/// What the list is currently showing.
///
/// Value equality throughout, same reasoning as `TrackFilters`: without it
/// every keystroke would produce an unequal object and rebuild the whole list.
@immutable
class SessionFilters {
  const SessionFilters({
    this.query = '',
    this.range = SessionDateRange.any,
    this.from,
    this.to,
    this.personalBestsOnly = false,
    this.sort = SessionSort.date,
  });

  final String query;
  final SessionDateRange range;

  /// Only meaningful when [range] is [SessionDateRange.custom]. A preset
  /// range is computed relative to "now" at filter time instead — see
  /// `session_listing.dart` — so it doesn't need to store concrete bounds.
  final DateTime? from;
  final DateTime? to;

  /// Only the driver's best session at each layout.
  final bool personalBestsOnly;

  final SessionSort sort;

  /// Drives the "Clear filters" action and the badge on the sort button.
  bool get isDefault =>
      query.isEmpty &&
      range == SessionDateRange.any &&
      !personalBestsOnly &&
      sort == SessionSort.date;

  /// How many filters to show on the badge. The search box is visible on its
  /// own, so it doesn't count; a non-default sort does.
  int get activeCount =>
      (range == SessionDateRange.any ? 0 : 1) +
      (personalBestsOnly ? 1 : 0) +
      (sort == SessionSort.date ? 0 : 1);

  /// Leaves [from]/[to] as-is. Clearing them (switching off a custom range)
  /// goes through [SessionFiltersController.setDateRange] instead, which
  /// replaces them outright — `copyWith`'s "null means keep the old value"
  /// convention can't express "set this back to null".
  SessionFilters copyWith({
    String? query,
    bool? personalBestsOnly,
    SessionSort? sort,
  }) {
    return SessionFilters(
      query: query ?? this.query,
      range: range,
      from: from,
      to: to,
      personalBestsOnly: personalBestsOnly ?? this.personalBestsOnly,
      sort: sort ?? this.sort,
    );
  }

  /// Clears the filters but keeps the search text: the user typed that, and
  /// wiping it under them would feel like a bug.
  SessionFilters cleared() => SessionFilters(query: query);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionFilters &&
          other.query == query &&
          other.range == range &&
          other.from == from &&
          other.to == to &&
          other.personalBestsOnly == personalBestsOnly &&
          other.sort == sort;

  @override
  int get hashCode =>
      Object.hash(query, range, from, to, personalBestsOnly, sort);
}
