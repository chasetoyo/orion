import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../http/http_providers.dart';
import 'map_tile_source.dart';
import 'mapbox/mapbox_satellite_tile_source.dart';
import 'osm/osm_tile_source.dart';

/// **The swap point.** Overridden in tests with a fake that serves a solid
/// square instead of reaching the network.
final Provider<MapTileSource> mapTileSourceProvider = Provider<MapTileSource>(
  (Ref ref) => const OsmTileSource(),
  name: 'mapTileSource',
);

/// What a replay is drawn over: satellite imagery, or the ordinary map in a
/// build with no Mapbox token.
final Provider<MapTileSource> replayTileSourceProvider =
    Provider<MapTileSource>((Ref ref) {
      final String token = ref.watch(appConfigProvider).mapboxToken;
      return token.isEmpty
          ? ref.watch(mapTileSourceProvider)
          : MapboxSatelliteTileSource(token);
    }, name: 'replayTileSource');
