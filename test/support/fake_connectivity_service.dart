import 'dart:async';

import 'package:orion/services/connectivity/connectivity_service.dart';

/// A [ConnectivityService] whose transitions a test drives by hand.
///
/// Deliberately silent until [goOnline]/[goOffline] is called, matching the
/// real one's contract that subscribing emits nothing — a synthetic initial
/// value would make every test look like a network just appeared.
class FakeConnectivityService implements ConnectivityService {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  @override
  Stream<bool> onOnlineChanged() => _controller.stream;

  void goOnline() => _controller.add(true);

  void goOffline() => _controller.add(false);

  Future<void> dispose() => _controller.close();
}
