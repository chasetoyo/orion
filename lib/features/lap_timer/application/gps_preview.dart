import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/position_fix.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/device_link.dart';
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
/// tab happens to exist in an `IndexedStack`. That only works while everything
/// between here and the screen is `autoDispose` too, and while the timer stops
/// watching when it is covered.
///
/// **The phone's receiver also stops when the app is hidden.** The stream
/// carries the background flags a recording needs, so left alone it would keep
/// tracking a driver who had only pocketed the phone. The preview shares those
/// settings rather than asking for weaker ones: geolocator hands every caller
/// the stream that is already open, so a session started over a foreground-only
/// preview would record foreground-only and lose its laps at screen lock.
///
/// **Rides a standby link; never opens one.** [BluetoothService.raceBoxFixes]
/// will scan and connect on its own when there is nothing to ride, and that
/// is right for a session — a driver pressing Start has asked for the device.
/// It is wrong here. This provider rebuilds every time the link state changes,
/// so once connecting was allowed to fail the pair became a loop: the attempt
/// gave up, clearing the link entry rebuilt the provider, the provider
/// reached for the device again, and a RaceBox that was flat or left at home
/// held the radio in a twelve-second scan every fifteen seconds for as long as
/// the tab was open. A failed attempt now stops, and the tile reports the
/// device as unreachable until something asks again — the launch sweep, or a
/// tap on Connect.
///
/// It also subsumes the manual-disconnect check this used to make: a logger
/// the driver disconnected by hand is not connected, so there is nothing to
/// ride and nothing to undo their tap.
///
/// **Watching the link state is load-bearing, not incidental.**
/// [TelemetrySource.watch] documents its stream as ending when the link is
/// gone and never resuming on its own — the recorder relies on exactly that to
/// leave a gap rather than paper over a lost link mid-session. This preview has
/// the opposite job: it is read before anyone has committed to a session, so a
/// link that drops and comes back should show the tile re-acquiring, not the
/// last fix the RaceBox sent before it dropped. Riverpod only calls
/// [TelemetrySource.watch] again when one of its dependencies changes, so
/// without this the provider kept its old subscription — dead the moment the
/// stream ended — and `whenOrNull(data: ...)` in `session_readiness.dart` kept
/// answering with the fix that was live right before the disconnect, forever.
final AutoDisposeStreamProvider<PositionFix>
gpsPreviewProvider = StreamProvider.autoDispose<PositionFix>((Ref ref) {
  final LapTimerPhase phase = ref.watch(
    sessionRecorderProvider.select((LapTimerState state) => state.phase),
  );
  if (phase.isRecording) return const Stream<PositionFix>.empty();

  final String? raceBoxId = ref.watch(activeRaceBoxIdProvider);
  if (raceBoxId != null) {
    final DeviceLinkState? link = ref.watch(
      deviceLinkStatesProvider.select(
        (AsyncValue<Map<String, DeviceLinkState>> links) =>
            links.valueOrNull?[raceBoxId],
      ),
    );
    if (link != DeviceLinkState.connected) {
      return const Stream<PositionFix>.empty();
    }
  } else {
    // Invalidating cancels the stream there and then. A watched flag would
    // wait for the next frame, and a hidden app does not draw one.
    final AppLifecycleListener listener = AppLifecycleListener(
      onHide: ref.invalidateSelf,
      onShow: ref.invalidateSelf,
    );
    ref.onDispose(listener.dispose);
    final AppLifecycleState? app = WidgetsBinding.instance.lifecycleState;
    if (app == AppLifecycleState.hidden || app == AppLifecycleState.paused) {
      return const Stream<PositionFix>.empty();
    }
  }

  // Piped through a controller so disposal really cancels. Riverpod keeps a
  // provider's own subscription open until its first value, so leaving the
  // tab indoors, before any fix, would leave the GPS searching.
  final StreamController<PositionFix> fixes = StreamController<PositionFix>();
  final StreamSubscription<PositionFix> source = ref
      .watch(telemetrySourceProvider)
      .watch()
      .listen(fixes.add, onError: fixes.addError, onDone: fixes.close);
  ref.onDispose(() {
    unawaited(source.cancel());
    unawaited(fixes.close());
  });
  return fixes.stream;
}, name: 'gpsPreview');

/// The kind of source the preview is coming from, so a tile can say whether it
/// is describing a logger or the handset.
final Provider<TelemetrySourceKind> previewSourceKindProvider =
    Provider<TelemetrySourceKind>((Ref ref) {
      return ref.watch(telemetrySourceProvider).kind;
    }, name: 'previewSourceKind');
