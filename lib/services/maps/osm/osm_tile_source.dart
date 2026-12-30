import 'package:flutter/painting.dart';

import '../map_tile_source.dart';

/// OpenStreetMap's standard raster tiles.
///
/// Their usage policy is the reason for two details that look arbitrary:
///
/// * **The User-Agent identifies Orion.** A generic or absent one is blocked
///   outright, so the header is not optional decoration.
/// * **Zoom stops at 19.** That is as deep as the standard layer renders;
///   asking for 20 returns a 404, not a sharper tile.
///
/// Credit is the third condition, and it is the caller's job — `RlMap` always
/// paints the attribution notice and points it at [copyright].
///
/// Tiles are cached by the framework's [ImageCache] only, which means in
/// memory and for as long as the screen is up. That is deliberate for now: a
/// track preview is a handful of tiles looked at for a few seconds. Caching
/// them on disk would be a real offline win at a paddock with no signal, and
/// it belongs behind this same interface when it comes.
class OsmTileSource implements MapTileSource {
  const OsmTileSource();

  static const String _host = 'https://tile.openstreetmap.org';

  static const Map<String, String> _headers = <String, String>{
    'User-Agent': 'Orion/0.1 (+https://github.com/chasetoyo/orion)',
  };

  @override
  int get minZoom => 2;

  @override
  int get maxZoom => 19;

  @override
  Uri get copyright => Uri.parse('https://www.openstreetmap.org/copyright');

  @override
  bool get isImagery => false;

  @override
  bool get dimAtNight => true;

  @override
  ImageProvider tile(MapTile tile) => NetworkImage(
    '$_host/${tile.zoom}/${tile.x}/${tile.y}.png',
    headers: _headers,
  );
}
