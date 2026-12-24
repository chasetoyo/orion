import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/session_filters.dart';
import 'package:orion/features/sessions/application/session_listing.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/recorded_session.dart';
import 'package:orion/services/database/stored_session.dart';

StoredSession _session({
  required String id,
  String? trackName,
  String? configName,
  DateTime? startedAt,
}) {
  return StoredSession(
    id: id,
    userId: 'user-1',
    trackName: trackName,
    configName: configName,
    startedAt: startedAt,
  );
}

final DateTime _now = DateTime.utc(2026, 7, 25, 12);

final StoredSession _summitToday = _session(
  id: 'summit-today',
  trackName: 'Summit Point',
  configName: 'Club',
  startedAt: DateTime.utc(2026, 7, 25, 9),
);
final StoredSession _barberLastWeek = _session(
  id: 'barber-last-week',
  trackName: 'Barber Motorsports Park',
  configName: 'Full Course',
  startedAt: _now.subtract(const Duration(days: 5)),
);
final StoredSession _summitLastMonth = _session(
  id: 'summit-last-month',
  trackName: 'Summit Point',
  configName: 'Short',
  startedAt: _now.subtract(const Duration(days: 20)),
);
final StoredSession _kartLastYear = _session(
  id: 'kart-last-year',
  trackName: 'Allsports Grand Prix',
  configName: 'Default',
  startedAt: DateTime.utc(2025, 3),
);
final StoredSession _unknownTrack = _session(id: 'no-track');

final List<StoredSession> _all = <StoredSession>[
  _summitToday,
  _barberLastWeek,
  _summitLastMonth,
  _kartLastYear,
  _unknownTrack,
];

/// Wraps the stored fixtures the way the provider layer does.
List<SessionListing> _synced(List<StoredSession> sessions) => <SessionListing>[
  for (final StoredSession session in sessions)
    SyncedSessionListing(session: session),
];

List<String> _ids(List<SessionListing> listings) => <String>[
  for (final SessionListing l in listings) l.id,
];

