import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/lap_time.dart';
import 'package:orion/features/profile/application/driver_history.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/api_track.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/database/stored_track.dart';

StoredTrack _track(String id, String name, List<String> layouts) => StoredTrack(
  id: id,
  name: name,
  official: true,
  types: const <TrackType>[TrackType.car],
  configs: <StoredTrackConfig>[
    for (final String layout in layouts)
      StoredTrackConfig(
        id: '$id-$layout',
        trackId: id,
        name: layout,
        isDefault: layout == layouts.first,
        official: true,
      ),
  ],
);

StoredSession _session(
  String id, {
  String? config = 'laguna-Full',
  int day = 1,
  double? score,
  double? topSpeed,
  int? bestLapMs,
  SessionType? type,
}) => StoredSession(
  id: id,
  userId: 'user-uuid',
  trackConfigId: config,
  sessionType: type,
  startedAt: DateTime.utc(2026, 3, day),
  summary: StoredSessionSummary(
    scoreOverall: score,
    topSpeedMph: topSpeed,
    bestLapMs: bestLapMs,
  ),
);

DriverHistory _history(List<StoredSession> sessions) => DriverHistory.from(
  sessions: sessions,
  tracks: <StoredTrack>[
    _track('laguna', 'Laguna Seca', <String>['Full']),
    _track('sonoma', 'Sonoma Raceway', <String>['Full', 'Short']),
    _track('barber', 'Barber', <String>['Full']),
  ],
);

void main() {
  test('a driver with no sessions has nothing to show', () {
    final DriverHistory history = _history(const <StoredSession>[]);

    expect(history.sessionCount, 0);
    expect(history.firstSession, isNull);
    expect(history.best, isNull);
    expect(history.averageScore, isNull);
    expect(history.topSpeed, isNull);
    expect(history.tracks, isEmpty);
  });

  test('scores run oldest first, and a tie for best goes to the newer', () {
    final DriverHistory history = _history(<StoredSession>[
      _session('newest', day: 9, score: 9),
      _session('unscored', day: 5),
      _session('older', day: 3, score: 9),
      _session('oldest', score: 6),
    ]);

    expect(history.sessionCount, 4);
    expect(history.firstSession, DateTime.utc(2026, 3));
    expect(history.scored.map((StoredSession s) => s.id), <String>[
      'oldest',
      'older',
      'newest',
    ]);
    expect(history.highestFirst.map((StoredSession s) => s.id), <String>[
      'newest',
      'older',
      'oldest',
    ]);
    expect(history.best?.id, 'newest');
    expect(history.averageScore, 8);
  });

  test('top speed ignores free drives and sessions without a track', () {
    final DriverHistory history = _history(<StoredSession>[
      _session('road', topSpeed: 150, type: SessionType.freeDrive),
      _session('nowhere', topSpeed: 140, config: null),
      _session('track', topSpeed: 120),
      _session('slower', topSpeed: 110),
    ]);

    expect(history.fastest?.id, 'track');
    expect(history.topSpeed?.wholeMph, 120);
  });

  test('tracks are the driven ones, most sessions first', () {
    final DriverHistory history = _history(<StoredSession>[
      _session('a', bestLapMs: 101000),
      _session('b', config: 'sonoma-Short', bestLapMs: 99000),
      _session('c', config: 'sonoma-Short', bestLapMs: 98000),
      _session('d', config: 'sonoma-Full'),
      _session('unknown layout', config: 'gone'),
    ]);

    expect(history.tracks.map((DrivenTrack t) => t.track.name), <String>[
      'Sonoma Raceway',
      'Laguna Seca',
    ]);
    expect(history.layoutCount, 3);

    final DrivenTrack sonoma = history.tracks.first;
    expect(sonoma.sessionCount, 3);
    expect(sonoma.layouts.map((DrivenLayout l) => l.config.name), <String>[
      'Short',
      'Full',
    ]);
    expect(sonoma.layouts.first.bestLap, const LapTime.fromMilliseconds(98000));
    expect(sonoma.layouts.last.bestLap, isNull);
  });
}
