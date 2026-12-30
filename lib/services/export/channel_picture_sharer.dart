import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'picture_sharer.dart';

/// [PictureSharer] over `share_plus` for the phone's own menu, and the app's
/// native code for opening one app: `PictureSharePlugin.swift` on iOS,
/// `PictureShare.kt` on Android.
class ChannelPictureSharer implements PictureSharer {
  const ChannelPictureSharer();

  static const MethodChannel _channel = MethodChannel('orion/picture_share');

  /// Android's `FileProvider` serves this folder and no other. See
  /// `res/xml/shared_pictures.xml`.
  static const String _stagingDirName = 'orion_pictures';

  @override
  Future<List<ShareApp>> availableApps() async {
    try {
      final List<String> names =
          await _channel.invokeListMethod<String>('available') ??
          const <String>[];
      return <ShareApp>[
        for (final ShareApp app in ShareApp.values)
          if (names.contains(app.name)) app,
      ];
    } on PlatformException {
      return const <ShareApp>[];
    } on MissingPluginException {
      return const <ShareApp>[];
    }
  }

  @override
  Future<Result<void>> shareTo(
    ShareApp app, {
    required Uint8List png,
    required String fileName,
  }) => _guard(() async {
    final File picture = await _stage(png, fileName);
    await _channel.invokeMethod<void>('share', <String, String>{
      'app': app.name,
      'path': picture.path,
    });
  });

  @override
  Future<Result<void>> shareWithMenu({
    required Uint8List png,
    required String fileName,
    required String title,
    Rect? originRect,
  }) => _guard(() async {
    final File picture = await _stage(png, fileName);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(picture.path, mimeType: 'image/png')],
        title: title,
        subject: title,
        sharePositionOrigin: originRect,
      ),
    );
  });

  Future<Result<void>> _guard(Future<void> Function() share) async {
    try {
      await share();
      return const Ok<void>(null);
    } on FileSystemException catch (error, stackTrace) {
      return Err<void>(StorageFailure(cause: error, stackTrace: stackTrace));
    } catch (error, stackTrace) {
      return Err<void>(UnknownFailure(cause: error, stackTrace: stackTrace));
    }
  }

  /// Writes the picture where the other app can read it, replacing the last
  /// one. It can't be deleted once shared: on Android the other app may not
  /// have read it yet when the call returns.
  Future<File> _stage(Uint8List png, String fileName) async {
    final Directory root = await getTemporaryDirectory();
    final Directory staging = Directory(
      '${root.path}${Platform.pathSeparator}$_stagingDirName',
    );
    if (staging.existsSync()) await staging.delete(recursive: true);
    await staging.create(recursive: true);
    final File file = File('${staging.path}${Platform.pathSeparator}$fileName');
    return file.writeAsBytes(png, flush: true);
  }
}
