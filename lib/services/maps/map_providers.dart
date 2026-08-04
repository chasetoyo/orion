import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'map_tile_source.dart';
import 'osm/osm_tile_source.dart';

/// **The swap point.** Overridden in tests with a fake that serves a solid
/// square instead of reaching the network.
final Provider<MapTileSource> mapTileSourceProvider = Provider<MapTileSource>(
  (Ref ref) => const OsmTileSource(),
  name: 'mapTileSource',
);
