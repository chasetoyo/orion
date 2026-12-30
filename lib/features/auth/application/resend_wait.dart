import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum EmailKind { verification, passwordReset }

/// One kind of email to one address. Each has a wait of its own.
@immutable
class SentEmail {
  SentEmail(this.kind, String address) : address = address.trim().toLowerCase();

  final EmailKind kind;
  final String address;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SentEmail && other.kind == kind && other.address == address;

  @override
  int get hashCode => Object.hash(kind, address);
}

/// What time it is. A provider so tests can move it.
final Provider<DateTime Function()> resendClockProvider =
    Provider<DateTime Function()>((_) => DateTime.now, name: 'resendClock');

/// How long until this email may be sent again. Zero when it may be now.
///
/// Outlives the screens that show it, so leaving one and coming back doesn't
/// skip the wait. Measured against the clock rather than by counting ticks,
/// because ticks stop while the driver is away in their mail app.
class ResendWaitController extends FamilyNotifier<Duration, SentEmail> {
  /// Providers rate-limit these emails; a visible countdown is friendlier than
  /// a `too-many-requests` error.
  static const Duration wait = Duration(minutes: 1);

  static const Duration _tick = Duration(seconds: 1);

  DateTime? _sentAt;
  Timer? _timer;
  bool _disposed = false;

  @override
  Duration build(SentEmail arg) {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    return Duration.zero;
  }

  /// Starts the wait. Call it as the email is sent rather than after, so a
  /// second tap can't send another.
  ///
  /// Returns what to call if the send failed: it puts back the wait there was
  /// before, so a failure can be retried at once.
  VoidCallback start() {
    final DateTime? previous = _sentAt;
    _sentAt = ref.read(resendClockProvider)();
    _run();
    return () {
      if (_disposed) return;
      _sentAt = previous;
      _run();
    };
  }

  void _run() {
    _timer?.cancel();
    _timer = null;
    _update();
    if (state > Duration.zero) {
      _timer = Timer.periodic(_tick, (_) => _update());
    }
  }

  void _update() {
    state = _remaining();
    if (state == Duration.zero) {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// In whole seconds, rounded up, so the countdown never reads "0s".
  Duration _remaining() {
    final DateTime? sentAt = _sentAt;
    if (sentAt == null) return Duration.zero;
    final Duration elapsed = ref.read(resendClockProvider)().difference(sentAt);
    // Before the send means the phone's clock was set back. Waiting for it to
    // catch up could take hours.
    if (elapsed.isNegative || elapsed >= wait) return Duration.zero;
    return Duration(
      seconds: ((wait - elapsed).inMilliseconds / _tick.inMilliseconds).ceil(),
    );
  }
}

final NotifierProviderFamily<ResendWaitController, Duration, SentEmail>
resendWaitProvider =
    NotifierProviderFamily<ResendWaitController, Duration, SentEmail>(
      ResendWaitController.new,
      name: 'resendWait',
    );
