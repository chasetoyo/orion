import 'package:flutter/foundation.dart';

/// The installed app's own identity, for the About section.
@immutable
class AppInfo {
  const AppInfo({required this.version, required this.buildNumber});

  /// `pubspec.yaml`'s `version` field, before the `+`.
  final String version;

  /// `pubspec.yaml`'s `version` field, after the `+`.
  final String buildNumber;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppInfo &&
          other.version == version &&
          other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(version, buildNumber);
}

/// Reads the version actually bundled into this build, rather than
/// restating `pubspec.yaml` by hand somewhere it can drift out of sync.
abstract interface class AppInfoService {
  Future<AppInfo> current();
}
