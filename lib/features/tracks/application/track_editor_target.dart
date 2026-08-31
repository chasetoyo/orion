import 'package:flutter/foundation.dart';

/// What the editor is editing, and where it will be saved.
///
/// A sealed type rather than a mode enum plus loose ids: the ids a given mode
/// needs are exactly the ones its case carries, so there is no such thing as
/// a write with no track id to reach for.
///
/// Value equality is not decoration — the controller is a provider family
/// keyed on this, so two targets for the same track must be the same key or
/// the driver gets a fresh empty draft every rebuild.
///
/// A published layout's geometry is not one of these. Timing lines are what a
/// lap was measured against, and a season of laps compared against a start
/// line that has since moved is a leaderboard of different distances. A
/// layout drawn wrong is deleted and drawn again, which costs the laps that
/// were wrong along with it.
@immutable
sealed class TrackEditorTarget {
  const TrackEditorTarget();

  /// Null when the track does not exist yet.
  String? get trackId;

  /// Whether this target places geometry. Editing a track's name and types
  /// does not, so it opens the details screen directly.
  bool get needsMap => true;

  bool get needsTrackName => false;

  bool get needsLayoutName => true;
}

/// Create a track, then its first layout. Two requests, in that order.
class NewTrack extends TrackEditorTarget {
  const NewTrack();

  @override
  String? get trackId => null;

  @override
  bool get needsTrackName => true;

  @override
  bool operator ==(Object other) => other is NewTrack;

  @override
  int get hashCode => (NewTrack).hashCode;
}

/// Add a layout to a track that already exists — mine or a seeded circuit.
class NewConfig extends TrackEditorTarget {
  const NewConfig(this.trackId);

  @override
  final String trackId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is NewConfig && other.trackId == trackId;

  @override
  int get hashCode => Object.hash(NewConfig, trackId);
}

/// Change a track's own name and types. No geometry, so no map step.
class EditTrack extends TrackEditorTarget {
  const EditTrack(this.trackId);

  @override
  final String trackId;

  @override
  bool get needsMap => false;

  @override
  bool get needsTrackName => true;

  @override
  bool get needsLayoutName => false;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is EditTrack && other.trackId == trackId;

  @override
  int get hashCode => Object.hash(EditTrack, trackId);
}
