import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/bluetooth/shared_device_feed.dart';

/// A stand-in link, counting how many times it was opened and let go.
class _FakeLink {
  _FakeLink();

  final StreamController<int> readings = StreamController<int>.broadcast();
  bool disposed = false;

  SharedFeedLink<int> get link => SharedFeedLink<int>(
    data: readings.stream,
    dispose: () async {
      disposed = true;
      await readings.close();
    },
  );
}

void main() {
  late List<_FakeLink> opened;
  late int closedCount;

  SharedDeviceFeed<int> build({
    Duration linger = const Duration(minutes: 2),
    Object? failWith,
  }) {
    return SharedDeviceFeed<int>(
      linger: linger,
      open: () async {
        if (failWith != null) throw failWith;
        final _FakeLink link = _FakeLink();
        opened.add(link);
        return link.link;
      },
      onClosed: () => closedCount++,
    );
  }

  setUp(() {
    opened = <_FakeLink>[];
    closedCount = 0;
  });

  test('two subscribers share one link rather than opening two', () async {
    final SharedDeviceFeed<int> feed = build();
    final List<int> a = <int>[];
    final List<int> b = <int>[];

    final StreamSubscription<int> first = feed.attach().listen(a.add);
    final StreamSubscription<int> second = feed.attach().listen(b.add);
    await pumpEventQueue();

    expect(opened, hasLength(1));

    opened.single.readings.add(7);
    await pumpEventQueue();

    expect(a, <int>[7]);
    expect(b, <int>[7]);

    await first.cancel();
    await second.cancel();
    await feed.close();
  });

  test('a handover keeps the same link — the whole point', () async {
    // The readiness tile letting go as the recorder takes over. The link must
    // survive the gap, or the driver waits out a fresh scan after pressing
    // Start on hardware that was already connected.
    final SharedDeviceFeed<int> feed = build();

    final StreamSubscription<int> preview = feed.attach().listen((int _) {});
    await pumpEventQueue();
    expect(opened, hasLength(1));

    await preview.cancel();
    final StreamSubscription<int> recorder = feed.attach().listen((int _) {});
    await pumpEventQueue();

    expect(opened, hasLength(1), reason: 'reconnected instead of reclaiming');
    expect(opened.single.disposed, isFalse);
    expect(feed.isOpen, isTrue);

    await recorder.cancel();
    await feed.close();
  });

  test('a parked link is still open before the linger expires', () async {
    final SharedDeviceFeed<int> feed = build(
      linger: const Duration(milliseconds: 120),
    );

    final StreamSubscription<int> only = feed.attach().listen((int _) {});
    await pumpEventQueue();
    await only.cancel();

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(feed.isOpen, isTrue);
    expect(opened.single.disposed, isFalse);

    await feed.close();
  });

  test('a parked link is released once the linger expires', () async {
    final SharedDeviceFeed<int> feed = build(
      linger: const Duration(milliseconds: 60),
    );

    final StreamSubscription<int> only = feed.attach().listen((int _) {});
    await pumpEventQueue();
    await only.cancel();

    await Future<void>.delayed(const Duration(milliseconds: 160));

    expect(opened.single.disposed, isTrue);
    expect(feed.isOpen, isFalse);
    expect(closedCount, 1);
  });

  test('the device going away closes every subscriber', () async {
    final SharedDeviceFeed<int> feed = build();
    bool done = false;

    final StreamSubscription<int> sub = feed.attach().listen(
      (int _) {},
      onDone: () => done = true,
    );
    await pumpEventQueue();

    // The source's contract: an ended stream means the device is gone.
    await opened.single.readings.close();
    await pumpEventQueue();

    expect(done, isTrue);
    expect(closedCount, 1);

    await sub.cancel();
  });

  test('a failure to open reaches the subscriber and is not cached', () async {
    final SharedDeviceFeed<int> failing = build(failWith: StateError('nope'));
    Object? reported;

    failing.attach().listen((int _) {}, onError: (Object e) => reported = e);
    await pumpEventQueue();

    expect(reported, isA<StateError>());
    expect(failing.isOpen, isFalse);

    await failing.close();
  });

  test('closing twice is harmless', () async {
    final SharedDeviceFeed<int> feed = build();
    final StreamSubscription<int> sub = feed.attach().listen((int _) {});
    await pumpEventQueue();

    await sub.cancel();
    await feed.close();
    await feed.close();

    expect(closedCount, 1);
  });
}
