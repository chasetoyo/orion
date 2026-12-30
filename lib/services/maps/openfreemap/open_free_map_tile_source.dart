import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

import '../map_tile_source.dart';
import 'open_free_map_client.dart';
import 'vector_tile.dart';

/// The four colours the road map is drawn in.
@immutable
class RoadMapColors {
  const RoadMapColors({
    required this.land,
    required this.water,
    required this.majorRoad,
    required this.minorRoad,
  });

  final Color land;
  final Color water;
  final Color majorRoad;
  final Color minorRoad;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoadMapColors &&
          other.land == land &&
          other.water == water &&
          other.majorRoad == majorRoad &&
          other.minorRoad == minorRoad;

  @override
  int get hashCode => Object.hash(land, water, majorRoad, minorRoad);
}

/// OpenFreeMap's roads and water, drawn on the phone in our own colours.
///
/// OpenFreeMap serves shapes rather than pictures, which is what lets the map
/// sit behind a screen: no labels, no shop names, and nothing but the roads.
/// Painting them into an image keeps it behind [MapTileSource], so `RlMap`
/// needs no map SDK.
class OpenFreeMapTileSource implements MapTileSource {
  const OpenFreeMapTileSource({required this.client, required this.colors});

  final OpenFreeMapClient client;
  final RoadMapColors colors;

  @override
  int get minZoom => 2;

  /// Two past the deepest data. Shapes stay sharp when they are enlarged.
  @override
  int get maxZoom => 17;

  @override
  Uri get copyright => Uri.parse('https://openfreemap.org');

  @override
  bool get isImagery => false;

  /// Drawn in the theme's own colours already.
  @override
  bool get dimAtNight => false;

  @override
  ImageProvider tile(MapTile tile) =>
      RoadTileImage(tile: tile, client: client, colors: colors);
}

/// One painted square of the road map.
@immutable
class RoadTileImage extends ImageProvider<RoadTileImage> {
  const RoadTileImage({
    required this.tile,
    required this.client,
    required this.colors,
  });

  final MapTile tile;
  final OpenFreeMapClient client;
  final RoadMapColors colors;

  /// The deepest level OpenFreeMap makes. Past it, one tile is cut up smaller.
  static const int _deepestData = 14;

  static const List<Duration> _retries = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  /// Three pixels to a point, the sharpest screen a phone has.
  static const double _pixels = 768;

  /// A tile's side in the units road widths are given in.
  static const double _side = 256;

  @override
  Future<RoadTileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<RoadTileImage>(this);

  @override
  ImageStreamCompleter loadImage(
    RoadTileImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_paint());

  /// Asks again when a download fails. A square on screen is only asked for
  /// once, so on a parked phone one dropped request would leave a hole.
  Future<VectorTile> _data(MapTile tile) async {
    for (final Duration wait in _retries) {
      try {
        return await client.tile(tile);
      } on IOException catch (_) {
        await Future<void>.delayed(wait);
      } on TimeoutException catch (_) {
        await Future<void>.delayed(wait);
      }
    }
    return client.tile(tile);
  }

  Future<ImageInfo> _paint() async {
    try {
      // One level up: these tiles carry the detail of a square twice the size
      // of ours, so asking for our own level would be four times the downloads
      // for roads too fine to see.
      final int zoom = math.max(0, math.min(tile.zoom - 1, _deepestData));
      final int split = 1 << (tile.zoom - zoom);
      final VectorTile data = await _data(
        MapTile(zoom: zoom, x: tile.x ~/ split, y: tile.y ~/ split),
      );

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder)
        ..scale(_pixels / _side)
        ..clipRect(const Rect.fromLTWH(0, 0, _side, _side))
        ..drawColor(colors.land, BlendMode.src)
        ..translate(-(tile.x % split) * _side, -(tile.y % split) * _side);
      paintRoads(canvas, data, colors, side: _side * split, zoom: tile.zoom);
      final ui.Picture picture = recorder.endRecording();
      try {
        final ui.Image image = await picture.toImage(
          _pixels.toInt(),
          _pixels.toInt(),
        );
        return ImageInfo(image: image, scale: _pixels / _side);
      } finally {
        picture.dispose();
      }
    } catch (_) {
      // Forgotten, so a square missed with no signal is asked for again.
      SchedulerBinding.instance.scheduleTask(
        () => PaintingBinding.instance.imageCache.evict(this),
        Priority.idle,
      );
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoadTileImage &&
          other.tile == tile &&
          identical(other.client, client) &&
          other.colors == colors;

  @override
  int get hashCode => Object.hash(tile, identityHashCode(client), colors);
}

/// Draws [tile] with its own width as [side].
@visibleForTesting
void paintRoads(
  Canvas canvas,
  VectorTile tile,
  RoadMapColors colors, {
  required double side,
  required int zoom,
}) {
  final Path water = Path()..fillType = PathFillType.evenOdd;
  for (final Float32List ring in tile.water) {
    _trace(water, ring, side);
    water.close();
  }
  canvas.drawPath(water, Paint()..color = colors.water);

  void roads(List<Float32List> lines, Color color, double far, double near) {
    final Path path = Path();
    for (final Float32List line in lines) {
      _trace(path, line, side);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width(zoom, far, near)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  roads(tile.minorRoads, colors.minorRoad, 0.9, 9);
  roads(tile.majorRoads, colors.majorRoad, 2.6, 15);
}

void _trace(Path path, Float32List points, double side) {
  path.moveTo(points[0] * side, points[1] * side);
  for (int i = 2; i < points.length; i += 2) {
    path.lineTo(points[i] * side, points[i + 1] * side);
  }
}

/// A road's width: [far] from across a county, [near] from street level.
double _width(int zoom, double far, double near) {
  const int from = 12;
  const int to = 17;
  if (zoom <= from) return far * math.pow(0.8, from - zoom);
  if (zoom >= to) return near;
  final double t =
      (math.pow(1.5, zoom - from) - 1) / (math.pow(1.5, to - from) - 1);
  return far + (near - far) * t;
}
