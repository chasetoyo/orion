import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/lap_time.dart';
import '../../../core/units/measurements.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../sessions/application/sessions_providers.dart';
import '../../tracks/application/tracks_providers.dart';

/// What the sessions saved on this phone say about the driver.
///
/// Every session is in the list, so a figure here always has the session
/// behind it to open.
@immutable
class DriverHistory {
  const DriverHistory({
    this.sessionCount = 0,
    this.firstSession,
    this.scored = const <StoredSession>[],
    this.fastest,
    this.tracks = const <DrivenTrack>[],
  });

  factory DriverHistory.from({
    required List<StoredSession> sessions,
    required List<StoredTrack> tracks,
  }) {
    DateTime? first;
    StoredSession? fastest;
    final List<StoredSession> scored = <StoredSession>[];
    final Map<String, List<StoredSession>> byConfig =
        <String, List<StoredSession>>{};

    for (final StoredSession session in sessions) {
      final DateTime? started = session.startedAt;
      if (started != null && (first == null || started.isBefore(first))) {
        first = started;
      }
      if (session.summary?.scoreOverall != null) scored.add(session);
      final String? configId = session.trackConfigId;
      if (configId == null) continue;
      (byConfig[configId] ??= <StoredSession>[]).add(session);
      // Timed sessions at a track only: a free drive is mostly public road,
      // and going fast there is not something to put on a profile.
      final double speed = session.summary?.topSpeedMph ?? 0;
      if (session.timesLaps &&
          speed > 0 &&
          speed > (fastest?.summary?.topSpeedMph ?? 0)) {
        fastest = session;
      }
    }

    final List<DrivenTrack> driven =
        <DrivenTrack>[
          for (final StoredTrack track in tracks)
            ?DrivenTrack._of(track, byConfig),
        ]..sort((DrivenTrack a, DrivenTrack b) {
          final int bySessions = b.sessionCount.compareTo(a.sessionCount);
          return bySessions != 0
              ? bySessions
              : a.track.name.compareTo(b.track.name);
        });

    return DriverHistory(
      sessionCount: sessions.length,
      firstSession: first,
      scored: scored..sort(_oldestFirst),
      fastest: fastest,
      tracks: driven,
    );
  }

  final int sessionCount;
  final DateTime? firstSession;

  /// Every session with an overall score, oldest first.
  final List<StoredSession> scored;

  /// The timed session with the highest top speed.
  final StoredSession? fastest;

  /// Every track driven, most sessions first.
  final List<DrivenTrack> tracks;

  Speed? get topSpeed => switch (fastest?.summary?.topSpeedMph) {
    final double mph => Speed.fromMph(mph),
    null => null,
  };

  int get layoutCount => tracks.fold(
    0,
    (int total, DrivenTrack track) => total + track.layouts.length,
  );

  /// The scored sessions, best first. A tie goes to the newer one.
  List<StoredSession> get highestFirst =>
      scored.reversed.toList()..sort((StoredSession a, StoredSession b) {
        final int byScore = _score(b).compareTo(_score(a));
        return byScore != 0 ? byScore : _oldestFirst(b, a);
      });

  StoredSession? get best => scored.isEmpty ? null : highestFirst.first;

  double? get averageScore => scored.isEmpty
      ? null
      : scored.fold<double>(
              0,
              (double total, StoredSession s) => total + _score(s),
            ) /
            scored.length;

  static double _score(StoredSession session) => session.summary!.scoreOverall!;

  static int _oldestFirst(StoredSession a, StoredSession b) {
    final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return (a.startedAt ?? epoch).compareTo(b.startedAt ?? epoch);
  }
}

/// One track the driver has been to.
@immutable
class DrivenTrack {
  const DrivenTrack({
    required this.track,
    required this.sessionCount,
    required this.layouts,
  });

  /// Null for a track with no sessions.
  static DrivenTrack? _of(
    StoredTrack track,
    Map<String, List<StoredSession>> byConfig,
  ) {
    final List<DrivenLayout> layouts =
        <DrivenLayout>[
          for (final StoredTrackConfig config in track.configs)
            if (byConfig[config.id] case final List<StoredSession> sessions)
              DrivenLayout(
                config: config,
                sessionCount: sessions.length,
                bestLap: _quickest(sessions),
              ),
        ]..sort((DrivenLayout a, DrivenLayout b) {
          final int bySessions = b.sessionCount.compareTo(a.sessionCount);
          return bySessions != 0
              ? bySessions
              : a.config.name.compareTo(b.config.name);
        });
    if (layouts.isEmpty) return null;
    return DrivenTrack(
      track: track,
      sessionCount: layouts.fold(
        0,
        (int total, DrivenLayout layout) => total + layout.sessionCount,
      ),
      layouts: layouts,
    );
  }

  static LapTime? _quickest(List<StoredSession> sessions) {
    LapTime? best;
    for (final StoredSession session in sessions) {
      final LapTime? lap = session.summary?.bestLap;
      if (lap == null) continue;
      if (best == null || lap.milliseconds < best.milliseconds) best = lap;
    }
    return best;
  }

  final StoredTrack track;
  final int sessionCount;

  /// The layouts driven here, most sessions first. Never empty.
  final List<DrivenLayout> layouts;
}

@immutable
class DrivenLayout {
  const DrivenLayout({
    required this.config,
    required this.sessionCount,
    this.bestLap,
  });

  final StoredTrackConfig config;
  final int sessionCount;

  /// Null when no session here has a clean lap.
  final LapTime? bestLap;
}

/// Null until both the sessions and the tracks have been read.
final AutoDisposeProvider<DriverHistory?> driverHistoryProvider =
    Provider.autoDispose<DriverHistory?>((Ref ref) {
      final List<StoredSession>? sessions = ref
          .watch(storedSessionsProvider)
          .valueOrNull;
      final List<StoredTrack>? tracks = ref
          .watch(storedTracksProvider)
          .valueOrNull;
      if (sessions == null || tracks == null) return null;
      return DriverHistory.from(sessions: sessions, tracks: tracks);
    }, name: 'driverHistory');
