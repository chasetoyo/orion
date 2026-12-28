import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/obd/obd_snapshot.dart';
import '../../lap_timer/application/lap_timer_state.dart';
import '../../lap_timer/application/session_recorder.dart';

/// Live engine readings for the channel editor, so a row that is switched on
/// can show what it is actually producing.
///
/// The same shape as `gpsPreviewProvider`, and for the same reasons:
///
/// * **Yields nothing while a session is recording.** The recorder is already
///   polling this adapter, and an ELM327 answers one PID per round trip — a
///   second poller would be taking turns with the thing writing the file.
/// * **Rides a standby link; never opens one.** Gated on the link already
///   being connected, so an adapter that is unplugged or in another car is
///   never scanned for on the strength of a settings screen being open.
/// * **`autoDispose`**, so the conversation is torn down the moment the editor
///   is left. Ending it leaves the standby link alone — see
///   [BluetoothService.obdReadings].
///
/// Restarting on a change to the channel list is deliberate: the poller is
/// handed a fixed set of PIDs, so a channel switched on mid-visit would
/// otherwise never be asked for.
final AutoDisposeStreamProvider<ObdSnapshot> obdPreviewProvider =
    StreamProvider.autoDispose<ObdSnapshot>((Ref ref) {
      final LapTimerPhase phase = ref.watch(
        sessionRecorderProvider.select((LapTimerState state) => state.phase),
      );
      if (phase.holdsReceivers) return const Stream<ObdSnapshot>.empty();

      final String? adapter = ref.watch(pairedObdAdapterProvider);
      if (adapter == null) return const Stream<ObdSnapshot>.empty();

      final DeviceLinkState? link = ref.watch(
        deviceLinkStatesProvider.select(
          (AsyncValue<Map<String, DeviceLinkState>> links) =>
              links.valueOrNull?[adapter],
        ),
      );
      if (link != DeviceLinkState.connected) {
        return const Stream<ObdSnapshot>.empty();
      }

      final List<ObdChannel> channels = ref.watch(obdChannelsProvider);
      if (channels.isEmpty) return const Stream<ObdSnapshot>.empty();

      return ref.watch(bluetoothServiceProvider).obdReadings(adapter, channels);
    }, name: 'obdPreview');
