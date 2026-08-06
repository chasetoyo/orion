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
/// A plain function so the radius rule can be tested without a container, the
/// same way `applyTrackFilters` is.
NearbyTrack? findNearestTrack({
  required List<StoredTrack> tracks,
  required GeoPoint? origin,
  Distance radius = kTrackProximityRadius,
}) {
  if (origin == null) return null;

  NearbyTrack? best;
  for (final StoredTrack track in tracks) {
    final GeoPoint? centre = track.center;
    // A track with no centre is not "at the equator" — it is unlocatable, and
    // the only honest thing to do with it is leave it out.
    if (centre == null) continue;

    final Distance distance = haversineBetween(origin, centre);
    if (distance.metres > radius.metres) continue;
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

  /// True when nothing was ever picked and this is the nearest track standing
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

/// The track the timer will use: what the driver picked, or the nearest one
/// when they have never picked anything.
///
/// A stored pick always wins. Overriding a deliberate choice because a phone
/// drove past somewhere is the kind of helpfulness that loses a session.
final Provider<AsyncValue<TimerTrack?>> timerTrackProvider =
    Provider<AsyncValue<TimerTrack?>>((Ref ref) {
      final AsyncValue<SelectedTrack?> selected = ref.watch(
        selectedTrackProvider,
      );

      return selected.whenData((SelectedTrack? track) {
        if (track != null) {
          return TimerTrack(track: track, isSuggestion: false);
        }

        final NearbyTrack? nearest = ref.watch(nearestTrackProvider);
        final StoredTrackConfig? config = nearest?.track.defaultConfig;
        if (nearest == null || config == null) return null;

        return TimerTrack(
          track: SelectedTrack(track: nearest.track, config: config),
          isSuggestion: true,
        );
      });
    }, name: 'timerTrack');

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
