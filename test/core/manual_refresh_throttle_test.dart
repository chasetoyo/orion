import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/sync/manual_refresh_throttle.dart';

void main() {
  group('ManualRefreshThrottle', () {
    test('admits the first call', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle();

      expect(throttle.admit(DateTime.utc(2026, 7, 25)), isTrue);
    });

    test('denies a second call inside the cooldown', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle();
      final DateTime first = DateTime.utc(2026, 7, 25, 12);

      expect(throttle.admit(first), isTrue);
      expect(throttle.admit(first.add(const Duration(seconds: 5))), isFalse);
    });

    test('admits again once the cooldown has fully elapsed', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle();
      final DateTime first = DateTime.utc(2026, 7, 25, 12);

      expect(throttle.admit(first), isTrue);
      expect(throttle.admit(first.add(const Duration(seconds: 20))), isTrue);
    });

    test('a denial does not move the clock — a rapid triple-pull does not '
        'push the next real sync further out', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle();
      final DateTime first = DateTime.utc(2026, 7, 25, 12);

      expect(throttle.admit(first), isTrue);
      // Two denied attempts, each closer to the 20s mark than the last.
      expect(throttle.admit(first.add(const Duration(seconds: 10))), isFalse);
      expect(throttle.admit(first.add(const Duration(seconds: 19))), isFalse);
      // Eligible again exactly 20s after the *first* admitted call, not
      // 20s after the most recent denied attempt.
      expect(throttle.admit(first.add(const Duration(seconds: 20))), isTrue);
    });

    test('the cooldown is a constructor parameter, not fixed', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle(
        cooldown: const Duration(seconds: 5),
      );
      final DateTime first = DateTime.utc(2026, 7, 25, 12);

      expect(throttle.admit(first), isTrue);
      expect(throttle.admit(first.add(const Duration(seconds: 5))), isTrue);
    });

    test('a failed refresh can be tried again after 3 seconds', () {
      final ManualRefreshThrottle throttle = ManualRefreshThrottle();
      final DateTime first = DateTime.utc(2026, 7, 25, 12);
      bool retryAfter(int seconds) => throttle.admit(
        first.add(Duration(seconds: seconds)),
        lastFailed: true,
      );

      expect(throttle.admit(first), isTrue);
      expect(retryAfter(2), isFalse);
      expect(retryAfter(3), isTrue);
    });
  });
}
