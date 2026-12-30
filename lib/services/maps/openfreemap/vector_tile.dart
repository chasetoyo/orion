import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The parts of one map tile Orion draws: water, and roads by size.
///
/// Every shape is a flat run of `x, y` pairs with the tile's own width as 1, so
/// a quarter of a tile can be painted as easily as all of it.
@immutable
class VectorTile {
  const VectorTile({
    required this.water,
    required this.majorRoads,
    required this.minorRoads,
  });

  /// Rings, filled together so an island is a hole.
  final List<Float32List> water;
  final List<Float32List> majorRoads;
  final List<Float32List> minorRoads;
}

const Set<String> _majorClasses = <String>{
  'motorway',
  'trunk',
  'primary',
  'secondary',
  'tertiary',
};
const Set<String> _minorClasses = <String>{'minor', 'service'};

/// Reads a Mapbox Vector Tile, the open format OpenFreeMap serves.
///
/// Written here rather than taken from a package: Orion wants two of a tile's
/// fifteen layers and one property of those, and skipping the rest unread is
/// most of what makes this quick. The format is a small protobuf message, set
/// out at github.com/mapbox/vector-tile-spec.
///
/// Throws a [FormatException] or [RangeError] on bytes that are not a tile.
VectorTile decodeVectorTile(Uint8List bytes) {
  final List<Float32List> water = <Float32List>[];
  final List<Float32List> major = <Float32List>[];
  final List<Float32List> minor = <Float32List>[];

  final _Reader tile = _Reader(bytes);
  while (tile.hasMore) {
    final int tag = tile.varint();
    if (tag >> 3 != 3) {
      tile.skip(tag & 7);
      continue;
    }
    final _Layer layer = _Layer.read(tile.bytes());
    if (layer.name == 'water') {
      for (final _Feature feature in layer.features) {
        water.addAll(_lines(feature.geometry, layer.extent));
      }
    } else if (layer.name == 'transportation') {
      final int classKey = layer.keys.indexOf('class');
      for (final _Feature feature in layer.features) {
        final String? kind = layer.valueOf(feature, classKey);
        final List<Float32List>? into = _majorClasses.contains(kind)
            ? major
            : _minorClasses.contains(kind)
            ? minor
            : null;
        // A pedestrian square carries a road's class and is an area.
        if (into == null || feature.type != _Feature.lineString) continue;
        into.addAll(_lines(feature.geometry, layer.extent));
      }
    }
  }
  return VectorTile(water: water, majorRoads: major, minorRoads: minor);
}

/// Turns a feature's drawing commands into one run of points per line or ring.
List<Float32List> _lines(Uint8List geometry, int extent) {
  final List<Float32List> out = <Float32List>[];
  final _Reader commands = _Reader(geometry);
  List<double> run = <double>[];
  int x = 0;
  int y = 0;

  void close() {
    if (run.length >= 4) out.add(Float32List.fromList(run));
    run = <double>[];
  }

  while (commands.hasMore) {
    final int command = commands.varint();
    final int id = command & 7;
    // Close-path carries no coordinates, and a filled ring closes itself.
    if (id == 7) continue;
    for (int i = command >> 3; i > 0; i--) {
      x += _zigzag(commands.varint());
      y += _zigzag(commands.varint());
      if (id == 1) close();
      run
        ..add(x / extent)
        ..add(y / extent);
    }
  }
  close();
  return out;
}

int _zigzag(int value) => (value >> 1) ^ -(value & 1);

class _Feature {
  _Feature.read(Uint8List bytes) {
    final _Reader reader = _Reader(bytes);
    while (reader.hasMore) {
      final int tag = reader.varint();
      switch (tag >> 3) {
        case 2:
          tags = reader.bytes();
        case 3:
          type = reader.varint();
        case 4:
          geometry = reader.bytes();
        default:
          reader.skip(tag & 7);
      }
    }
  }

  static const int lineString = 2;

  Uint8List tags = Uint8List(0);
  Uint8List geometry = Uint8List(0);
  int type = 0;
}

class _Layer {
  _Layer.read(Uint8List bytes) {
    final _Reader reader = _Reader(bytes);
    while (reader.hasMore) {
      final int tag = reader.varint();
      switch (tag >> 3) {
        case 1:
          name = utf8.decode(reader.bytes());
        case 2:
          _features.add(reader.bytes());
        case 3:
          keys.add(utf8.decode(reader.bytes()));
        case 4:
          _values.add(reader.bytes());
        case 5:
          extent = reader.varint();
        default:
          reader.skip(tag & 7);
      }
    }
  }

  String name = '';
  int extent = 4096;
  final List<String> keys = <String>[];
  final List<Uint8List> _values = <Uint8List>[];
  final List<Uint8List> _features = <Uint8List>[];

  Iterable<_Feature> get features => _features.map(_Feature.read);

  /// The text [feature] holds under the key at [key], or null.
  String? valueOf(_Feature feature, int key) {
    if (key < 0) return null;
    final _Reader tags = _Reader(feature.tags);
    while (tags.hasMore) {
      final int at = tags.varint();
      final int value = tags.varint();
      if (at != key) continue;
      final _Reader reader = _Reader(_values[value]);
      // Field 1 is the only one that holds text.
      return reader.hasMore && reader.varint() == 0x0A
          ? utf8.decode(reader.bytes())
          : null;
    }
    return null;
  }
}

/// Just enough protobuf to walk a tile.
class _Reader {
  _Reader(this._data);

  final Uint8List _data;
  int _at = 0;

  bool get hasMore => _at < _data.length;

  int varint() {
    int value = 0;
    int shift = 0;
    while (true) {
      final int byte = _data[_at++];
      value |= (byte & 0x7F) << shift;
      if (byte < 0x80) return value;
      shift += 7;
      if (shift > 63) throw const FormatException('Not a map tile');
    }
  }

  Uint8List bytes() {
    final int length = varint();
    if (length < 0 || _at + length > _data.length) {
      throw const FormatException('Not a map tile');
    }
    final Uint8List out = Uint8List.sublistView(_data, _at, _at + length);
    _at += length;
    return out;
  }

  void skip(int wireType) {
    switch (wireType) {
      case 0:
        varint();
      case 1:
        _at += 8;
      case 2:
        bytes();
      case 5:
        _at += 4;
      default:
        throw const FormatException('Not a map tile');
    }
  }
}
