import 'package:flutter/foundation.dart';

/// What the editor is editing, and where it will be saved.
///
/// A sealed type rather than a mode enum plus loose ids: the ids a given mode
/// needs are exactly the ones its case carries, so there is no such thing as
/// an edit with no config id to reach for.
///
/// Value equality is not decoration — the controller is a provider family
/// keyed on this, so two `EditConfig`s for the same layout must be the same
/// key or the driver gets a fresh empty draft every rebuild.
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

/// Change a published layout's geometry or its name.
class EditConfig extends TrackEditorTarget {
  const EditConfig({required this.trackId, required this.configId});

  @override
  final String trackId;
  final String configId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EditConfig &&
          other.trackId == trackId &&
          other.configId == configId;

  @override
  int get hashCode => Object.hash(EditConfig, trackId, configId);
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
