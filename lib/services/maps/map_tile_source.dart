import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// One square of a raster map, addressed the way every slippy-map server
/// addresses them: a zoom level and a column/row inside that level's grid.
@immutable
class MapTile {
  const MapTile({required this.zoom, required this.x, required this.y});

  final int zoom;
  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapTile && other.zoom == zoom && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(zoom, x, y);

  @override
  String toString() => 'MapTile($zoom/$x/$y)';
}

/// The app's entire dependency on a map provider.
///
/// `RlMap` asks for tiles through this and knows nothing about who draws them.
/// Moving off OpenStreetMap — to a paid provider with an API key, to a
/// self-hosted style, to a bundled offline pack — is one new implementation
/// plus one line in `map_providers.dart`.
///
/// An [ImageProvider] rather than bytes because that is what hands the caller
/// the framework's own decode and memory cache; an implementation that fetches
/// bytes itself would be re-solving both.
abstract interface class MapTileSource {
  /// The zoom range the provider actually serves. Zooming is clamped to it,
  /// so asking for a level that 404s is not possible.
  int get minZoom;
  int get maxZoom;

  /// Where the attribution notice points. Showing credit is a condition of
  /// use, not decoration — see `OsmTileSource`.
  Uri get copyright;

  /// Photographs of the ground rather than a drawn map.
  bool get isImagery;

  /// Whether the tiles are drawn for a light screen, and need darkening on a
  /// dark one.
  bool get dimAtNight;

  ImageProvider tile(MapTile tile);
}
