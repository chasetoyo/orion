import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/shell/presentation/session_replay_host.dart';
import 'package:orion/services/session_replay/session_replay.dart';

import '../support/fake_reporting.dart';

class _Recorder extends SessionRecorder {
  _Recorder(this._phase);

  final LapTimerPhase _phase;

  @override
  LapTimerState build() => LapTimerState(phase: _phase);

  set phase(LapTimerPhase phase) => state = LapTimerState(phase: phase);
}

void main() {
  Future<_Recorder> pump(
    WidgetTester tester,
    SessionReplay? replay, {
    LapTimerPhase phase = LapTimerPhase.idle,
  }) async {
    final _Recorder recorder = _Recorder(phase);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionReplayProvider.overrideWithValue(replay),
          sessionRecorderProvider.overrideWith(() => recorder),
        ],
        child: const SessionReplayHost(child: SizedBox()),
      ),
    );
    return recorder;
  }

  testWidgets('stops from getting ready until the drive is over', (
    WidgetTester tester,
  ) async {
    final FakeSessionReplay replay = FakeSessionReplay();
    final _Recorder recorder = await pump(tester, replay);
    expect(replay.calls, <String>['start']);
    expect(find.byType(ClarityMask), findsOneWidget);

    for (final LapTimerPhase phase in <LapTimerPhase>[
      LapTimerPhase.preparing,
      LapTimerPhase.awaitingFix,
      LapTimerPhase.armed,
      LapTimerPhase.running,
    ]) {
      recorder.phase = phase;
      await tester.pump();
    }
    expect(replay.calls, <String>['start', 'pause']);

    recorder.phase = LapTimerPhase.finished;
    await tester.pump();
    expect(replay.calls, <String>['start', 'pause', 'resume']);
  });

  testWidgets('starts paused when a drive is already running', (
    WidgetTester tester,
  ) async {
    final FakeSessionReplay replay = FakeSessionReplay();
    await pump(tester, replay, phase: LapTimerPhase.running);
    expect(replay.calls, <String>['pause', 'start']);
  });

  testWidgets('leaves a build without it alone', (WidgetTester tester) async {
    await pump(tester, null);
    expect(find.byType(ClarityMask), findsNothing);
  });
}
