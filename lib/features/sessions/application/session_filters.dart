import 'package:flutter/foundation.dart';

import '../../../l10n/generated/app_strings.dart';

enum SessionSort {
  /// Newest first. The default.
  date,
  trackName;

  String label(AppStrings strings) => switch (this) {
    SessionSort.date => strings.sessionsSortDate,
    SessionSort.trackName => strings.sessionsSortTrackName,
  };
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
    this.sort = SessionSort.date,
  });

  final String query;
  final SessionDateRange range;

  /// Only meaningful when [range] is [SessionDateRange.custom]. A preset
  /// range is computed relative to "now" at filter time instead — see
  /// `session_listing.dart` — so it doesn't need to store concrete bounds.
  final DateTime? from;
  final DateTime? to;

  final SessionSort sort;

  /// Drives the "Clear filters" action and the badge on the sort button.
  bool get isDefault =>
      query.isEmpty &&
      range == SessionDateRange.any &&
      sort == SessionSort.date;

  /// How many filters to show on the badge. The search box is visible on its
  /// own, so it doesn't count; a non-default sort does.
  int get activeCount =>
      (range == SessionDateRange.any ? 0 : 1) +
      (sort == SessionSort.date ? 0 : 1);

  /// Leaves [from]/[to] as-is. Clearing them (switching off a custom range)
  /// goes through [SessionFiltersController.setDateRange] instead, which
  /// replaces them outright — `copyWith`'s "null means keep the old value"
  /// convention can't express "set this back to null".
  SessionFilters copyWith({String? query, SessionSort? sort}) {
    return SessionFilters(
      query: query ?? this.query,
      range: range,
      from: from,
      to: to,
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
          other.sort == sort;

  @override
  int get hashCode => Object.hash(query, range, from, to, sort);
}
