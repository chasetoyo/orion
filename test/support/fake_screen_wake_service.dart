import 'package:raceline/services/screen/screen_wake_service.dart';

/// Records wakelock calls instead of reaching a platform channel.
///
/// The stopwatch holds the screen awake for as long as it's on screen, so
/// tests assert the pairing — [isHeld] false again after the screen is popped
/// — rather than the platform effect, which a widget test cannot observe.
class FakeScreenWakeService implements ScreenWakeService {
  bool isHeld = false;
  int enableCount = 0;
  int disableCount = 0;

  @override
  Future<void> enable() async {
    isHeld = true;
    enableCount++;
  }

  @override
  Future<void> disable() async {
    isHeld = false;
    disableCount++;
  }
}
