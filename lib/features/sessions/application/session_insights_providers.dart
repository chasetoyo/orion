import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/track_config_names.dart';
import 'saved_session_data.dart';
import 'sessions_providers.dart';

/// Where the time is, for one session.
///
/// **An empty list is a success.** A configuration with no split lines and no
/// corners answers `200` with nothing in it, which means *not available at
/// this track* — the screen renders that, and only a transport failure reaches
/// the error branch.
final AutoDisposeStreamProviderFamily<ApiSessionOpportunities, String>
sessionOpportunitiesProvider = StreamProvider.autoDispose
    .family<ApiSessionOpportunities, String>(
      (Ref ref, String sessionId) =>
          watchSaved(ref, sessionId, opportunitiesPiece),
      name: 'sessionOpportunities',
    );

/// The lap × segment matrix behind that ranking.
final AutoDisposeStreamProviderFamily<ApiSessionSegments, String>
sessionSegmentsProvider = StreamProvider.autoDispose
    .family<ApiSessionSegments, String>(
      (Ref ref, String sessionId) => watchSaved(ref, sessionId, segmentsPiece),
      name: 'sessionSegments',
    );

/// What every lap did through every turn. Empty on a layout with no corners.
final AutoDisposeStreamProviderFamily<ApiSessionCorners, String>
sessionCornersProvider = StreamProvider.autoDispose
    .family<ApiSessionCorners, String>(
      (Ref ref, String sessionId) => watchSaved(ref, sessionId, cornersPiece),
      name: 'sessionCorners',
    );

/// The friction circle, and whether its axes mean anything.
final AutoDisposeStreamProviderFamily<ApiSessionGg, String> sessionGgProvider =
    StreamProvider.autoDispose.family<ApiSessionGg, String>(
      (Ref ref, String sessionId) => watchSaved(ref, sessionId, ggPiece),
      name: 'sessionGg',
    );

/// Whether the layout this session was driven on carries a racing line.
///
/// The one piece of geometry the app has to reason about itself. Perseus
/// flattens every bad-request cause on the analysis routes to one opaque
/// `{"error":"invalid request"}`, so a 400 from the delta endpoint cannot be
/// told apart on the wire from "these two laps share no distance range" — and
/// those need different sentences. The app already holds `sample_driving_line`
/// for every cached configuration, so it answers the question locally and
/// never asks a question it knows the answer to.
///
/// Null means *we don't know*: the session has no configuration, or the
/// catalogue hasn't cached it yet. A caller treats that as "try the request" —
/// guessing "no line" would hide a working feature from a driver whose track
/// list is merely cold.
final AutoDisposeFutureProviderFamily<bool?, String>
sessionHasRacingLineProvider = FutureProvider.autoDispose.family<bool?, String>(
  (Ref ref, String sessionId) async {
    final StoredSession? session = await ref.watch(
      sessionByIdProvider(sessionId).future,
    );
    final String? configId = session?.trackConfigId;
    if (configId == null) return null;

    final StoredTrackConfig? config = ref.watch(
      trackConfigsByIdProvider,
    )[configId];
    if (config == null) return null;

    return TrackGeometry.parsePath(config.sampleDrivingLine) != null;
  },
  name: 'sessionHasRacingLine',
);
