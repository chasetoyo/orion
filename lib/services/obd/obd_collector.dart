import 'dart:async';

import 'package:flutter/foundation.dart';

import 'obd_channel.dart';
import 'obd_snapshot.dart';

/// Where the OBD link is, as far as the driver needs to know.
enum ObdLinkState {
  /// No adapter paired, or none configured to poll. Not a problem.
  off,

  /// Scanning, connecting, or running the adapter's init sequence.
  connecting,

  /// Answering.
  live,

  /// It was answering and stopped — the link dropped, or the vehicle refused
  /// every channel. Distinct from [off] because this one is worth noticing.
  lost,
}

/// Holds the newest OBD snapshot so a sample can pick it up.
///
/// The two sides run at completely different rates: position arrives at 1 Hz
/// from a phone or 25 Hz from a RaceBox, while an ELM327 manages a few
/// readings a second across every channel put together. Rather than trying to
/// interleave them, this keeps the latest reading and lets the recorder ask.
///
/// [take] is what makes `obd_update` honest — it reports a value **once**, on
/// the first sample after it arrived. Every later sample gets nothing, which
/// is what leaves the exported column sparse and lets RaceRender interpolate
/// it as its own channel rather than as a staircase.
class ObdCollector {
  ObdCollector({
    required Stream<ObdSnapshot> Function() open,
    void Function(ObdLinkState)? onStateChanged,
    this.retryDelay = const Duration(seconds: 15),
  }) : _open = open,
       _onStateChanged = onStateChanged;

  final Stream<ObdSnapshot> Function() _open;
  final void Function(ObdLinkState)? _onStateChanged;

  /// How long to leave a failed link before trying it again.
  final Duration retryDelay;

  Timer? _retry;
  StreamSubscription<ObdSnapshot>? _subscription;
  ObdSnapshot? _latest;
  bool _fresh = false;
  ObdLinkState _state = ObdLinkState.off;

  ObdLinkState get state => _state;

  /// Channels the vehicle refused, for the editor to explain itself with.
  List<String> get retired => _latest?.retired ?? const <String>[];

  /// Subscribes, never throws, and keeps trying until [stop].
  ///
  /// A session outlives any one attempt: the ignition can go on after Start,
  /// and a link that drops on the first lap is worth having back for the rest.
  ///
  /// A missing or broken adapter is not a session-ending event: this is engine
  /// data riding along with a lap timer, and a driver who left the dongle at
  /// home still wants their laps. Every failure lands in [state] and nowhere
  /// else.
  void start() {
    if (_subscription != null) return;
    _listen();
  }

  void _listen() {
    _setState(ObdLinkState.connecting);
    _subscription = _open().listen(
      (ObdSnapshot snapshot) {
        _latest = snapshot;
        _fresh = true;
        _setState(ObdLinkState.live);
      },
      onError: (Object error) {
        debugPrint('Orion: OBD readings failed: $error');
        _setState(ObdLinkState.lost);
        _retry = Timer(retryDelay, _listen);
      },
      onDone: () {
        _setState(
          // Never having connected is not the same as having lost it.
          _latest == null ? ObdLinkState.off : ObdLinkState.lost,
        );
        _retry = Timer(retryDelay, _listen);
      },
      cancelOnError: true,
    );
  }

  /// The reading to record against the sample being written now.
  ///
  /// Non-null exactly once per snapshot. A caller writes `obd_update: true`
  /// and the map when it gets one, and nothing at all when it does not.
  Map<String, double>? take() {
    if (!_fresh) return null;
    _fresh = false;
    return _latest?.values;
  }

  Future<void> stop() async {
    _retry?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    _setState(ObdLinkState.off);
  }

  void _setState(ObdLinkState next) {
    if (_state == next) return;
    debugPrint('Orion: OBD ${_state.name} -> ${next.name}');
    _state = next;
    _onStateChanged?.call(next);
  }
}

/// Whether there is anything to poll at all.
bool canCollectObd(String? adapterHardwareId, List<ObdChannel> channels) =>
    adapterHardwareId != null &&
    adapterHardwareId.isNotEmpty &&
    channels.isNotEmpty;
