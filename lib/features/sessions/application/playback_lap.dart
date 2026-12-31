import 'dart:math' as math;

import '../../../core/units/geo_point.dart';
import '../../../services/database/stored_session.dart';
import 'drive_line.dart';
import 'drive_trace.dart';
import 'lap_analysis.dart';
import 'lap_motion.dart';
import 'lap_shape.dart';
import 'lap_turns.dart';
import 'playback_channel.dart';

/// One lap's samples, with the ones recorded either side of it.
///
/// The car crosses the line between two samples, so a lap played from its own
/// alone stands still at both ends and starts the next somewhere else. Here
/// both laps end on the same row, worked out at the line, and each knows
/// enough of the other to move the same way over it.
class LapRows {
  const LapRows._({
    required this.rows,
    required this.seconds,
    required this.from,
    required this.to,
    required this.startsRolling,
    required this.endsRolling,
  });

  /// [session] is all of the telemetry, in the order it was recorded.
  factory LapRows.of(
    List<StoredSample> session,
    int lapNumber, {
    Duration? duration,
  }) {
    final List<StoredSample> own = <StoredSample>[
      for (final StoredSample s in session)
        if (s.lapNumber == lapNumber) s,
    ];
    final int first = session.indexWhere(
      (StoredSample s) => s.lapNumber == lapNumber,
    );
    final int last = first + own.length - 1;
    final bool whole = own.isNotEmpty && identical(session[last], own.last);

    /// Whether the car drove straight on from row [i] to the one after, out of
    /// lap [lap] and into the next.
    bool rolls(int i, int lap) {
      if (i < 0 || i + 1 >= session.length) return false;
      final StoredSample a = session[i];
      final StoredSample b = session[i + 1];
      final double apart = b.elapsedS - a.elapsedS;
      return a.lapNumber == lap &&
          b.lapNumber == lap + 1 &&
          apart > 0 &&
          apart <= _longestStepS;
    }

    final bool starts = whole && rolls(first - 1, lapNumber - 1);
    final StoredSample? opens = starts
        ? _between(session[first - 1], own.first)
        : null;
    StoredSample? closes = whole && rolls(last, lapNumber)
        ? _between(own.last, session[last + 1])
        : null;
    final double startS = (opens ?? own.firstOrNull)?.elapsedS ?? 0;
    // The line is only known to between two samples, and the lap time to the
    // millisecond, so the samples are fitted to the time.
    double scale = 1;
    if (closes != null) {
      final double spanS = closes.elapsedS - startS;
      final double lapS = (duration?.inMicroseconds ?? 0) / 1e6;
      if (spanS > 0 && (lapS / spanS - 1).abs() <= _mostStretch) {
        scale = lapS / spanS;
      } else {
        // The samples and the lap time disagree, so there is no saying where
        // in them the lap ended.
        closes = null;
      }
    }

    final List<StoredSample> before = <StoredSample>[
      if (starts)
        for (int i = 0; i < first; i++)
          if (session[i].elapsedS >= startS - _besideS) session[i],
    ];
    final List<StoredSample> rows = <StoredSample>[
      ...before,
      ?opens,
      ...own,
      if (closes case final StoredSample edge) ...<StoredSample>[
        edge,
        for (int i = last + 1; i < session.length; i++)
          if (session[i].elapsedS <= edge.elapsedS + _besideS) session[i],
      ],
    ];
    return LapRows._(
      rows: rows,
      seconds: <double>[
        for (final StoredSample s in rows) (s.elapsedS - startS) * scale,
      ],
      from: before.length,
      to:
          before.length +
          own.length -
          1 +
          (opens == null ? 0 : 1) +
          (closes == null ? 0 : 1),
      startsRolling: opens != null,
      endsRolling: closes != null,
    );
  }

  /// [samples] with nothing known of the laps either side.
  factory LapRows.alone(List<StoredSample> samples) => LapRows._(
    rows: samples,
    seconds: <double>[
      for (final StoredSample s in samples) s.elapsedS - samples.first.elapsedS,
    ],
    from: 0,
    to: samples.length - 1,
    startsRolling: false,
    endsRolling: false,
  );

  final List<StoredSample> rows;

  /// When each was, counted from the start of the lap.
  final List<double> seconds;

  /// The lap's own first and last rows.
  final int from;
  final int to;

  /// Whether the lap runs straight on from the one before, and into the next.
  final bool startsRolling;
  final bool endsRolling;

  List<StoredSample> get lap => rows.sublist(from, to + 1);

  /// Every channel's readings by its id, one for each of the lap's own rows.
  Map<String, List<double?>> valuesOf(List<PlaybackChannel> channels) {
    final List<Map<String, double>> filled = fillObdForward(rows);
    return <String, List<double?>>{
      for (final PlaybackChannel c in channels)
        c.id: seriesFor(c, rows, filled).sublist(from, to + 1),
    };
  }

  /// Samples further apart than this are not one drive.
  static const double _longestStepS = 2.5;

  /// How much of the laps either side is read.
  static const double _besideS = 10;

