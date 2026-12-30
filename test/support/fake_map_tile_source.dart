import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:orion/services/maps/map_tile_source.dart';

/// A [MapTileSource] that serves the same one-pixel image for every tile and
/// records what was asked for.
///
/// Widget tests must never reach tile.openstreetmap.org — it would be slow,
/// flaky, and rude to a volunteer-funded service. What the tests actually care
/// about is which tiles a camera asks for, which [requested] answers.
class FakeMapTileSource implements MapTileSource {
  FakeMapTileSource({this.isImagery = false});

  @override
  final bool isImagery;

  @override
  bool get dimAtNight => !isImagery;

  final List<MapTile> requested = <MapTile>[];

  /// A 1×1 transparent PNG — the smallest thing that decodes cleanly.
  static final Uint8List _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUA'
    'AXpeqz8AAAAASUVORK5CYII=',
  );

  @override
  int get minZoom => 2;

  @override
  int get maxZoom => 19;

  @override
  Uri get copyright => Uri.parse('https://example.test/copyright');

  @override
  ImageProvider tile(MapTile tile) {
    requested.add(tile);
    return MemoryImage(_pixel);
  }
}
