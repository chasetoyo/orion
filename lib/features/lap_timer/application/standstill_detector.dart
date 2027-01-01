import 'dart:math' as math;

import '../../../core/units/geo_point.dart';
import '../../../core/units/position_fix.dart';

/// Tells a car that has stopped from one that is driving.
class StandstillDetector {
  /// Below this the car is standing, and what moves is the GPS.
  static const double stoppedMph = 3;

  /// Above this it is driving. The gap between the two keeps a noisy speed
  /// from flickering across a single threshold.
  static const double movingMph = 5;

  /// How far from where it last moved a car has gone whatever its speed says.
  /// Android reports a missing speed as zero, and a queue for the track can
  /// creep along below [movingMph].
  static const double _movedMetres = 20;

  GeoPoint? _anchor;
  DateTime? _since;
  bool _isMoving = false;

  /// Whether the last fix showed the car driving.
  bool get isMoving => _isMoving;

  /// When the car came to rest. Null while it is driving.
  DateTime? get standingSince => _since;

  void add(PositionFix fix) {
    final GeoPoint anchor = _anchor ??= fix.position;
    final double? speed = fix.speedMph;
    // A poor fix has to move further before it means anything.
    final double enough = math.max(_movedMetres, 2 * (fix.accuracyM ?? 0));
    _isMoving =
        (speed != null && speed >= movingMph) ||
        haversineBetween(anchor, fix.position).metres >= enough;

    if (_isMoving) {
      _anchor = fix.position;
      _since = null;
    } else if (speed != null && speed >= stoppedMph) {
      _since = null;
    } else {
      _since ??= fix.timestamp;
    }
  }
}