void main() {
  group('sorting', () {
    test('date puts the newest session first by default', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(),
        now: _now,
      );

      expect(_ids(listings), <String>[
        'summit-today',
        'barber-last-week',
        'summit-last-month',
        'kart-last-year',
        'no-track', // no date, sorts last
      ]);
    });

    test('trackName sorts alphabetically, unknown tracks last', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(sort: SessionSort.trackName),
        now: _now,
      );

      expect(_ids(listings).take(4), <String>[
        'kart-last-year', // Allsports
        'barber-last-week', // Barber
        'summit-today', // Summit Point, newer of the two Summit sessions
        'summit-last-month',
      ]);
      expect(_ids(listings).last, 'no-track');
    });

    test('dateAscending puts the oldest first, undated still last', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(sort: SessionSort.dateAscending),
        now: _now,
      );

      expect(_ids(listings), <String>[
        'kart-last-year',
        'summit-last-month',
        'barber-last-week',
        'summit-today',
        'no-track', // no date, sorts last in both directions
      ]);
    });

    test(
      'trackName descending reverses the names, unknown tracks still last',
      () {
        final List<SessionListing> listings = applySessionFilters(
          listings: _synced(_all),
          filters: const SessionFilters(sort: SessionSort.trackNameDescending),
          now: _now,
        );

        expect(_ids(listings).take(4), <String>[
          'summit-today', // Summit Point, newer of the two Summit sessions
          'summit-last-month',
          'barber-last-week', // Barber
          'kart-last-year', // Allsports
        ]);
        expect(_ids(listings).last, 'no-track');
      },
    );
  });

  group('date range', () {
    test('any shows everything, including sessions with no date', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(),
        now: _now,
      );

      expect(listings, hasLength(_all.length));
    });

    test('last7Days excludes anything older, and the dateless session', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(range: SessionDateRange.last7Days),
        now: _now,
      );

      expect(
        _ids(listings),
        unorderedEquals(<String>['summit-today', 'barber-last-week']),
      );
    });

    test('last30Days is a wider window than last7Days', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(range: SessionDateRange.last30Days),
        now: _now,
      );

      expect(
        _ids(listings),
        unorderedEquals(<String>[
          'summit-today',
          'barber-last-week',
          'summit-last-month',
        ]),
      );
    });

    test('thisYear excludes last year', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(range: SessionDateRange.thisYear),
        now: _now,
      );

      expect(_ids(listings), isNot(contains('kart-last-year')));
      expect(_ids(listings), contains('summit-today'));
    });

    test('custom uses the explicit from/to bounds', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: SessionFilters(
          range: SessionDateRange.custom,
          from: _now.subtract(const Duration(days: 25)),
          to: _now.subtract(const Duration(days: 10)),
        ),
        now: _now,
      );

      expect(_ids(listings), <String>['summit-last-month']);
    });

    test('a boundary date is inclusive on both ends', () {
      final DateTime exact = _now.subtract(const Duration(days: 5));
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: SessionFilters(
          range: SessionDateRange.custom,
          from: exact,
          to: exact,
        ),
        now: _now,
      );

      expect(_ids(listings), <String>['barber-last-week']);
    });

    test('presets are relative to now, not frozen at filter-creation time', () {
      const SessionFilters filters = SessionFilters(
        range: SessionDateRange.last7Days,
      );

      // A week later, "last 7 days" has moved — the session that used to
      // qualify no longer does, evaluated against the same filters object.
      final List<SessionListing> aWeekLater = applySessionFilters(
        listings: _synced(_all),
        filters: filters,
        now: _now.add(const Duration(days: 7)),
      );

      expect(_ids(aWeekLater), isNot(contains('summit-today')));
    });
  });

  test('personal bests only drops the rest, pending recordings included', () {
    final List<SessionListing> listings = applySessionFilters(
      listings: <SessionListing>[
        ..._synced(<StoredSession>[
          _summitToday,
          const StoredSession(
            id: 'best',
            userId: 'user-1',
            isPersonalBest: true,
          ),
        ]),
        PendingSessionListing(
          recording: RecordedSession(
            id: 'rec-1',
            sessionType: SessionType.circuit,
            startedAt: _now,
            uploadState: RecordingUploadState.pending,
            createdAt: _now,
          ),
        ),
      ],
      filters: const SessionFilters(personalBestsOnly: true),
      now: _now,
    );

    expect(_ids(listings), <String>['best']);
  });

  group('search', () {
    test('matches the track name', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(query: 'barber'),
        now: _now,
      );

      expect(_ids(listings), <String>['barber-last-week']);
    });

    test('matches the config name', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(query: 'short'),
        now: _now,
      );

      expect(_ids(listings), <String>['summit-last-month']);
    });

    test('ignores case and surrounding space', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(query: '  SUMMIT  '),
        now: _now,
      );

      expect(_ids(listings), <String>['summit-today', 'summit-last-month']);
    });

    test('a session with no track name never matches a search', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: _synced(_all),
        filters: const SessionFilters(query: 'no-track'),
        now: _now,
      );

      expect(listings, isEmpty);
    });
  });

  group('SessionFilters', () {
    test('is default only when nothing has been set', () {
      expect(const SessionFilters().isDefault, isTrue);
      expect(const SessionFilters(query: 'x').isDefault, isFalse);
      expect(const SessionFilters(personalBestsOnly: true).isDefault, isFalse);
      expect(
        const SessionFilters(range: SessionDateRange.last7Days).isDefault,
        isFalse,
      );
      expect(
        const SessionFilters(sort: SessionSort.trackName).isDefault,
        isFalse,
      );
    });

    test(
      'activeCount counts the date range and a non-default sort, not the search box',
      () {
        expect(const SessionFilters().activeCount, 0);
        expect(const SessionFilters(query: 'x').activeCount, 0);
        expect(const SessionFilters(personalBestsOnly: true).activeCount, 1);
        expect(
          const SessionFilters(range: SessionDateRange.last7Days).activeCount,
          1,
        );
        expect(
          const SessionFilters(sort: SessionSort.trackName).activeCount,
          1,
        );
        expect(
          const SessionFilters(
            range: SessionDateRange.last7Days,
            sort: SessionSort.trackName,
          ).activeCount,
          2,
        );
      },
    );

    test('cleared keeps the search text the user typed', () {
      const SessionFilters filters = SessionFilters(
        query: 'barber',
        range: SessionDateRange.last7Days,
        personalBestsOnly: true,
        sort: SessionSort.trackName,
      );

      final SessionFilters cleared = filters.cleared();

      expect(cleared.query, 'barber');
      expect(cleared.range, SessionDateRange.any);
      expect(cleared.personalBestsOnly, isFalse);
      expect(cleared.sort, SessionSort.date);
    });

    test('has value equality, including from/to', () {
      final DateTime from = DateTime.utc(2026);
      final DateTime to = DateTime.utc(2026, 6);

      expect(
        SessionFilters(range: SessionDateRange.custom, from: from, to: to),
        SessionFilters(range: SessionDateRange.custom, from: from, to: to),
      );
      expect(
        const SessionFilters() ==
            const SessionFilters(sort: SessionSort.trackName),
        isFalse,
      );
    });
  });

  group('pending recordings', () {
    PendingSessionListing pending({
      String id = 'rec-1',
      String? trackName,
      DateTime? startedAt,
    }) {
      return PendingSessionListing(
        recording: RecordedSession(
          id: id,
          sessionType: SessionType.circuit,
          startedAt: startedAt ?? DateTime.utc(2020),
          uploadState: RecordingUploadState.pending,
          createdAt: DateTime.utc(2020),
        ),
        trackName: trackName,
      );
    }

    test('sort above synced sessions even when older', () {
      // Dated years before everything else, and still first: a session the
      // driver just finished must not be buried under their history.
      final List<SessionListing> listings = applySessionFilters(
        listings: <SessionListing>[..._synced(_all), pending()],
        filters: const SessionFilters(),
        now: _now,
      );

      expect(_ids(listings).first, 'rec-1');
    });

    test('stay pinned under the track-name sort', () {
      // The case that motivates pinning: an unresolved layout has no track
      // name, and _byTrackName sorts nameless rows last — straight back to
      // the session appearing to have vanished.
      final List<SessionListing> listings = applySessionFilters(
        listings: <SessionListing>[..._synced(_all), pending()],
        filters: const SessionFilters(sort: SessionSort.trackName),
        now: _now,
      );

      expect(_ids(listings).first, 'rec-1');
    });

    test('a search still filters them by resolved name', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: <SessionListing>[
          ..._synced(_all),
          pending(trackName: 'Summit Point'),
          pending(id: 'rec-2', trackName: 'Barber Motorsports Park'),
        ],
        filters: const SessionFilters(query: 'summit'),
        now: _now,
      );

      expect(_ids(listings), contains('rec-1'));
      expect(_ids(listings), isNot(contains('rec-2')));
    });

    test('newest first among themselves', () {
      final List<SessionListing> listings = applySessionFilters(
        listings: <SessionListing>[
          pending(startedAt: DateTime.utc(2026, 7, 20)),
          pending(id: 'rec-2', startedAt: DateTime.utc(2026, 7, 24)),
        ],
        filters: const SessionFilters(),
        now: _now,
      );

      expect(_ids(listings), <String>['rec-2', 'rec-1']);
    });
  });

  group('grouping', () {
    // Local rather than UTC, deliberately: the sections are calendar days as
    // the driver's phone reckons them, so a fixture in UTC would land in a
    // different section depending on where the test is run.
    SessionListing driven(String id, DateTime startedAt, {String? trackName}) {
      return SyncedSessionListing(
        session: _session(
          id: id,
          trackName: trackName ?? 'Summit Point',
          startedAt: startedAt,
        ),
      );
    }

    PendingSessionListing waiting(String id) => PendingSessionListing(
      recording: RecordedSession(
        id: id,
        sessionType: SessionType.circuit,
        startedAt: DateTime(2026, 7, 25, 9),
        uploadState: RecordingUploadState.pending,
        createdAt: DateTime(2026, 7, 25, 9),
      ),
    );

    test('sessions from one month share a section', () {
      final List<SessionGroup> groups = groupSessions(
        listings: <SessionListing>[
          driven('morning', DateTime(2026, 7, 25, 9)),
          driven('afternoon', DateTime(2026, 7, 25, 15)),
          driven('week-before', DateTime(2026, 7, 18, 10)),
          driven('june', DateTime(2026, 6, 30, 10)),
        ],
        grouping: SessionGrouping.date,
      );

      expect(groups, hasLength(2));
      expect(_ids(groups.first.listings), <String>[
        'morning',
        'afternoon',
        'week-before',
      ]);
      expect(groups.first.date, DateTime(2026, 7));
      expect(_ids(groups.last.listings), <String>['june']);
    });

    test('the same day at two circuits is still two sections by track', () {
      final List<SessionGroup> groups = groupSessions(
        listings: <SessionListing>[
          driven('barber', DateTime(2026, 7, 25, 9), trackName: 'Barber'),
          driven('summit-am', DateTime(2026, 7, 25, 11)),
          driven('summit-pm', DateTime(2026, 7, 25, 15)),
        ],
        grouping: SessionGrouping.track,
      );

      expect(groups, hasLength(2));
      expect(groups.first.trackName, 'Barber');
      expect(_ids(groups.last.listings), <String>['summit-am', 'summit-pm']);
    });

    test('undated sessions collect in a section of their own', () {
      final List<SessionGroup> groups = groupSessions(
        listings: <SessionListing>[
          driven('dated', DateTime(2026, 7, 25, 9)),
          SyncedSessionListing(session: _session(id: 'undated')),
        ],
        grouping: SessionGrouping.date,
      );

      expect(groups, hasLength(2));
      expect(groups.last.date, isNull);
      expect(_ids(groups.last.listings), <String>['undated']);
    });

    test('pending rows are their own section, not filed under a date', () {
      // They are pinned to the top regardless of when they were recorded, so
      // a date heading above them would be a heading that lies.
      final List<SessionGroup> groups = groupSessions(
        listings: <SessionListing>[
          waiting('rec-1'),
          driven('same-day', DateTime(2026, 7, 25, 15)),
        ],
        grouping: SessionGrouping.date,
      );

      expect(groups, hasLength(2));
      expect(groups.first.isPending, isTrue);
      expect(_ids(groups.first.listings), <String>['rec-1']);
      expect(groups.last.isPending, isFalse);
      expect(_ids(groups.last.listings), <String>['same-day']);
    });

    test('none leaves the list as one undivided run', () {
      final List<SessionGroup> groups = groupSessions(
        listings: _synced(_all),
        grouping: SessionGrouping.none,
      );

      expect(groups, hasLength(1));
      expect(groups.single.listings, hasLength(_all.length));
    });
  });
}
