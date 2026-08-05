import 'dart:async';

/// An open link, and how to let go of it.
class SharedFeedLink<T> {
  const SharedFeedLink({required this.data, required this.dispose});

  /// What the device is saying. **Ending it means the device is gone**, and
  /// the feed closes rather than waiting for something that is not coming.
  final Stream<T> data;

  final Future<void> Function() dispose;
}

/// One device link, shared by every subscriber, kept warm between them.
///
/// **Why this exists.** A stream that opens its own link per subscriber
/// disconnects the device whenever the last listener leaves — and the readiness
/// tile watches a RaceBox before a session while the recorder watches it during
/// one. The handover between those two therefore dropped the link and scanned
/// for the device again: twelve seconds of "Waiting for GPS…" immediately after
/// pressing Start, on hardware that had been reporting satellites a moment
/// earlier.
///
/// So the link is reference counted rather than owned by whoever asked first,
/// and when the last subscriber leaves it is not dropped but parked for
/// [linger]. A handover reclaims it within a frame; a driver who genuinely
/// walks away still gets it released. Parking also keeps the device awake — a
/// RaceBox with no central connected goes to sleep on its own, which is the
/// other half of the same complaint.
///
/// Deliberately knows nothing about Bluetooth or about any vendor's types, so
/// it can be tested without either.
class SharedDeviceFeed<T> {
  SharedDeviceFeed({
    required this.open,
    required this.onClosed,
    this.linger = defaultLinger,
  });

  /// How long a link with no subscribers is held open.
  ///
  /// Long enough to cover a handover, and a driver who taps Start, thinks
  /// better of it, and taps again; short enough that a phone left on the timer
  /// tab in a paddock is not holding someone's logger awake all afternoon.
  static const Duration defaultLinger = Duration(minutes: 2);

  /// Opens the link. Throwing is allowed and is reported to whoever is
  /// waiting; the next subscriber may try again.
  final Future<SharedFeedLink<T>> Function() open;

  /// Run when the link is really gone, so its owner can drop its bookkeeping.
  final void Function() onClosed;

  final Duration linger;

  final StreamController<T> _payload = StreamController<T>.broadcast();

  SharedFeedLink<T>? _link;
  StreamSubscription<T>? _pump;

  /// In flight, so simultaneous subscribers share one open rather than racing
  /// two connections at the same device.
  Future<void>? _opening;

  Timer? _parked;
  int _subscribers = 0;
  bool _closed = false;

  /// Whether a link is currently held, parked or in use.
  bool get isOpen => _link != null;

  /// A stream for one subscriber. Retains the link while listened to, releases
  /// it on cancel.
  Stream<T> attach() {
    late final StreamController<T> out;
    StreamSubscription<T>? relay;

    out = StreamController<T>(
      onListen: () async {
        if (_closed) {
          await out.close();
          return;
        }
        _retain();
        relay = _payload.stream.listen(
          out.add,
          onError: out.addError,
          onDone: out.close,
        );
        try {
          await _open();
        } catch (error, stackTrace) {
          if (!out.isClosed) {
            out
              ..addError(error, stackTrace)
              ..close();
          }
        }
      },
      onCancel: () async {
        await relay?.cancel();
        _release();
      },
    );

    return out.stream;
  }

  void _retain() {
    _subscribers++;
    // Reclaimed before it was let go — the handover this class exists for.
    _parked?.cancel();
    _parked = null;
  }

  void _release() {
    _subscribers--;
    if (_subscribers > 0 || _closed) return;
    _parked?.cancel();
    _parked = Timer(linger, () {
      if (_subscribers == 0) unawaited(close());
    });
  }

  Future<void> _open() {
    if (_link != null) return Future<void>.value();
    return _opening ??= _openAndPump();
  }

  Future<void> _openAndPump() async {
    try {
      final SharedFeedLink<T> link = await open();
      // Nobody left waiting for it. Let it go rather than leak a link no
      // parking timer knows about.
      if (_closed || _subscribers == 0) {
        _opening = null;
        await link.dispose();
        return;
      }
      _link = link;
      _pump = link.data.listen(
        (T value) {
          if (!_payload.isClosed) _payload.add(value);
        },
        onError: _payload.addError,
        onDone: () => unawaited(close()),
      );
    } catch (_) {
      // Cleared so a later subscriber can try again rather than inherit a
      // permanently failed future.
      _opening = null;
      rethrow;
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _parked?.cancel();
    _parked = null;
    await _pump?.cancel();
    _pump = null;
    final SharedFeedLink<T>? link = _link;
    _link = null;
    _opening = null;
    await link?.dispose();
    onClosed();
    await _payload.close();
  }
}
