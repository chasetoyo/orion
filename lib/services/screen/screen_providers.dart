import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screen_wake_service.dart';
import 'wakelock_screen_wake_service.dart';

/// **The swap point.** Overridden in tests with a fake that records calls, so
/// no widget test reaches a platform channel.
final Provider<ScreenWakeService> screenWakeServiceProvider =
    Provider<ScreenWakeService>(
      (Ref ref) => const WakelockScreenWakeService(),
      name: 'screenWakeService',
    );
