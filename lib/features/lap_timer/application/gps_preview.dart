import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/position_fix.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../devices/application/manual_disconnects.dart';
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
///
/// **Rebuilds on a RaceBox link drop, deliberately.** [TelemetrySource.watch]
/// documents its stream as ending when the link is gone and never resuming on
/// its own — the recorder relies on exactly that to leave a gap rather than
/// paper over a lost link mid-session. This preview has the opposite job: it
/// is read before anyone has committed to a session, so a link that drops and
/// comes back should show the tile re-acquiring, not the last fix the RaceBox
/// sent before it dropped. Riverpod only calls [TelemetrySource.watch] again
/// when one of its dependencies changes, so without watching the link here
/// the provider kept its old subscription — dead the moment the stream ended
/// — and `whenOrNull(data: ...)` in `session_readiness.dart` kept answering
/// with the fix that was live right before the disconnect, forever, because
/// nothing ever asked the source for a fresh stream.
final AutoDisposeStreamProvider<PositionFix> gpsPreviewProvider =
    StreamProvider.autoDispose<PositionFix>((Ref ref) {
      final LapTimerPhase phase = ref.watch(
        sessionRecorderProvider.select((LapTimerState state) => state.phase),
      );
      if (phase.isRecording) return const Stream<PositionFix>.empty();

      final String? raceBoxId = ref.watch(activeRaceBoxIdProvider);
      if (raceBoxId != null) {
        // A logger the driver disconnected by hand stays disconnected. This
        // preview opens a link of its own when there is no standby one to ride
        // — which made it, not the sweep, the thing that undid the tap on
        // Disconnect while the timer tab sat in the shell's `IndexedStack`.
        if (ref.watch(manualDisconnectsProvider).contains(raceBoxId)) {
          return const Stream<PositionFix>.empty();
        }
        ref.watch(
          deviceLinkStatesProvider.select(
            (AsyncValue<Map<String, DeviceLinkState>> links) =>
                links.valueOrNull?[raceBoxId],
          ),
        );
      }

      return ref.watch(telemetrySourceProvider).watch();
    }, name: 'gpsPreview');

/// The kind of source the preview is coming from, so a tile can say whether it
/// is describing a logger or the handset.
final Provider<TelemetrySourceKind> previewSourceKindProvider =
    Provider<TelemetrySourceKind>((Ref ref) {
      return ref.watch(telemetrySourceProvider).kind;
    }, name: 'previewSourceKind');
