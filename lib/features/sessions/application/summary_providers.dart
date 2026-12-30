import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import 'score_message.dart';
import 'sessions_providers.dart';

/// What a session's best lap can be compared with.
enum BestLapStandingKind {
  /// The driver's own best here, in this car, before this session.
  againstPrevious,
  firstTimeHere,

  /// They have been here, but in another car.
  firstTimeInCar,

  /// They have been here without a lap that counted.
  firstBest,

  /// The server gave no reference and no reason that says why.
  unknown,
}

@immutable
class BestLapStanding {
  const BestLapStanding(this.kind, {this.previousBest});

  final BestLapStandingKind kind;

  /// Set only for [BestLapStandingKind.againstPrevious].
  final LapTime? previousBest;

  @override
  bool operator ==(Object other) =>
      other is BestLapStanding &&
      other.kind == kind &&
      other.previousBest == previousBest;

  @override
  int get hashCode => Object.hash(kind, previousBest);
}

final AutoDisposeProviderFamily<BestLapStanding, String>
bestLapStandingProvider = Provider.autoDispose.family<BestLapStanding, String>((
  Ref ref,
  String sessionId,
) {
  const BestLapStanding unknown = BestLapStanding(BestLapStandingKind.unknown);
  final StoredSession? session = ref
      .watch(sessionByIdProvider(sessionId))
      .valueOrNull;
  final StoredSessionSummary? summary = session?.summary;
  if (session == null || summary == null) return unknown;

  // A scaled reference is a lap from another car adjusted to this one, so it
  // is not a time this driver has set and not a "previous best".
  if (summary.paceReferenceSource == PaceReferenceSource.personalBestScaled) {
    return const BestLapStanding(BestLapStandingKind.firstTimeInCar);
  }
  if (summary.paceReference case final LapTime previous
      when summary.paceReferenceSource ==
          PaceReferenceSource.personalBestVehicle) {
    return BestLapStanding(
      BestLapStandingKind.againstPrevious,
      previousBest: previous,
    );
  }
  if (summary.scoreReasons.reasonFor(SessionScore.pace) !=
      ScoreReason.noReference) {
    return unknown;
  }

  // The server's "no reference" only means no earlier lap that counted.
  return BestLapStanding(
    ref.watch(isFirstVisitProvider(sessionId))
        ? BestLapStandingKind.firstTimeHere
        : BestLapStandingKind.firstBest,
  );
}, name: 'bestLapStanding');

/// Where a session's top speed was reached.
typedef TopSpeedSpot = ({GeoPoint position, int? lapNumber});

/// How far the fastest saved sample may sit from the server's top speed and
/// still be the same moment. Past this they are measuring different things,
/// and a dot would point at the wrong straight.
const double _sameSpeedMph = 1;

/// Null when the telemetry isn't there, or doesn't hold the server's figure.
final AutoDisposeProviderFamily<TopSpeedSpot?, String> topSpeedSpotProvider =
    Provider.autoDispose.family<TopSpeedSpot?, String>((
      Ref ref,
      String sessionId,
    ) {
      final double? top = ref.watch(
        sessionByIdProvider(sessionId).select(
          (AsyncValue<StoredSession?> s) => s.valueOrNull?.summary?.topSpeedMph,
        ),
      );
      final List<StoredSample>? samples = ref
          .watch(sessionTelemetryProvider(sessionId))
          .valueOrNull;
      if (top == null || samples == null || samples.isEmpty) return null;

      final StoredSample fastest = samples.reduce(
        (StoredSample a, StoredSample b) => b.speedMph > a.speedMph ? b : a,
      );
      if ((fastest.speedMph - top).abs() > _sameSpeedMph) return null;
      return (position: fastest.position, lapNumber: fastest.lapNumber);
    }, name: 'topSpeedSpot');
