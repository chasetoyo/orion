import 'package:flutter/foundation.dart';

import '../../../services/database/recorded_session.dart';
import '../../../services/database/stored_session.dart';
import 'session_filters.dart';

/// A row in the sessions list.
///
/// Two kinds, because there genuinely are two: sessions the server knows
/// about, and sessions recorded on this device that haven't got there yet. A
/// pending one has no score, no lap times and no server id, so pretending it
/// is a [StoredSession] would mean a synthetic user id and a row that opens a
/// summary screen for a session that doesn't exist.
///
/// The accessors the list needs live on the base, so filtering and sorting
/// never switch on the variant — the one exhaustive `switch` is in the row
/// builder, where the two really do render differently.
@immutable
sealed class SessionListing {
  const SessionListing();

  /// Unique within the list. Server session ids and local recording ids come
  /// from different spaces and cannot collide.
  String get id;

  DateTime? get startedAt;
  String? get trackName;
  String? get configName;

  /// Whether this is still on its way to the server, and so pinned to the top
  /// of the list regardless of sort.
  bool get isPending;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is SessionListing && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A session the server has, as fetched by the ordinary sync.
class SyncedSessionListing extends SessionListing {
  const SyncedSessionListing({required this.session});

  final StoredSession session;

  @override
  String get id => session.id;

  @override
  DateTime? get startedAt => session.startedAt;

  @override
  String? get trackName => session.trackName;

  @override
  String? get configName => session.configName;

  @override
  bool get isPending => false;
}

/// A session recorded here that the server hasn't confirmed back yet.
///
/// Track and config names are passed in rather than read off the recording:
/// [RecordedSession] stores only a `trackConfigId`, and the sessions query
/// resolves those names in SQL, so the equivalent lookup happens in the
/// provider layer.
class PendingSessionListing extends SessionListing {
  const PendingSessionListing({
    required this.recording,
    this.trackName,
    this.configName,
  });

  final RecordedSession recording;

  @override
  String get id => recording.id;

  @override
  DateTime? get startedAt => recording.startedAt;

  @override
  final String? trackName;

  @override
  final String? configName;

  @override
  bool get isPending => true;
}

/// Filters, date-bounds and orders the list.
///
/// A plain function rather than a method on a controller, same reasoning as
/// `applyTrackFilters`: directly testable, and the provider layer stays a
/// wiring concern.
///
/// [now] is injected rather than read from the clock so date-range boundaries
/// are deterministic in tests; it defaults to the real time for callers.
List<SessionListing> applySessionFilters({
  required List<SessionListing> listings,
  required SessionFilters filters,
  DateTime? now,
}) {
  final DateTime moment = now ?? DateTime.now().toUtc();
  final (DateTime? from, DateTime? to) = _effectiveRange(filters, moment);
  final String needle = filters.query.trim().toLowerCase();

  final List<SessionListing> matched = <SessionListing>[
    for (final SessionListing listing in listings)
      if (_matchesQuery(listing, needle) && _matchesRange(listing, from, to))
        listing,
  ];

  return matched..sort(switch (filters.sort) {
    SessionSort.date => _byDateDescending,
    SessionSort.dateAscending => _byDateAscending,
    SessionSort.trackName => _byTrackName,
    SessionSort.trackNameDescending => _byTrackNameDescending,
  });
}

/// Presets are computed relative to [now] rather than stored as concrete
/// bounds on [SessionFilters] — "last 7 days" should mean the same thing
/// every time the list is re-evaluated, not freeze at whatever moment the
/// preset was tapped.
(DateTime?, DateTime?) _effectiveRange(SessionFilters filters, DateTime now) {
  return switch (filters.range) {
    SessionDateRange.any => (null, null),
    SessionDateRange.last7Days => (now.subtract(const Duration(days: 7)), null),
    SessionDateRange.last30Days => (
      now.subtract(const Duration(days: 30)),
      null,
    ),
    SessionDateRange.thisYear => (DateTime.utc(now.year), null),
    SessionDateRange.custom => (filters.from, filters.to),
  };
}

bool _matchesQuery(SessionListing listing, String needle) {
  if (needle.isEmpty) return true;
  if (listing.trackName?.toLowerCase().contains(needle) ?? false) return true;
  return listing.configName?.toLowerCase().contains(needle) ?? false;
}

bool _matchesRange(SessionListing listing, DateTime? from, DateTime? to) {
  final DateTime? started = listing.startedAt;
  // No date to filter on shows only under "all time" — filtering it into a
  // specific range would claim knowledge the row doesn't have.
  if (started == null) return from == null && to == null;
  if (from != null && started.isBefore(from)) return false;
  if (to != null && started.isAfter(to)) return false;
  return true;
}

/// Pending rows come first under every sort.
///
/// Not a tie-breaker but an override: under [SessionSort.trackName] a pending
/// recording whose layout hasn't synced has no track name, and would sort to
/// the very bottom with the other unknowns — which is exactly the "where did
/// my session go" the placeholder exists to prevent.
int _pendingFirst(SessionListing a, SessionListing b) {
  if (a.isPending == b.isPending) return 0;
  return a.isPending ? -1 : 1;
}

int _byDateDescending(SessionListing a, SessionListing b) {
  final int pinned = _pendingFirst(a, b);
  if (pinned != 0) return pinned;

  final DateTime? left = a.startedAt;
  final DateTime? right = b.startedAt;
  // Sessions with no date sort last, rather than defaulting to the epoch.
  if (left == null && right == null) return 0;
  if (left == null) return 1;
  if (right == null) return -1;
  return right.compareTo(left);
}

/// Reversing a comparator wholesale would take the pinned rows and the
/// undated ones with it, so each direction spells out its own ordering:
/// pending stays on top and "no date" stays at the bottom either way. Only the
/// rows that have something to compare actually flip.
int _byDateAscending(SessionListing a, SessionListing b) {
  final int pinned = _pendingFirst(a, b);
  if (pinned != 0) return pinned;

  final DateTime? left = a.startedAt;
  final DateTime? right = b.startedAt;
  if (left == null && right == null) return 0;
  if (left == null) return 1;
  if (right == null) return -1;
  return left.compareTo(right);
}

int _byTrackName(SessionListing a, SessionListing b) {
  final int pinned = _pendingFirst(a, b);
  if (pinned != 0) return pinned;

  final String? left = a.trackName;
  final String? right = b.trackName;
  // Unknown-track sessions sort last, then by date among themselves, rather
  // than being treated as if they matched every name equally.
  if (left == null && right == null) return _byDateDescending(a, b);
  if (left == null) return 1;
  if (right == null) return -1;
  final int byName = left.toLowerCase().compareTo(right.toLowerCase());
  return byName != 0 ? byName : _byDateDescending(a, b);
}

int _byTrackNameDescending(SessionListing a, SessionListing b) {
  final int pinned = _pendingFirst(a, b);
  if (pinned != 0) return pinned;

  final String? left = a.trackName;
  final String? right = b.trackName;
  if (left == null && right == null) return _byDateDescending(a, b);
  if (left == null) return 1;
  if (right == null) return -1;
  final int byName = right.toLowerCase().compareTo(left.toLowerCase());
  return byName != 0 ? byName : _byDateDescending(a, b);
}
