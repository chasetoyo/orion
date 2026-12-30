import 'dart:ui' show Brightness;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../http/http_providers.dart';
import 'map_tile_source.dart';
import 'mapbox/mapbox_satellite_tile_source.dart';
import 'openfreemap/open_free_map_client.dart';
import 'openfreemap/open_free_map_tile_source.dart';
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

final Provider<OpenFreeMapClient> _openFreeMapClientProvider =
    Provider<OpenFreeMapClient>(
      (Ref ref) => OpenFreeMapClient(),
      name: 'openFreeMapClient',
    );

/// The free drive map: roads and water in the app's own colours, with nothing
/// written on it.
final ProviderFamily<MapTileSource, Brightness> roadMapTileSourceProvider =
    Provider.family<MapTileSource, Brightness>((
      Ref ref,
      Brightness brightness,
    ) {
      final AppPalette palette = brightness == Brightness.dark
          ? AppPalette.dark()
          : AppPalette.light();
      return OpenFreeMapTileSource(
        client: ref.watch(_openFreeMapClientProvider),
        colors: RoadMapColors(
          land: palette.mapLand,
          water: palette.mapWater,
          majorRoad: palette.mapMajorRoad,
          minorRoad: palette.mapMinorRoad,
        ),
      );
    }, name: 'roadMapTileSource');
