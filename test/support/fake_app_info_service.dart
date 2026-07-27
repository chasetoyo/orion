import 'package:raceline/services/app_info/app_info_service.dart';

class FakeAppInfoService implements AppInfoService {
  const FakeAppInfoService({
    this.info = const AppInfo(version: '1.2.3', buildNumber: '45'),
  });

  final AppInfo info;

  @override
  Future<AppInfo> current() async => info;
}
