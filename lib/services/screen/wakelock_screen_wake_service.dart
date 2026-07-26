import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'screen_wake_service.dart';

/// [ScreenWakeService] backed by `package:wakelock_plus`.
///
/// The only file in the app allowed to import it.
class WakelockScreenWakeService implements ScreenWakeService {
  const WakelockScreenWakeService();

  @override
  Future<void> enable() => _set(enabled: true);

  @override
  Future<void> disable() => _set(enabled: false);

  Future<void> _set({required bool enabled}) async {
    try {
      await WakelockPlus.toggle(enable: enabled);
    } catch (error) {
      // A refused wakelock means the screen dims after the usual timeout,
      // which is a worse stopwatch but a working one. Not worth surfacing,
      // and certainly not worth failing a session start over.
      debugPrint('RaceLine: could not set the screen wakelock: $error');
    }
  }
}
