import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_nav_card.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_status_dot.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../../obd/presentation/obd_screen.dart';
import '../application/units_controller.dart';
import 'gps_source_settings_screen.dart';

/// What a session records from: a receiver, and an engine.
///
/// Two doors, and between them they are the whole of what used to be a devices
/// tab plus a recording page. A driver does not think "which of my paired
/// Bluetooth devices is this" — they think "GPS" or "OBD-II", and the hardware
/// is a detail of the answer. So each door owns its input end to end: the
/// choice, the live readings, and the device itself.
///
/// Each carries the state of what is behind it — which receiver, which adapter,
/// and a dot in its link tone — so someone who opened this page to check
/// something can usually close it again without going any further.
class DevicesSettingsScreen extends ConsumerWidget {
  const DevicesSettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'devices_settings'),
    builder: (_) => const DevicesSettingsScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RlScaffold(
      appBar: RlAppBar(
        title: context.strings.menuDevices,
        showBackButton: true,
      ),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.section,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: const <Widget>[
            _GpsCard(),
            SizedBox(height: AppSpacing.md),
            _ObdCard(),
          ],
        ),
      ),
    );
  }
}

/// The way into [GpsSourceSettingsScreen], reading the same slot that screen
/// resolves in full.
class _GpsCard extends ConsumerWidget {
  const _GpsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ReadySlot gps = ref.watch(sessionReadinessProvider).gps;

    return RlNavCard(
      title: strings.timerReadyGps,
      icon: readySlotIcon(gps.kind),
      subtitle: readySlotTitle(strings, gps),
      value: gpsQualityLine(strings, ref.watch(unitsProvider), gps),
      status: RlStatusDot(
        color: readySlotTone(context.palette, gps),
        pulsing: gps.isWorking,
      ),
      onTap: () => Navigator.of(context).push(GpsSourceSettingsScreen.route()),
    );
  }
}

/// The way into [ObdScreen], with the count that decides how often each of the
/// channels behind it actually gets read.
class _ObdCard extends ConsumerWidget {
  const _ObdCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ReadySlot vehicle = ref.watch(sessionReadinessProvider).vehicle;

    final List<ObdChannel> selected = ref.watch(obdChannelsProvider);
    final List<ObdChannel> catalogue = ref
        .watch(bluetoothServiceProvider)
        .standardObdChannels;
    final int total = offeredObdChannelCount(
      selected: selected,
      catalogue: catalogue,
    );

    return RlNavCard(
      title: strings.obdTitle,
      icon: readySlotIcon(vehicle.kind),
      subtitle: vehicle.isPaired
          ? readySlotTitle(strings, vehicle)
          : strings.obdAdapterNotPaired,
      // Beside "No adapter paired", a bare count reads as a count of devices.
      value: vehicle.isPaired
          ? strings.obdChannelsOnValue(selected.length, total)
          : null,
      status: RlStatusDot(
        color: readySlotTone(context.palette, vehicle),
        pulsing: vehicle.isWorking,
      ),
      onTap: () => Navigator.of(context).push(ObdScreen.route()),
    );
  }
}
