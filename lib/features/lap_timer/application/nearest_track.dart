import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/location/location_providers.dart';
import '../../tracks/application/tracks_providers.dart';
import 'selected_track_controller.dart';

/// How close counts as "at a track".
///
/// A judgement call rather than a measurement: wide enough to cover a circuit,
/// its paddock and the hotel a driver wakes up in, narrow enough that the next
/// town over does not trigger it. Named so it can be tuned in one place.
const Distance kTrackProximityRadius = Distance.fromKilometres(25);

/// A track, and how far away it is.
@immutable
class NearbyTrack {
  const NearbyTrack({required this.track, required this.distance});

  final StoredTrack track;
  final Distance distance;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NearbyTrack &&
          other.track.id == track.id &&
          other.distance == distance;

  @override
  int get hashCode => Object.hash(track.id, distance);
}

/// The closest track within [radius], or null.
///
/// A null [radius] means no limit: whatever is closest, however far. That is
/// the timer's default pick rather than a claim about where the driver is —
/// "at a track" is the bounded question, and it keeps [kTrackProximityRadius].
///
/// A plain function so the radius rule can be tested without a container, the
/// same way `applyTrackFilters` is.
NearbyTrack? findNearestTrack({
  required List<StoredTrack> tracks,
  required GeoPoint? origin,
  Distance? radius = kTrackProximityRadius,
}) {
  if (origin == null) return null;

  NearbyTrack? best;
  for (final StoredTrack track in tracks) {
    final GeoPoint? centre = track.center;
    // A track with no centre is not "at the equator" — it is unlocatable, and
    // the only honest thing to do with it is leave it out.
    if (centre == null) continue;

    final Distance distance = haversineBetween(origin, centre);
    if (radius != null && distance.metres > radius.metres) continue;
    if (best == null || distance.metres < best.distance.metres) {
      best = NearbyTrack(track: track, distance: distance);
    }
  }
  return best;
}

final Provider<NearbyTrack?> nearestTrackProvider = Provider<NearbyTrack?>((
  Ref ref,
) {
  return findNearestTrack(
    tracks:
        ref.watch(storedTracksProvider).valueOrNull ?? const <StoredTrack>[],
    origin: ref.watch(currentPositionProvider).valueOrNull,
  );
}, name: 'nearestTrack');

/// The closest track in the catalogue at any distance, or null when the phone
/// does not know where it is.
///
/// What the timer stands up when the driver has never picked anything. An
/// unpicked timer used to fall back to [nearestTrackProvider] and so showed an
/// empty screen to everyone outside the 25 km ring — which is every driver at
/// home, on the first launch and after a cache clear. A far-away circuit is a
/// worse guess than a near one, but it is a screen with a track on it, and the
/// nudges beside it already say "no nearby tracks found" and offer the pen.
final Provider<NearbyTrack?> closestTrackProvider = Provider<NearbyTrack?>((
  Ref ref,
) {
  return findNearestTrack(
    tracks:
        ref.watch(storedTracksProvider).valueOrNull ?? const <StoredTrack>[],
    origin: ref.watch(currentPositionProvider).valueOrNull,
    radius: null,
  );
}, name: 'closestTrack');

/// True when the phone knows where it is and no track in the catalog is
/// anywhere near it.
///
/// The signal behind the offer to draw one. Deliberately false while anything
/// is still unknown: a position that has not arrived, or a catalog that has not
/// finished loading, would otherwise tell every driver on the tab that they are
/// somewhere new — which is the fastest imaginable way to fill Perseus with
/// duplicate tracks.
final Provider<bool> notAtAnyKnownTrackProvider = Provider<bool>((Ref ref) {
  if (ref.watch(currentPositionProvider).valueOrNull == null) return false;

  final List<StoredTrack>? tracks = ref.watch(storedTracksProvider).valueOrNull;
  if (tracks == null || tracks.isEmpty) return false;

  return ref.watch(nearestTrackProvider) == null;
}, name: 'notAtAnyKnownTrack');

