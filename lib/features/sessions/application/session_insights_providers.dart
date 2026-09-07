import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/track_config_names.dart';
import 'sessions_providers.dart';

/// Where the time is, for one session.
///
/// Fetched on demand and not cached to disk, unlike the summary. The ranking
/// is derived from rows Perseus already holds and is cheap to re-ask for; a
/// second local copy would only need its own invalidation story the first time
/// a session is recomputed after a late backfill chunk lands.
///
/// **An empty list is a success.** A configuration with no split lines and no
/// corners answers `200` with nothing in it, which means *not available at
/// this track* — the screen renders that, and only a transport failure reaches
/// the error branch.
final AutoDisposeFutureProviderFamily<ApiSessionOpportunities, String>
sessionOpportunitiesProvider = FutureProvider.autoDispose
    .family<ApiSessionOpportunities, String>((Ref ref, String sessionId) async {
      final Result<ApiSessionOpportunities> result = await ref
          .watch(sessionsApiProvider)
          .opportunities(sessionId);
      return switch (result) {
        Ok<ApiSessionOpportunities>(:final ApiSessionOpportunities value) =>
          value,
        Err<ApiSessionOpportunities>(:final AppFailure failure) =>
          throw failure,
      };
    }, name: 'sessionOpportunities');

/// The lap × segment matrix behind that ranking.
final AutoDisposeFutureProviderFamily<ApiSessionSegments, String>
sessionSegmentsProvider = FutureProvider.autoDispose
    .family<ApiSessionSegments, String>((Ref ref, String sessionId) async {
      final Result<ApiSessionSegments> result = await ref
          .watch(sessionsApiProvider)
          .segments(sessionId);
      return switch (result) {
        Ok<ApiSessionSegments>(:final ApiSessionSegments value) => value,
        Err<ApiSessionSegments>(:final AppFailure failure) => throw failure,
      };
    }, name: 'sessionSegments');

/// The lap × corner matrix, and the per-corner ranking by speed left behind.
final AutoDisposeFutureProviderFamily<ApiSessionCorners, String>
sessionCornersProvider = FutureProvider.autoDispose
    .family<ApiSessionCorners, String>((Ref ref, String sessionId) async {
      final Result<ApiSessionCorners> result = await ref
          .watch(sessionsApiProvider)
          .corners(sessionId);
      return switch (result) {
        Ok<ApiSessionCorners>(:final ApiSessionCorners value) => value,
        Err<ApiSessionCorners>(:final AppFailure failure) => throw failure,
      };
    }, name: 'sessionCorners');

/// The friction circle, and whether its axes mean anything.
final AutoDisposeFutureProviderFamily<ApiSessionGg, String> sessionGgProvider =
    FutureProvider.autoDispose.family<ApiSessionGg, String>((
      Ref ref,
      String sessionId,
    ) async {
      final Result<ApiSessionGg> result = await ref
          .watch(sessionsApiProvider)
          .gg(sessionId);
      return switch (result) {
        Ok<ApiSessionGg>(:final ApiSessionGg value) => value,
        Err<ApiSessionGg>(:final AppFailure failure) => throw failure,
      };
    }, name: 'sessionGg');

/// A session id plus which channel to colour its trace by.
typedef TraceKey = ({String sessionId, TraceChannel channel, int? lapNumber});

/// A downsampled GPS trace, coloured by one channel.
///
/// The point budget is left at the endpoint's own default: the server picks it
/// to suit a map a few hundred pixels wide, which is exactly what this draws
/// on.
final AutoDisposeFutureProviderFamily<ApiSessionTrace, TraceKey>
sessionTraceProvider = FutureProvider.autoDispose
    .family<ApiSessionTrace, TraceKey>((Ref ref, TraceKey key) async {
      final Result<ApiSessionTrace> result = await ref
          .watch(sessionsApiProvider)
          .trace(key.sessionId, channel: key.channel, lap: key.lapNumber);
      return switch (result) {
        Ok<ApiSessionTrace>(:final ApiSessionTrace value) => value,
        Err<ApiSessionTrace>(:final AppFailure failure) => throw failure,
      };
    }, name: 'sessionTrace');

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
