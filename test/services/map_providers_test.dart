import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/config/app_config.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/services/maps/map_providers.dart';
import 'package:orion/services/maps/map_tile_source.dart';
import 'package:orion/services/maps/osm/osm_tile_source.dart';

void main() {
  MapTileSource source(String token) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        appConfigProvider.overrideWithValue(
          AppConfig(
            environment: AppEnvironment.dev,
            apiBaseUrl: '',
            connectTimeout: Duration.zero,
            receiveTimeout: Duration.zero,
            mqttHost: '',
            mqttPort: 0,
            firebaseAuthEmulatorHost: '',
            mapboxToken: token,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container.read(replayTileSourceProvider);
  }

  test('replays use satellite tiles with a token and OSM without', () {
    expect(source(''), isA<OsmTileSource>());

    final MapTileSource satellite = source('pk.test');
    expect(satellite.isImagery, isTrue);
    expect(
      (satellite.tile(const MapTile(zoom: 17, x: 3, y: 5)) as NetworkImage).url,
      'https://api.mapbox.com/v4/mapbox.satellite/17/3/5@2x.jpg90'
      '?access_token=pk.test',
    );
  });
}
