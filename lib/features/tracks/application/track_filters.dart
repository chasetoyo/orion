import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';

/// Declaration order is the order the filter sheet offers them in, and the
/// value names are what gets persisted — renaming one silently resets the
/// preference of anyone who had it selected.
enum TrackSort {
  /// Nearest first. The default, and what a driver actually wants.
  distance,
  alphabetical,
  alphabeticalDescending;

  String label(AppStrings strings) => switch (this) {
    TrackSort.distance => strings.tracksSortDistance,
    TrackSort.alphabetical => strings.tracksSortAlphabetical,
    TrackSort.alphabeticalDescending =>
      strings.tracksSortAlphabeticalDescending,
  };

  IconData get icon => switch (this) {
    TrackSort.distance => Icons.near_me_outlined,
    TrackSort.alphabetical => Icons.sort_by_alpha_rounded,
    TrackSort.alphabeticalDescending => Icons.sort_by_alpha_rounded,
  };

  /// The rows the filter sheet offers — one per ordering, not one per value.
  /// A direction pair reads as two near-identical rows and doubles the length
  /// of the list for no new choice, so the pair shares a row and flips on a
  /// second tap instead.
  static const List<TrackSort> options = <TrackSort>[distance, alphabetical];

  /// The row this value is offered under, so a persisted Z–A still lights up
  /// the name row rather than nothing at all.
  TrackSort get option => switch (this) {
    TrackSort.alphabeticalDescending => TrackSort.alphabetical,
    _ => this,
  };

  /// The other direction of the same ordering, or itself where there is no
  /// other — reversing "nearest first" would sort by how far away a track is,
  /// which nobody is asking for.
  TrackSort get flipped => switch (this) {
    TrackSort.alphabetical => TrackSort.alphabeticalDescending,
    TrackSort.alphabeticalDescending => TrackSort.alphabetical,
    TrackSort.distance => TrackSort.distance,
  };

  bool get isReversible => flipped != this;
}

/// Who put a track in the catalog.
///
/// Only two answers are worth offering. "Mine" is the useful one — a driver
/// who has drawn their own layout wants to find it again without scrolling
/// past three hundred seeded circuits — and everything else is just the
/// catalog, which is what [all] already means.
enum TrackCreator {
  all,
  mine;

  String label(AppStrings strings) => switch (this) {
    TrackCreator.all => strings.tracksCreatorAll,
    TrackCreator.mine => strings.tracksCreatorMine,
  };

  IconData get icon => switch (this) {
    TrackCreator.all => Icons.public_rounded,
    TrackCreator.mine => Icons.edit_location_alt_outlined,
  };
}

/// The types a driver may put on a track they authored.
///
/// RC is a real type in the catalog and a real filter, but nobody stands
/// beside an RC circuit placing a start line on a phone, and a third option is
/// a third thing to read at a track day. A seeded RC track keeps the type it
/// already has — the editor only ever toggles what it shows.
const List<TrackType> authorableTrackTypes = <TrackType>[
  TrackType.car,
  TrackType.kart,
];

extension TrackTypeLabels on TrackType {
  String label(AppStrings strings) => switch (this) {
    TrackType.car => strings.trackTypeCar,
    TrackType.kart => strings.trackTypeKart,
    TrackType.rc => strings.trackTypeRc,
  };

  /// Paired with the label on every chip: at a glance the type filter reads as
  /// vehicles rather than as another row of words.
  IconData get icon => switch (this) {
    TrackType.car => Icons.directions_car_outlined,
    TrackType.kart => Icons.sports_motorsports_outlined,
    TrackType.rc => Icons.toys_outlined,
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
    this.creator = TrackCreator.all,
    this.sort = TrackSort.distance,
  });

  final String query;

  /// Empty means every type — the absence of a filter, not the exclusion of
  /// everything.
  final Set<TrackType> types;

  /// Whose tracks to show. [TrackCreator.all] is the absence of a filter.
  final TrackCreator creator;

  final TrackSort sort;

  /// Drives the "Clear filters" action and the badge on the sort button.
  bool get isDefault =>
      query.isEmpty &&
      types.isEmpty &&
      creator == TrackCreator.all &&
      sort == TrackSort.distance;

  /// How many filters to show on the badge. The search box is visible on its
  /// own, so it doesn't count; a non-default sort does.
  int get activeCount =>
      types.length +
      (creator == TrackCreator.all ? 0 : 1) +
      (sort == TrackSort.distance ? 0 : 1);

  TrackFilters copyWith({
    String? query,
    Set<TrackType>? types,
    TrackCreator? creator,
    TrackSort? sort,
  }) {
    return TrackFilters(
      query: query ?? this.query,
      types: types ?? this.types,
      creator: creator ?? this.creator,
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
          other.creator == creator &&
          setEquals(other.types, types);

  @override
  int get hashCode =>
      Object.hash(query, sort, creator, Object.hashAllUnordered(types));
}