  /// How far the samples may be from filling the lap time.
  static const double _mostStretch = 0.05;

  /// The car on the line, halfway between the samples either side of it. Not a
  /// fix, and with no engine readings of its own.
  static StoredSample _between(StoredSample a, StoredSample b) {
    double mid(double x, double y) => (x + y) / 2;
    return StoredSample(
      id: '${a.id}+',
      sessionId: a.sessionId,
      lapNumber: a.lapNumber,
      elapsedS: mid(a.elapsedS, b.elapsedS),
      accuracyM: math.max(a.accuracyM, b.accuracyM),
      lat: mid(a.lat, b.lat),
      lng: mid(a.lng, b.lng),
      altitudeM: mid(a.altitudeM, b.altitudeM),
      speedMph: mid(a.speedMph, b.speedMph),
      heading: a.heading,
      accelX: mid(a.accelX, b.accelX),
      accelY: mid(a.accelY, b.accelY),
      accelZ: mid(a.accelZ, b.accelZ),
    );
  }
}

/// How far each reading runs over a session's laps, so a dial or a graph keeps
/// one scale from lap to lap.
class SessionScales {
  const SessionScales._(this.ranges, this.peakG);

  /// Over [laps] only: a crawl back to the paddock is not on their scale.
  factory SessionScales.of(List<StoredSample> session, Set<int> laps) {
    final Map<String, (double, double)> ranges = <String, (double, double)>{};
    double g = 0;
    void widen(String id, double to) {
      if (!to.isFinite) return;
      final (double, double)? held = ranges[id];
      if (held == null) {
        ranges[id] = (to, to);
      } else if (to < held.$1) {
        ranges[id] = (to, held.$2);
      } else if (to > held.$2) {
        ranges[id] = (held.$1, to);
      }
    }

    for (int i = 0; i < session.length; i++) {
      final StoredSample sample = session[i];
      if (!laps.contains(sample.lapNumber)) continue;
      for (final PlaybackChannel c in PlaybackChannel.builtIns) {
        if (c.valueFor(sample) case final double v) widen(c.id, v);
      }
      sample.obd?.forEach(widen);
      if (i < 2 || i + 2 >= session.length) continue;
      // Averaged as the G meter's own readings are.
      double x = 0;
      double y = 0;
      for (int k = i - 2; k <= i + 2; k++) {
        x += session[k].accelX;
        y += session[k].accelY;
      }
      g = math.max(g, math.sqrt(x * x + y * y) / 5);
    }
    return SessionScales._(ranges, g);
  }

  /// The lowest and highest of each channel, by its id.
  final Map<String, (double, double)> ranges;
  final double peakG;

  double peakOf(String channelId) => ranges[channelId]?.$2 ?? 0;
}

/// A lap worked out for playback, which is too much to do on the frame the car
/// crosses the line. The next one is made ready while this one plays.
class PlaybackLap {
  const PlaybackLap._({
    required this.lapNumber,
    required this.duration,
    required this.startsRolling,
    required this.endsRolling,
    required this.positions,
    required this.metres,
    required this.elapsedS,
    required this.values,
    required this.available,
    required this.phases,
    required this.miniSectors,
    required this.shape,
    required this.drive,
  });

  /// Null for a lap with too little to play. [origin] is the same for every
  /// lap of a replay, and [drivenM] is how far the car had come before it.
  static PlaybackLap? of(
    List<StoredSample> session,
    int lapNumber, {
    Duration? duration,
    GeoPoint? origin,
    SessionScales? scales,
    double drivenM = 0,
  }) {
    final LapRows rows = LapRows.of(session, lapNumber, duration: duration);
    if (rows.to - rows.from < 1) return null;
    final List<StoredSample> lap = rows.lap;
    final LapMotion motion = LapMotion.ofRows(rows);
    final List<PlaybackChannel> available = channelsForLap(lap);
    final Map<String, List<double?>> values = rows.valuesOf(available);
    final List<DrivePhase>? phases = drivePhases(
      rows.rows,
    )?.sublist(rows.from, rows.to + 1);
    final Duration total =
        duration ??
        Duration(milliseconds: (motion.elapsedS.last * 1000).round());
    return PlaybackLap._(
      lapNumber: lapNumber,
      duration: total > Duration.zero ? total : const Duration(seconds: 1),
      startsRolling: rows.startsRolling,
      endsRolling: rows.endsRolling,
      positions: motion.positions,
      metres: motion.metres,
      elapsedS: motion.elapsedS,
      values: values,
      available: available,
      phases: phases,
      miniSectors: LapAnalysis.miniSectorIndexForSamples(lap),
      shape: LapShape.from(motion.positions, motion.metres, origin: origin),
      drive: DriveLap.from(
        motion: motion,
        values: values,
        origin: origin ?? motion.positions.first,
        phases: phases,
        scales: scales,
        drivenM: drivenM,
      ),
    );
  }

  final int lapNumber;
  final Duration duration;
  final bool startsRolling;
  final bool endsRolling;

  final List<GeoPoint> positions;

