import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/position_fix.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import 'lap_timer_state.dart';
import 'session_recorder.dart';

/// Fixes from whichever source the next session would use, for the readiness
/// tile to report on before anyone commits to a lap.
///
/// **Yields nothing while a session is recording.** The recorder holds the same
/// source, and for a RaceBox that source is a single BLE link — a second
/// subscriber would be fighting the recorder for the device rather than
/// watching alongside it. The empty stream lets the link go, and the stopwatch
/// screen is showing the live figures by then anyway.
///
/// `autoDispose` so the radio is released the moment nothing is watching: this
/// wakes the phone's GNSS, which is not something to leave running because a
/// tab happens to exist in an `IndexedStack`.
final AutoDisposeStreamProvider<PositionFix> gpsPreviewProvider =
    StreamProvider.autoDispose<PositionFix>((Ref ref) {
      final LapTimerPhase phase = ref.watch(
        sessionRecorderProvider.select((LapTimerState state) => state.phase),
      );
      if (phase.isRecording) return const Stream<PositionFix>.empty();

      return ref.watch(telemetrySourceProvider).watch();
    }, name: 'gpsPreview');

/// The kind of source the preview is coming from, so a tile can say whether it
/// is describing a logger or the handset.
final Provider<TelemetrySourceKind> previewSourceKindProvider =
    Provider<TelemetrySourceKind>((Ref ref) {
      return ref.watch(telemetrySourceProvider).kind;
    }, name: 'previewSourceKind');
