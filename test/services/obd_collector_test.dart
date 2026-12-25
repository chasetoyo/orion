import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/services/obd/obd_channel.dart';
import 'package:orion/services/obd/obd_collector.dart';
import 'package:orion/services/obd/obd_snapshot.dart';

final DateTime origin = DateTime.utc(2026, 8, 1, 12);

ObdSnapshot snapshot(Map<String, double> values, {int atSecond = 0}) {
  return ObdSnapshot(
    values: values,
    at: origin.add(Duration(seconds: atSecond)),
  );
}

void main() {
  late StreamController<ObdSnapshot> readings;

  setUp(() {
    // Broadcast so a test that never starts a collector can still tear the
    // controller down: closing a single-subscription controller that was never
    // listened to does not complete.
    readings = StreamController<ObdSnapshot>.broadcast();
    addTearDown(() async {
      if (!readings.isClosed) await readings.close();
    });
  });

  ObdCollector collectorWith({List<ObdLinkState>? states}) {
    return ObdCollector(
      open: () => readings.stream,
      onStateChanged: states?.add,
    );
  }

  /// Lets the collector's subscription deliver whatever is queued.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('take', () {
    test('reports a reading exactly once', () async {
      final ObdCollector collector = collectorWith()..start();

      readings.add(snapshot(<String, double>{'Engine RPM': 3200}));
      await settle();

      // The whole reason `obd_update` can be trusted: the first sample after a
      // reading carries it, and every sample after that carries nothing.
      expect(collector.take(), <String, double>{'Engine RPM': 3200});
      expect(collector.take(), isNull);
      expect(collector.take(), isNull);
    });

    test('a new reading makes it fresh again', () async {
      final ObdCollector collector = collectorWith()..start();

      readings.add(snapshot(<String, double>{'Engine RPM': 3200}));
      await settle();
      collector.take();

      readings.add(snapshot(<String, double>{'Engine RPM': 4100}));
      await settle();

      expect(collector.take(), <String, double>{'Engine RPM': 4100});
    });

    test('nothing before the first reading', () {
      final ObdCollector collector = collectorWith()..start();
      expect(collector.take(), isNull);
    });

    test('carries every channel, not just the one that just answered', () async {
      // An ELM327 answers one PID per round trip, but a sample needs the whole
      // picture — the service accumulates, and this must not undo that.
      final ObdCollector collector = collectorWith()..start();

      readings.add(
        snapshot(<String, double>{'Engine RPM': 3200, 'Throttle (%)': 40}),
      );
      await settle();

      expect(collector.take(), <String, double>{
        'Engine RPM': 3200,
        'Throttle (%)': 40,
      });
    });
  });

  group('link state', () {
    test('connecting, then live on the first reading', () async {
      final List<ObdLinkState> states = <ObdLinkState>[];
      final ObdCollector collector = collectorWith(states: states)..start();

      expect(collector.state, ObdLinkState.connecting);
      readings.add(snapshot(<String, double>{'Engine RPM': 900}));
      await settle();

      expect(collector.state, ObdLinkState.live);
      expect(states, <ObdLinkState>[
        ObdLinkState.connecting,
        ObdLinkState.live,
      ]);
    });

    test('a failure is reported and never thrown', () async {
      final List<ObdLinkState> states = <ObdLinkState>[];
      final ObdCollector collector = collectorWith(states: states)..start();

      // No adapter in the car. This must not reach the caller: a driver who
      // left the dongle at home still wants their laps.
      readings.addError(
        const BluetoothFailure(BluetoothFailureReason.connectionFailed),
      );
      await settle();

      expect(collector.state, ObdLinkState.lost);
      expect(collector.take(), isNull);
    });

    test(
      'a link that dropped is distinct from one that never came up',
      () async {
        final ObdCollector connected = collectorWith()..start();
        readings.add(snapshot(<String, double>{'Engine RPM': 900}));
        await settle();
        await readings.close();
        await settle();
        expect(connected.state, ObdLinkState.lost);

        final StreamController<ObdSnapshot> empty =
            StreamController<ObdSnapshot>.broadcast();
        final ObdCollector never = ObdCollector(open: () => empty.stream)
          ..start();
        await empty.close();
        await settle();
        // Nothing was lost, because nothing ever answered.
        expect(never.state, ObdLinkState.off);
      },
    );

    test('stop returns it to off', () async {
      final ObdCollector collector = collectorWith()..start();
      readings.add(snapshot(<String, double>{'Engine RPM': 900}));
      await settle();

      await collector.stop();

      expect(collector.state, ObdLinkState.off);
    });

    test('starting twice opens one subscription', () async {
      var opens = 0;
      final ObdCollector collector =
          ObdCollector(
              open: () {
                opens++;
                return readings.stream;
              },
            )
            ..start()
            ..start();
      expect(collector.state, ObdLinkState.connecting);

      expect(opens, 1);
    });
  });

  group('retry', () {
    test('a failed link is tried again and can come back', () {
      fakeAsync((FakeAsync async) {
        int opens = 0;
        final ObdCollector collector = ObdCollector(
          open: () => ++opens == 1
              ? Stream<ObdSnapshot>.error(
                  const BluetoothFailure(BluetoothFailureReason.deviceNotFound),
                )
              : readings.stream,
        )..start();
        async.flushMicrotasks();
        expect(collector.state, ObdLinkState.lost);

        async.elapse(collector.retryDelay);
        readings.add(snapshot(<String, double>{'Engine RPM': 900}));
        async.flushMicrotasks();

        expect(collector.state, ObdLinkState.live);
        expect(collector.take(), <String, double>{'Engine RPM': 900});
      });
    });

    test('a car that refused everything is asked again', () {
      fakeAsync((FakeAsync async) {
        int opens = 0;
        final ObdCollector collector = ObdCollector(
          open: () {
            opens++;
            return const Stream<ObdSnapshot>.empty();
          },
        )..start();
        async.elapse(collector.retryDelay * 2);

        expect(opens, 3);
        collector.stop();
      });
    });

    test('stop ends the retries', () {
      fakeAsync((FakeAsync async) {
        int opens = 0;
        final ObdCollector collector = ObdCollector(
          open: () {
            opens++;
            return const Stream<ObdSnapshot>.empty();
          },
        )..start();
        async.flushMicrotasks();
        collector.stop();
        async.elapse(collector.retryDelay * 4);

        expect(opens, 1);
      });
    });
  });

  test('retired channels are surfaced', () async {
    final ObdCollector collector = collectorWith()..start();

    readings.add(
      ObdSnapshot(
        values: const <String, double>{'Engine RPM': 900},
        at: origin,
        retired: const <String>['MAF (g/s)'],
      ),
    );
    await settle();

    // So the editor can say which channel this car refused rather than leaving
    // a driver wondering why a column came out empty.
    expect(collector.retired, <String>['MAF (g/s)']);
  });

  group('canCollectObd', () {
    const ObdChannel channel = ObdChannel(
      name: 'Engine RPM',
      unit: 'rpm',
      mode: 1,
      pidHex: '0C',
    );

    test('needs both an adapter and something to poll', () {
      expect(canCollectObd('AA:BB', const <ObdChannel>[channel]), isTrue);
      expect(canCollectObd(null, const <ObdChannel>[channel]), isFalse);
      expect(canCollectObd('', const <ObdChannel>[channel]), isFalse);
      expect(canCollectObd('AA:BB', const <ObdChannel>[]), isFalse);
    });
  });
}