/// What the timer screen shows, and whether the driver chose it.
@immutable
class TimerTrack {
  const TimerTrack({required this.track, required this.isSuggestion});

  final SelectedTrack track;

  /// True when nothing was ever picked and this is the closest track standing
  /// in. The screen commits it on Start; until then it is only an offer.
  final bool isSuggestion;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimerTrack &&
          other.track.config.id == track.config.id &&
          other.isSuggestion == isSuggestion;

  @override
  int get hashCode => Object.hash(track.config.id, isSuggestion);
}

/// The track the timer will use: what the driver picked, or the closest one
/// when they have never picked anything.
///
/// A stored pick always wins. Overriding a deliberate choice because a phone
/// drove past somewhere is the kind of helpfulness that loses a session.
///
/// The stand-in is [closestTrackProvider], not [nearestTrackProvider] — an
/// unpicked timer should open on a track and let the nudges argue about which
/// one, rather than open on nothing at all.
final Provider<AsyncValue<TimerTrack?>> timerTrackProvider =
    Provider<AsyncValue<TimerTrack?>>((Ref ref) {
      final AsyncValue<SelectedTrack?> selected = ref.watch(
        selectedTrackProvider,
      );
      final SelectedTrack? picked = selected.valueOrNull;
      if (picked != null) {
        return AsyncData<TimerTrack?>(
          TimerTrack(track: picked, isSuggestion: false),
        );
      }
      if (selected.isLoading) return const AsyncLoading<TimerTrack?>();

      final NearbyTrack? closest = ref.watch(closestTrackProvider);
      final StoredTrackConfig? config = closest?.track.defaultConfig;
      if (closest != null && config != null) {
        return AsyncData<TimerTrack?>(
          TimerTrack(
            track: SelectedTrack(track: closest.track, config: config),
            isSuggestion: true,
          ),
        );
      }

      // Nothing to stand up *yet* is not the same as nothing to stand up. The
      // first fix and the catalogue both arrive after the tab is built, and
      // announcing "no track selected" in the gap makes every cold start blink
      // through an empty screen on its way to a perfectly good one.
      final bool settling =
          ref.watch(currentPositionProvider).isLoading ||
          ref.watch(storedTracksProvider).isLoading;
      return settling
          ? const AsyncLoading<TimerTrack?>()
          : const AsyncData<TimerTrack?>(null);
    }, name: 'timerTrack');

/// How far the phone is from the track the timer is pointed at.
///
/// Null when either end is unknown — no fix, or a track with no centre — and
/// an unknown distance is never an objection. The timer defaults to the closest
/// track in the catalogue rather than to nothing, so that default can easily be
/// a circuit in another state; this is what lets Start say so before a driver
/// records a session on their sofa.
final Provider<Distance?> timerTrackDistanceProvider = Provider<Distance?>((
  Ref ref,
) {
  final GeoPoint? origin = ref.watch(currentPositionProvider).valueOrNull;
  final GeoPoint? centre = ref
      .watch(timerTrackProvider)
      .valueOrNull
      ?.track
      .track
      .center;
  if (origin == null || centre == null) return null;
  return haversineBetween(origin, centre);
}, name: 'timerTrackDistance');

/// A nearer track than the one selected, worth offering to switch to.
///
/// Null when nothing is selected — that case is already answered by
/// [timerTrackProvider] standing the nearest track up as the choice, and
/// offering to switch to the track already on screen would be nonsense.
final Provider<NearbyTrack?> trackSwitchSuggestionProvider =
    Provider<NearbyTrack?>((Ref ref) {
      final SelectedTrack? selected = ref
          .watch(selectedTrackProvider)
          .valueOrNull;
      if (selected == null) return null;

      final NearbyTrack? nearest = ref.watch(nearestTrackProvider);
      if (nearest == null) return null;
      if (nearest.track.id == selected.track.id) return null;
      return nearest;
    }, name: 'trackSwitchSuggestion');
