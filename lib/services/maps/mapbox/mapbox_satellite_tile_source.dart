import 'package:flutter/painting.dart';

import '../map_tile_source.dart';

/// Mapbox's satellite photographs, as raster tiles.
///
/// Billed per tile past the monthly free tier, on the account behind
/// [accessToken]. Using them obliges the map to show Mapbox's logo and credits,
/// which `PlaybackGroundMap` hands to `RlMap`.
class MapboxSatelliteTileSource implements MapTileSource {
  const MapboxSatelliteTileSource(this.accessToken);

  /// A public (`pk.`) token. It ships inside the app, so never a secret one.
  final String accessToken;

  @override
  int get minZoom => 2;

  /// Most of the world has no sharper photographs than zoom 18, so going
  /// deeper would only buy blurrier tiles.
  @override
  int get maxZoom => 19;

  @override
  Uri get copyright => Uri.parse('https://www.mapbox.com/about/maps/');

  @override
  bool get isImagery => true;

  @override
  bool get dimAtNight => false;

  @override
  ImageProvider tile(MapTile tile) => NetworkImage(
    'https://api.mapbox.com/v4/mapbox.satellite/'
    '${tile.zoom}/${tile.x}/${tile.y}@2x.jpg90?access_token=$accessToken',
  );
}
