import 'package:package_info_plus/package_info_plus.dart';

import 'app_info_service.dart';

/// [AppInfoService] backed by `package:package_info_plus`.
///
/// The only file in the app allowed to import it.
class PackageInfoAppInfoService implements AppInfoService {
  const PackageInfoAppInfoService();

  @override
  Future<AppInfo> current() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    return AppInfo(version: info.version, buildNumber: info.buildNumber);
  }
}
