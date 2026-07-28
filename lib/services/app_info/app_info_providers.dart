import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_info_service.dart';
import 'package_info_app_info_service.dart';

/// **The swap point.** Overridden in tests with a fake, so no widget test
/// reaches a platform channel.
final Provider<AppInfoService> appInfoServiceProvider =
    Provider<AppInfoService>(
      (Ref ref) => const PackageInfoAppInfoService(),
      name: 'appInfoService',
    );

/// The running build's own version, for the About section footer.
final FutureProvider<AppInfo> appInfoProvider = FutureProvider<AppInfo>((
  Ref ref,
) {
  return ref.watch(appInfoServiceProvider).current();
}, name: 'appInfo');
