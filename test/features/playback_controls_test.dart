import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/features/sessions/presentation/widgets/playback_controls.dart';

void main() {
  test('speeds start at real time and wrap back to it', () {
    expect(playbackSpeeds.first, 1);
    expect(nextPlaybackSpeed(1), 0.5);
    double speed = playbackSpeeds.first;
    for (int i = 0; i < playbackSpeeds.length; i++) {
      speed = nextPlaybackSpeed(speed);
    }
    expect(speed, 1);
  });

  testWidgets('changing rate keeps the playhead and scales the duration', (
    WidgetTester tester,
  ) async {
    final AnimationController controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(seconds: 60),
    )..value = 0.25;
    addTearDown(controller.dispose);

    setPlaybackRate(controller, const Duration(seconds: 60), 5);

    expect(controller.value, 0.25);
    expect(controller.duration, const Duration(seconds: 12));
  });
}
