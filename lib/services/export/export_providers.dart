import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'channel_picture_sharer.dart';
import 'file_exporter.dart';
import 'picture_sharer.dart';
import 'share_plus_file_exporter.dart';

/// **The swap point.** Overridden in tests with a fake that captures the file
/// contents, so no test writes to disk or reaches a platform channel.
final Provider<FileExporter> fileExporterProvider = Provider<FileExporter>(
  (Ref ref) => const SharePlusFileExporter(),
  name: 'fileExporter',
);

/// **The swap point** for sharing a picture.
final Provider<PictureSharer> pictureSharerProvider = Provider<PictureSharer>(
  (Ref ref) => const ChannelPictureSharer(),
  name: 'pictureSharer',
);

/// The apps to offer beside the phone's own menu. Asked again each time the
/// share sheet opens, since one may have been installed since.
final AutoDisposeFutureProvider<List<ShareApp>> shareAppsProvider =
    FutureProvider.autoDispose<List<ShareApp>>(
      (Ref ref) => ref.watch(pictureSharerProvider).availableApps(),
      name: 'shareApps',
    );
