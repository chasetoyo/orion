import 'package:flutter/foundation.dart';

import '../../../services/api/models/driver_history.dart';
import 'score_notes.dart';

/// One session's best clean lap, against everything driven before it.
@immutable
class PaceSession {
  const PaceSession({
    required this.sessionId,
    required this.startedAt,
    required this.bestMs,
    required this.deltaMs,
  });

  final String sessionId;

  /// Local time.
  final DateTime startedAt;
  final int bestMs;

  /// Against the best lap of every earlier session. Null for the first.
  final int? deltaMs;
}

/// A day at the track. Several sessions in a day is ordinary, and a point for
/// each would draw the warm-up as a season's setback.
@immutable
class PaceDay {
  const PaceDay({required this.sessions, required this.deltaMs});

  /// In the order they were driven. Never empty.
  final List<PaceSession> sessions;

  /// The day's best against the best lap of every earlier day. Null for the
  /// first.
  final int? deltaMs;

  DateTime get date => sessions.first.startedAt;

  int get bestMs => sessions
      .map((PaceSession s) => s.bestMs)
      .reduce((int a, int b) => a < b ? a : b);
}

/// A driver's history at one layout by day, oldest first. A session with no
/// date can't be placed and is left out.
List<PaceDay> paceDays(ApiProgress progress) {
  final List<(DateTime, ApiProgressPoint)> dated =
      <(DateTime, ApiProgressPoint)>[
        for (final ApiProgressPoint p in progress.points)
          if (p.sessionDate case final DateTime date) (date.toLocal(), p),
      ]..sort(
        ((DateTime, ApiProgressPoint) a, (DateTime, ApiProgressPoint) b) =>
            a.$1.compareTo(b.$1),
      );

  final List<PaceDay> days = <PaceDay>[];
  int? best;
  int i = 0;
  while (i < dated.length) {
    final DateTime day = dated[i].$1;
    final int? before = best;
    final List<PaceSession> sessions = <PaceSession>[];
    for (; i < dated.length && _sameDay(dated[i].$1, day); i++) {
      final int ms = dated[i].$2.bestLapMs;
      sessions.add(
        PaceSession(
          sessionId: dated[i].$2.sessionId,
          startedAt: dated[i].$1,
          bestMs: ms,
          deltaMs: best == null ? null : ScoreNotes.gapMs(ms, best),
        ),
      );
      if (best == null || ms < best) best = ms;
    }
    final PaceDay driven = PaceDay(sessions: sessions, deltaMs: null);
    days.add(
      PaceDay(
        sessions: sessions,
        deltaMs: before == null
            ? null
            : ScoreNotes.gapMs(driven.bestMs, before),
      ),
    );
  }
  return days;
}

/// A dot on the pace graph: a day, or one session of the only day there is.
typedef PacePoint = ({DateTime at, int bestMs, int? deltaMs});

/// A dot for each day. A first day at a track is one dot, which shows nothing,
/// so its sessions get one each until there is a second day to set it against.
List<PacePoint> pacePoints(List<PaceDay> days) => days.length == 1
    ? <PacePoint>[
        for (final PaceSession s in days.single.sessions)
          (at: s.startedAt, bestMs: s.bestMs, deltaMs: s.deltaMs),
      ]
    : <PacePoint>[
        for (final PaceDay d in days)
          (at: d.date, bestMs: d.bestMs, deltaMs: d.deltaMs),
      ];

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
