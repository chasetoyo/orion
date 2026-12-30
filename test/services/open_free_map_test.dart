import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/maps/map_tile_source.dart';
import 'package:orion/services/maps/openfreemap/open_free_map_client.dart';
import 'package:orion/services/maps/openfreemap/open_free_map_tile_source.dart';
import 'package:orion/services/maps/openfreemap/vector_tile.dart';

List<int> _varint(int value) => <int>[
  for (; value > 0x7F; value >>= 7) (value & 0x7F) | 0x80,
  value,
];

List<int> _field(int number, List<int> bytes) => <int>[
  ..._varint(number << 3 | 2),
  ..._varint(bytes.length),
  ...bytes,
];

List<int> _feature(int type, List<int> geometry, {List<int>? tags}) =>
    _field(2, <int>[
      if (tags != null) ..._field(2, tags),
      ..._varint(3 << 3),
      type,
      ..._field(4, geometry),
    ]);

/// A road from the corner to the middle, a footpath, a square with a road's
/// class, and a triangular lake.
final Uint8List _tile = Uint8List.fromList(<int>[
  ..._field(3, <int>[
    ..._field(1, utf8.encode('water')),
    ..._feature(3, <int>[9, 0, 0, 18, 200, 1, 0, 0, 200, 1, 15]),
    ..._varint(5 << 3),
    ..._varint(100),
  ]),
  ..._field(3, <int>[
    ..._field(1, utf8.encode('transportation')),
    ..._field(3, utf8.encode('class')),
    ..._field(4, _field(1, utf8.encode('primary'))),
    ..._field(4, _field(1, utf8.encode('path'))),
    ..._feature(2, <int>[9, 0, 0, 10, 100, 100], tags: <int>[0, 0]),
    ..._feature(2, <int>[9, 0, 0, 10, 100, 0], tags: <int>[0, 1]),
    ..._feature(3, <int>[9, 0, 0, 18, 10, 0, 0, 10, 15], tags: <int>[0, 0]),
    ..._varint(5 << 3),
    ..._varint(100),
  ]),
]);

void main() {
  group('reading a tile', () {
    test('keeps the water and the roads, in shares of the tile', () {
      final VectorTile tile = decodeVectorTile(_tile);
      expect(tile.water, <List<double>>[
        <double>[0, 0, 1, 0, 1, 1],
      ]);
      expect(tile.majorRoads, <List<double>>[
        <double>[0, 0, 0.5, 0.5],
      ]);
      expect(tile.minorRoads, isEmpty);
    });

    test('an empty tile is open country', () {
      expect(decodeVectorTile(Uint8List(0)).majorRoads, isEmpty);
    });

    test('something else throws rather than drawing nonsense', () {
      expect(
        () => decodeVectorTile(utf8.encode('<html>Not found</html>')),
        throwsA(anything),
      );
    });
  });

  group('fetching tiles', () {
    const MapTile place = MapTile(zoom: 14, x: 3, y: 5);
    late Directory folder;
    late List<Uri> asked;
    late bool online;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('tiles');
      asked = <Uri>[];
      online = true;
    });
    tearDown(() => folder.deleteSync(recursive: true));

    OpenFreeMapClient client() => OpenFreeMapClient(
      directory: () async => folder,
      fetch: (Uri uri) async {
        asked.add(uri);
        if (!online) throw const SocketException('offline');
        return uri == OpenFreeMapClient.index
            ? utf8.encode('{"tiles":["https://tiles.test/v1/{z}/{x}/{y}.pbf"]}')
            : _tile;
      },
    );

    test('asks where the tiles are, then for the tile, once', () async {
      final OpenFreeMapClient maps = client();
      await Future.wait(<Future<VectorTile>>[
        maps.tile(place),
        maps.tile(place),
      ]);
      expect(asked, <Uri>[
        OpenFreeMapClient.index,
        Uri.parse('https://tiles.test/v1/14/3/5.pbf'),
      ]);
    });

    test('the next launch reads it from the phone, with no signal', () async {
      await client().tile(place);
      asked.clear();
      online = false;
      expect((await client().tile(place)).majorRoads, hasLength(1));
      expect(asked, isEmpty);
    });

    test('an old tile is replaced, but still drawn with no signal', () async {
      await client().tile(place);
      File(
        '${folder.path}/map-tiles/14-3-5.pbf',
      ).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 40)));
      asked.clear();
      online = false;
      expect((await client().tile(place)).majorRoads, hasLength(1));
      expect(asked, isNotEmpty);
    });

    testWidgets('a square on screen is asked for until it arrives', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        online = false;
        final Completer<void> drawn = Completer<void>();
        RoadTileImage(
              tile: place,
              client: client(),
              colors: const RoadMapColors(
                land: Color(0xFF000000),
                water: Color(0xFF000000),
                majorRoad: Color(0xFF000000),
                minorRoad: Color(0xFF000000),
              ),
            )
            .resolve(ImageConfiguration.empty)
            .addListener(ImageStreamListener((_, _) => drawn.complete()));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(drawn.isCompleted, isFalse);
        expect(asked, isNotEmpty);

        online = true;
        await drawn.future.timeout(const Duration(seconds: 5));
      });
    });

    test('a tile missed with no signal is asked for again', () async {
      final OpenFreeMapClient maps = client();
      online = false;
      await expectLater(maps.tile(place), throwsA(isA<SocketException>()));
      online = true;
      expect((await maps.tile(place)).majorRoads, hasLength(1));
    });
  });
}
