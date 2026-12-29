import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/media/profile_photo_store.dart';

const String _first = '/api/v1/profiles/user-uuid/photo?v=aa';
const String _second = '/api/v1/profiles/user-uuid/photo?v=bb';

void main() {
  late Directory base;
  late LocalProfilePhotoStore store;

  setUp(() {
    base = Directory.systemTemp.createTempSync('orion-photo');
    store = LocalProfilePhotoStore(baseDirectory: () async => base);
  });
  tearDown(() => base.deleteSync(recursive: true));

  test('keeps one photo, found only by its own URL', () async {
    expect(await store.cached(_first), isNull);

    await store.save(Uint8List.fromList(<int>[1]), url: _first);
    final String? first = await store.cached(_first);
    expect(File(first!).readAsBytesSync(), <int>[1]);
    expect(await store.cached(_second), isNull);

    await store.save(Uint8List.fromList(<int>[2]), url: _second);
    final String? second = await store.cached(_second);
    expect(File(second!).readAsBytesSync(), <int>[2]);
    expect(second, isNot(first));
    expect(await store.cached(_first), isNull);
  });

  test('clears', () async {
    await store.save(Uint8List(1), url: _first);
    await store.clear();
    expect(await store.cached(_first), isNull);
    await store.clear();
  });

  test('a URL cannot reach outside the folder', () async {
    await store.save(Uint8List(1), url: '../../escape');
    expect(
      base.listSync(recursive: true).whereType<File>().single.path,
      startsWith('${base.path}/profile_photos/'),
    );
  });
}
