import 'dart:typed_data';
import 'dart:ui';

import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/export/picture_sharer.dart';

/// A [PictureSharer] that keeps what it was handed. A null app is the phone's
/// own menu.
class FakePictureSharer implements PictureSharer {
  FakePictureSharer({this.apps = const <ShareApp>[]});

  final List<ShareApp> apps;
  final List<({ShareApp? app, Uint8List png, String? title})> shared =
      <({ShareApp? app, Uint8List png, String? title})>[];

  /// Set to make every share fail.
  AppFailure? failure;

  @override
  Future<List<ShareApp>> availableApps() async => apps;

  @override
  Future<Result<void>> shareTo(
    ShareApp app, {
    required Uint8List png,
    required String fileName,
  }) async => _take(app, png, null);

  @override
  Future<Result<void>> shareWithMenu({
    required Uint8List png,
    required String fileName,
    required String title,
    Rect? originRect,
  }) async => _take(null, png, title);

  Result<void> _take(ShareApp? app, Uint8List png, String? title) {
    if (failure case final AppFailure error) return Err<void>(error);
    shared.add((app: app, png: png, title: title));
    return const Ok<void>(null);
  }
}