  /// Metres driven by each sample, to place the playhead on the gap's
  /// distance grid.
  final List<double> metres;
  final List<double> elapsedS;

  /// Every available channel's series.
  final Map<String, List<double?>> values;
  final List<PlaybackChannel> available;

  /// Where the car braked and accelerated, one per sample. Null when the lap
  /// cannot say.
  final List<DrivePhase>? phases;
  final List<int> miniSectors;
  final LapShape? shape;
  final DriveLap? drive;

  /// The longest step between samples that is not a dropout.
  double get gapS => dropoutGapS(elapsedS);

  /// Whether the car drove straight out of this lap and into [next].
  bool rollsInto(PlaybackLap? next) =>
      next != null &&
      next.lapNumber == lapNumber + 1 &&
      endsRolling &&
      next.startsRolling;
}

/// The line on the map around the start line, where the car is leaving one lap
/// and joining another. What is ahead of it there is the next lap's line, not
/// the start of its own.
class LapStretch {
  const LapStretch._({
    required this.positions,
    required this.metres,
    required this.elapsedS,
    required this.turns,
    required this.rows,
  });

  /// The end of [lap] and the start of [next], on [lap]'s clock.
  factory LapStretch.leaving(
    PlaybackLap lap,
    List<LapTurn> turns,
    PlaybackLap next,
    List<LapTurn> nextTurns,
  ) {
    final double reach = reachOf(lap, next);
    return LapStretch._joined(
      lap,
      turns,
      next,
      nextTurns,
      (reach, reach),
      atM: 0,
      atS: 0,
    );
  }

  /// The end of [previous] and the start of [lap], on [lap]'s clock.
  factory LapStretch.joining(
    PlaybackLap previous,
    List<LapTurn> previousTurns,
    PlaybackLap lap,
    List<LapTurn> turns,
  ) {
    final double reach = reachOf(previous, lap);
    return LapStretch._joined(
      previous,
      previousTurns,
      lap,
      turns,
      (previous.metres.last - reach, lap.metres.last - reach),
      atM: -previous.metres.last,
      atS: -previous.elapsedS.last,
    );
  }

  /// [a] from the first of [cut] on, then [b] as far as the second, with [a]
  /// starting at [atM] and [atS].
  factory LapStretch._joined(
    PlaybackLap a,
    List<LapTurn> aTurns,
    PlaybackLap b,
    List<LapTurn> bTurns,
    (double, double) cut, {
    required double atM,
    required double atS,
  }) {
    final int from = LapAnalysis.bracketFor(a.metres, cut.$1).$1;
    // Its first row is the last of the lap before it.
    const int skip = 1;
    final int to = LapAnalysis.bracketFor(b.metres, cut.$2).$1 + 1;
    final int joint = a.metres.length - from;
    final double bM = atM + a.metres.last;
    final double bS = atS + a.elapsedS.last;
    return LapStretch._(
      positions: <GeoPoint>[
        ...a.positions.skip(from),
        ...b.positions.take(to + 1).skip(skip),
      ],
      metres: <double>[
        for (final double m in a.metres.skip(from)) m + atM,
        for (final double m in b.metres.take(to + 1).skip(skip)) m + bM,
      ],
      elapsedS: <double>[
        for (final double s in a.elapsedS.skip(from)) s + atS,
        for (final double s in b.elapsedS.take(to + 1).skip(skip)) s + bS,
      ],
      turns: <LapTurn>[
        for (final LapTurn t in aTurns)
          if (t.apexIndex >= from) _moved(t, -from, atM, least: 0),
        for (final LapTurn t in bTurns)
          if (t.apexIndex >= skip && t.apexIndex <= to)
            _moved(t, joint - skip, bM, least: joint),
      ],
      rows: (from, a.metres.length, skip, to + 1),
    );
  }

  /// How far either side of the line the lap beside is shown: past the edge of
  /// a followed map, and never more than half of a short lap.
  static double reachOf(PlaybackLap a, PlaybackLap b) =>
      math.min(_reachM, math.min(a.metres.last, b.metres.last) / 2);

  static const double _reachM = 400;

  static LapTurn _moved(
    LapTurn turn,
    int by,
    double byM, {
    required int least,
  }) => LapTurn(
    corner: turn.corner,
    apexIndex: turn.apexIndex + by,
    apexM: turn.apexM + byM,
    startM: turn.startM + byM,
    endM: turn.endM + byM,
    // Braking can have begun before the part that is shown.
    brakeIndex: switch (turn.brakeIndex) {
      final int i when i + by >= least => i + by,
      _ => null,
    },
  );

  final List<GeoPoint> positions;
  final List<double> metres;
  final List<double> elapsedS;
  final List<LapTurn> turns;

  /// Which rows came from the two laps: from and to of each.
  final (int, int, int, int) rows;

  /// Something held for each row of the two laps, for each row of this.
  List<T> join<T>(List<T> a, List<T> b) => <T>[
    ...a.getRange(rows.$1, rows.$2),
    ...b.getRange(rows.$3, rows.$4),
  ];
}
