import 'package:flutter/foundation.dart';

import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';

enum TrackSort {
  /// Nearest first. The default, and what a driver actually wants.
  distance,
  alphabetical;

  String label(AppStrings strings) => switch (this) {
    TrackSort.distance => strings.tracksSortDistance,
    TrackSort.alphabetical => strings.tracksSortAlphabetical,
  };
}

extension TrackTypeLabels on TrackType {
  String label(AppStrings strings) => switch (this) {
    TrackType.car => strings.trackTypeCar,
    TrackType.kart => strings.trackTypeKart,
    TrackType.rc => strings.trackTypeRc,
  };
}

/// What the list is currently showing.
///
/// Value equality throughout, including the type set — without it every
/// keystroke would produce an unequal object and rebuild the whole list.
@immutable
class TrackFilters {
  const TrackFilters({
    this.query = '',
    this.types = const <TrackType>{},
    this.sort = TrackSort.distance,
  });

  final String query;

  /// Empty means every type — the absence of a filter, not the exclusion of
  /// everything.
  final Set<TrackType> types;

  final TrackSort sort;

  /// Drives the "Clear filters" action and the badge on the sort button.
  bool get isDefault =>
      query.isEmpty && types.isEmpty && sort == TrackSort.distance;

  /// How many filters to show on the badge. The search box is visible on its
  /// own, so it doesn't count; a non-default sort does.
  int get activeCount =>
      types.length + (sort == TrackSort.distance ? 0 : 1);

  TrackFilters copyWith({String? query, Set<TrackType>? types, TrackSort? sort}) {
    return TrackFilters(
      query: query ?? this.query,
      types: types ?? this.types,
      sort: sort ?? this.sort,
    );
  }

  TrackFilters toggleType(TrackType type) {
    final Set<TrackType> next = Set<TrackType>.of(types);
    if (!next.remove(type)) next.add(type);
    return copyWith(types: next);
  }

  /// Clears the filters but keeps the search text: the user typed that, and
  /// wiping it under them would feel like a bug.
  TrackFilters cleared() => TrackFilters(query: query);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackFilters &&
          other.query == query &&
          other.sort == sort &&
          setEquals(other.types, types);

  @override
  int get hashCode => Object.hash(
    query,
    sort,
    Object.hashAllUnordered(types),
  );
}
