import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import 'lap_analysis.dart';

/// Something the driver asks of the tyres, and the g it starts counting at.
enum LoadKind {
  // Perseus finds brake points and corner exits with the same two figures.
  braking(0.15),
  // Enough to be turning rather than correcting.
  cornering(0.35),
  accelerating(0.10);

  const LoadKind(this.fromG);

  final double fromG;
}

/// Where in a lap one [LoadKind] happened, and how hard.
@immutable
class LoadTrace {
  const LoadTrace({required this.kind, required this.g, required this.share});

  final LoadKind kind;

  /// One per sample; zero where the car wasn't doing this.
  final List<double> g;

  /// The fraction of the lap's time spent doing it. The three don't add up to
  /// one: a car can brake and turn at once, or do neither.
  final double share;

  double get peakG => g.reduce(math.max);
}

/// One lap by what was asked of the tyres, along the lap's own distance.
@immutable
class LapLoad {
  const LapLoad({
    required this.progress,
    required this.traces,
    required this.sectorEnds,
  });

  /// How far round the lap each sample is, 0 to 1.
  final List<double> progress;
  final List<LoadTrace> traces;

  /// Where each sector ends, 0 to 1, the last being 1. Empty without sectors.
  final List<double> sectorEnds;
}

/// How many samples either side a reading is averaged with, so a bump is not
/// drawn as a dab of the brakes.
const int _smoothing = 2;

/// Null when the lap's g can't be read: the device's axes couldn't be matched
/// to the car's, it recorded none, or the car never moved.
LapLoad? lapLoad(
  List<StoredSample> samples, {
  required ApiSessionGg gg,
  required Iterable<ApiLapSegment> segments,
}) {
  if (!gg.aligned || samples.length < 2) return null;

  final List<double> metres = <double>[0];
  for (int i = 1; i < samples.length; i++) {
    metres.add(
      metres.last +
          haversineBetween(samples[i - 1].position, samples[i].position).metres,
    );
  }
  final double length = metres.last;
  final double duration = samples.last.elapsedS - samples.first.elapsedS;
  if (length <= 0 || duration <= 0) return null;

  // The device can be mounted at an angle. Perseus works the angle out and
  // leaves the samples as recorded, so it is applied here.
  final double angle = gg.rotationRad ?? 0;
  final double cos = math.cos(angle);
  final double sin = math.sin(angle);
  final List<double> along = _smooth(<double>[
    for (final StoredSample s in samples) s.accelX * cos + s.accelY * sin,
  ]);
  final List<double> across = _smooth(<double>[
    for (final StoredSample s in samples) s.accelY * cos - s.accelX * sin,
  ]);

  LoadTrace trace(LoadKind kind, double Function(int i) read) {
    final List<double> g = <double>[
      for (int i = 0; i < samples.length; i++)
        if (read(i) case final double v when v >= kind.fromG) v else 0,
    ];
    double active = 0;
    for (int i = 1; i < samples.length; i++) {
      if (g[i] > 0) active += samples[i].elapsedS - samples[i - 1].elapsedS;
    }
    return LoadTrace(kind: kind, g: g, share: active / duration);
  }

  final List<LoadTrace> traces = <LoadTrace>[
    trace(LoadKind.braking, (int i) => -along[i]),
    trace(LoadKind.cornering, (int i) => across[i].abs()),
    trace(LoadKind.accelerating, (int i) => along[i]),
  ];
  if (traces.every((LoadTrace t) => t.share == 0)) return null;

  final List<double> times = <double>[
    for (final StoredSample s in samples) s.elapsedS,
  ];
  double progressAt(int offsetMs) {
    final (int i, double t) = LapAnalysis.bracketFor(
      times,
      times.first + offsetMs / 1000,
    );
    return (metres[i] + (metres[i + 1] - metres[i]) * t) / length;
  }

  final List<ApiLapSegment> ordered = <ApiLapSegment>[...segments]
    ..sort(
      (ApiLapSegment a, ApiLapSegment b) =>
          a.segmentIndex.compareTo(b.segmentIndex),
    );
  // A lap can lack a sector where GPS dropped out, and the rest would then be
  // labelled one out.
  final bool whole = <int>[
    for (int i = 0; i < ordered.length; i++) ordered[i].segmentIndex - i,
  ].every((int off) => off == 0);

  return LapLoad(
    progress: <double>[for (final double m in metres) m / length],
    traces: traces,
    sectorEnds: !whole || ordered.isEmpty
        ? const <double>[]
        : <double>[
            for (final ApiLapSegment s in ordered.skip(1))
              progressAt(s.entryOffsetMs),
            1,
          ],
  );
}

List<double> _smooth(List<double> values) => <double>[
  for (int i = 0; i < values.length; i++)
    () {
      final int from = math.max(0, i - _smoothing);
      final int to = math.min(values.length - 1, i + _smoothing);
      double sum = 0;
      for (int k = from; k <= to; k++) {
        sum += values[k];
      }
      return sum / (to - from + 1);
    }(),
];
