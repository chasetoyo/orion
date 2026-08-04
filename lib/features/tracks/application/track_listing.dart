import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/database/stored_track.dart';
import 'track_filters.dart';

/// A track as the list shows it: the stored record plus how far away it is.
@immutable
class TrackListing {
  const TrackListing({required this.track, this.distance});

  final StoredTrack track;

  /// Null when the device position is unknown, or the track has no centre.
  final Distance? distance;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackListing &&
          other.track.id == track.id &&
          other.distance == distance;

  @override
  int get hashCode => Object.hash(track.id, distance);
}

/// Filters, measures and orders the catalog.
///
/// A plain function rather than a method on a controller so it can be tested
/// directly, and so the provider layer stays a wiring concern.
///
/// Sorting runs in Dart rather than SQL because distance needs a haversine
/// against a position the database doesn't have. At a few hundred tracks that
/// is nothing; past a few thousand this wants a bounding-box prefilter.
List<TrackListing> applyTrackFilters({
  required List<StoredTrack> tracks,
  required TrackFilters filters,
  GeoPoint? origin,
}) {
  final String needle = filters.query.trim().toLowerCase();

  final List<TrackListing> listings = <TrackListing>[
    for (final StoredTrack track in tracks)
      if (_matchesQuery(track, needle) &&
          _matchesTypes(track, filters.types) &&
          _matchesCreator(track, filters.creator))
        TrackListing(
          track: track,
          distance: origin == null || track.center == null
              ? null
              : haversineBetween(origin, track.center!),
        ),
  ];

  return listings..sort(switch (filters.sort) {
    TrackSort.alphabetical => _byName,
    TrackSort.alphabeticalDescending => _byNameDescending,
    // With no position there is nothing to sort by, so fall back rather than
    // present an arbitrary order and call it "distance".
    TrackSort.distance => origin == null ? _byName : _byDistance,
  });
}

bool _matchesQuery(StoredTrack track, String needle) {
  if (needle.isEmpty) return true;
  if (track.name.toLowerCase().contains(needle)) return true;
  return track.country?.toLowerCase().contains(needle) ?? false;
}

bool _matchesTypes(StoredTrack track, Set<TrackType> types) {
  if (types.isEmpty) return true;
  return track.allTypes.any(types.contains);
}

/// `isMine` rather than a comparison against the signed-in id — see
/// [StoredTrack.isMine] for why that distinction is load-bearing offline.
bool _matchesCreator(StoredTrack track, TrackCreator creator) {
  return creator == TrackCreator.all || track.isMine;
}

int _byName(TrackListing a, TrackListing b) =>
    a.track.name.toLowerCase().compareTo(b.track.name.toLowerCase());

int _byNameDescending(TrackListing a, TrackListing b) => _byName(b, a);

int _byDistance(TrackListing a, TrackListing b) {
  final Distance? left = a.distance;
  final Distance? right = b.distance;
  // Tracks with no centre sort last, then alphabetically among themselves,
  // rather than being treated as if they were at the equator.
  if (left == null && right == null) return _byName(a, b);
  if (left == null) return 1;
  if (right == null) return -1;

  final int byDistance = left.compareTo(right);
  return byDistance != 0 ? byDistance : _byName(a, b);
}
