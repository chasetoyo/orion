import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_track.dart';

/// How far outside the recorded geometry still counts as "at the track".
///
/// A circuit's stored geometry is its racing line, not its property boundary:
/// pit lane, paddock, false grid and run-off all sit outside it, and a driver
/// sitting in the pits has emphatically not left. Generous on purpose —
/// ending a session early loses a drive, ending it late costs a little
/// stationary GPS.
const Distance trackBoundsMargin = Distance.fromMetres(500);

/// Last resort when a configuration has no drawable geometry and no length
/// either. Big enough to contain any circuit in the seed catalogue.
const Distance fallbackTrackRadius = Distance.fromMetres(2000);

/// The area a session is considered to be happening within.
///
/// Three sources in descending fidelity, because roughly half the seeded
/// configurations have no sampled driving line — the fallbacks are the common
/// path, not an edge case:
///
/// 1. the sampled driving line's vertices, which is the actual shape of the
///    circuit;
/// 2. the corner apexes, the same fallback the layout painter uses;
/// 3. the venue's centre point with a radius derived from the lap length,
///    treating the lap as a circle (`r = length / 2π`) and padding hard.
///
/// Null only when there is no geometry, no length *and* no centre — a track
/// the app knows the name of and nothing else. Callers treat that as "cannot
/// detect leaving", not as "always outside".
GeoBounds? trackBoundsFor({
  required StoredTrackConfig config,
  GeoPoint? trackCentre,
  Distance margin = trackBoundsMargin,
}) {
  final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
  if (path != null) {
    final GeoBounds? bounds = GeoBounds.fromPoints(path.vertices);
    if (bounds != null) return bounds.padded(margin);
  }

  final List<GeoPoint> corners = TrackGeometry.parsePoints(config.corners);
  if (corners.length >= 3) {
    final GeoBounds? bounds = GeoBounds.fromPoints(corners);
    if (bounds != null) return bounds.padded(margin);
  }

  // The start line is two points, which is a poor shape for a circuit but a
  // real position for one — better than giving up while a location is known.
  final GeoSegment? startLine = TrackGeometry.parseSegment(
    config.startLine ?? config.finishLine,
  );
  final GeoPoint? centre = trackCentre ?? startLine?.midpoint;
  if (centre == null) return null;

  return GeoBounds.around(centre, _radiusFor(config) + margin);
}

/// A lap of [length] metres, taken as a circle, encloses a radius of
/// `length / 2π`. Wrong in detail for every real circuit — none of them are
/// circles — but the right order of magnitude, which is all a containment
/// test padded by half a kilometre needs.
Distance _radiusFor(StoredTrackConfig config) {
  final Distance? length = config.length;
  if (length == null || length.metres <= 0) return fallbackTrackRadius;
  return Distance.fromMetres(length.metres / (2 * 3.14159265358979));
}

/// Adds two distances. Small enough not to earn a place on [Distance] itself,
/// which is deliberately arithmetic-free beyond unit conversion.
extension on Distance {
  Distance operator +(Distance other) =>
      Distance.fromMetres(metres + other.metres);
}
