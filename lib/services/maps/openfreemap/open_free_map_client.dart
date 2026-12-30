import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../map_tile_source.dart';
import 'vector_tile.dart';

/// Fetches bytes. A seam for tests, which must never reach the network.
typedef TileFetch = Future<Uint8List> Function(Uri uri);

/// Gets OpenFreeMap's tiles, from the phone where it can.
///
/// Free and without a key, for any amount of use, and the same data can be
/// served from our own machine: [index] is the only address in here.
///
/// Tiles are kept on disk because a paddock is where the signal runs out, and
/// the timer opens on this map. They sit in the temporary folder, which the
/// phone empties by itself when it needs the room.
class OpenFreeMapClient {
  OpenFreeMapClient({
    TileFetch? fetch,
    Future<Directory> Function() directory = getTemporaryDirectory,
  }) : _fetch = fetch ?? _get,
       _directory = directory;

  static final Uri index = Uri.parse('https://tiles.openfreemap.org/planet');

  /// Roads change slowly, so an old tile is only replaced when it is easy to.
  static const Duration freshFor = Duration(days: 30);

  /// Parsed tiles held in memory. One feeds every square drawn inside it, and a
  /// screen shows about a dozen.
  static const int _held = 32;

  static const Duration _timeout = Duration(seconds: 15);

  final TileFetch _fetch;
  final Future<Directory> Function() _directory;

  final Map<MapTile, Future<VectorTile>> _tiles =
      <MapTile, Future<VectorTile>>{};
  Future<String>? _template;

  Future<VectorTile> tile(MapTile tile) {
    // Taken out and put back, so the one dropped is the one unused longest.
    final Future<VectorTile> found = _tiles.remove(tile) ?? _load(tile);
    _tiles[tile] = found;
    if (_tiles.length > _held) _tiles.remove(_tiles.keys.first);
    return found;
  }

  Future<VectorTile> _load(MapTile tile) async {
    try {
      final Uint8List bytes = await _bytes(tile);
      return await _decode(bytes);
    } catch (_) {
      // So the next ask tries again.
      _tiles.removeWhere((MapTile key, _) => key == tile);
      rethrow;
    }
  }

  /// Off the main thread: a tile over a city takes long enough to read that the
  /// running clock would skip.
  static Future<VectorTile> _decode(Uint8List bytes) =>
      Isolate.run(() => decodeVectorTile(bytes));

  Future<Uint8List> _bytes(MapTile tile) async {
    final File? file = await _file(tile);
    final Uint8List? saved = await _read(file);
    if (saved != null &&
        DateTime.now().difference(await file!.lastModified()) < freshFor) {
      return saved;
    }
    try {
      final String template = await _addressTemplate();
      final Uint8List bytes = await _fetch(
        Uri.parse(
          template
              .replaceFirst('{z}', '${tile.zoom}')
              .replaceFirst('{x}', '${tile.x}')
              .replaceFirst('{y}', '${tile.y}'),
        ),
      );
      await _write(file, bytes);
      return bytes;
    } catch (_) {
      if (saved != null) return saved;
      rethrow;
    }
  }

  /// Where this week's tiles are. The address carries the date they were made,
  /// so it is asked for once each launch rather than written down.
  Future<String> _addressTemplate() => _template ??= _fetch(index)
      .then(
        (Uint8List bytes) =>
            ((jsonDecode(utf8.decode(bytes)) as Map<String, Object?>)['tiles']!
                        as List<Object?>)
                    .first!
                as String,
      )
      .catchError((Object error) {
        _template = null;
        throw error;
      });

  Future<File?> _file(MapTile tile) async {
    try {
      final Directory root = await _directory();
      return File(
        '${root.path}/map-tiles/${tile.zoom}-${tile.x}-${tile.y}.pbf',
      );
    } catch (error) {
      debugPrint('Orion: no folder for map tiles: $error');
      return null;
    }
  }

  static Future<Uint8List?> _read(File? file) async {
    try {
      if (file == null || !file.existsSync()) return null;
      return await file.readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  /// A tile that can't be saved is still drawn.
  static Future<void> _write(File? file, Uint8List bytes) async {
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      // Renamed into place, so a write cut short never leaves half a tile.
      final File part = File('${file.path}.part');
      await part.writeAsBytes(bytes);
      await part.rename(file.path);
    } on FileSystemException catch (error) {
      debugPrint('Orion: could not save a map tile: $error');
    }
  }

  static final HttpClient _http = HttpClient()
    ..connectionTimeout = _timeout
    ..userAgent = 'Orion/0.1';

  static Future<Uint8List> _get(Uri uri) => _download(uri).timeout(_timeout);

  static Future<Uint8List> _download(Uri uri) async {
    final HttpClientResponse response = await (await _http.getUrl(uri)).close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('Map tile: ${response.statusCode}', uri: uri);
    }
    return consolidateHttpClientResponseBytes(response);
  }
}
