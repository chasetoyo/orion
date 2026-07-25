import 'package:flutter/foundation.dart';

import '../../../services/database/stored_session.dart';
import 'session_filters.dart';

/// A session as the list shows it.
///
/// Thin today — [StoredSession] already carries the resolved track/config
/// name and joined summary, so there's no derived value to add the way
/// `TrackListing` adds distance. Kept anyway for symmetry with that pattern:
/// the presentation layer depends on a listing type, not the stored type
/// directly, which leaves room for a future per-row derived value without
/// changing every call site.
@immutable
class SessionListing {
  const SessionListing({required this.session});

  final StoredSession session;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionListing && other.session.id == session.id;

  @override
  int get hashCode => session.id.hashCode;
}

/// Filters, date-bounds and orders the catalog.
///
/// A plain function rather than a method on a controller, same reasoning as
/// `applyTrackFilters`: directly testable, and the provider layer stays a
/// wiring concern.
///
/// [now] is injected rather than read from the clock so date-range boundaries
/// are deterministic in tests; it defaults to the real time for callers.
List<SessionListing> applySessionFilters({
  required List<StoredSession> sessions,
  required SessionFilters filters,
  DateTime? now,
}) {
  final DateTime moment = now ?? DateTime.now().toUtc();
  final (DateTime? from, DateTime? to) = _effectiveRange(filters, moment);
  final String needle = filters.query.trim().toLowerCase();

  final List<SessionListing> listings = <SessionListing>[
    for (final StoredSession session in sessions)
      if (_matchesQuery(session, needle) && _matchesRange(session, from, to))
        SessionListing(session: session),
  ];

  return listings
    ..sort(switch (filters.sort) {
      SessionSort.date => _byDateDescending,
      SessionSort.trackName => _byTrackName,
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

bool _matchesQuery(StoredSession session, String needle) {
  if (needle.isEmpty) return true;
  if (session.trackName?.toLowerCase().contains(needle) ?? false) return true;
  return session.configName?.toLowerCase().contains(needle) ?? false;
}

bool _matchesRange(StoredSession session, DateTime? from, DateTime? to) {
  final DateTime? started = session.startedAt;
  // No date to filter on shows only under "all time" — filtering it into a
  // specific range would claim knowledge the row doesn't have.
  if (started == null) return from == null && to == null;
  if (from != null && started.isBefore(from)) return false;
  if (to != null && started.isAfter(to)) return false;
  return true;
}

int _byDateDescending(SessionListing a, SessionListing b) {
  final DateTime? left = a.session.startedAt;
  final DateTime? right = b.session.startedAt;
  // Sessions with no date sort last, rather than defaulting to the epoch.
  if (left == null && right == null) return 0;
  if (left == null) return 1;
  if (right == null) return -1;
  return right.compareTo(left);
}

int _byTrackName(SessionListing a, SessionListing b) {
  final String? left = a.session.trackName;
  final String? right = b.session.trackName;
  // Unknown-track sessions sort last, then by date among themselves, rather
  // than being treated as if they matched every name equally.
  if (left == null && right == null) return _byDateDescending(a, b);
  if (left == null) return 1;
  if (right == null) return -1;
  final int byName = left.toLowerCase().compareTo(right.toLowerCase());
  return byName != 0 ? byName : _byDateDescending(a, b);
}
