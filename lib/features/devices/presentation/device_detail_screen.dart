import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_gps_signal.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import 'widgets/device_actions.dart';
import 'widgets/device_card.dart';
import 'widgets/device_icon_placeholder.dart';
import 'widgets/device_readings_strip.dart';

/// One device: what it is, whether we can reach it, and how to fix it if not.
///
/// The screen opens on the hardware itself, then on everything it is reporting
/// right now, read across in one strip. That is the whole question someone
/// standing beside their car has. Everything that is a *fact* rather than a
/// reading — serials, revisions, what the device calls itself — sits behind the
/// Device info row, where it can be read out without being in the way.
///
/// It is strictly about the box. What the box is *for* — a GPS source, a set of
/// engine channels — belongs to the settings screen that owns that input, and
/// those screens now carry [DeviceActions] themselves. This screen is what is
/// left when you arrive at a device without arriving through what it does.
class DeviceDetailScreen extends ConsumerWidget {
  const DeviceDetailScreen({required this.device, super.key});

  static Route<void> route(ApiDevice device) => MaterialPageRoute<void>(
    builder: (_) => DeviceDetailScreen(device: device),
  );

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final DeviceLinkState link =
        (ref.watch(deviceLinkStatesProvider).valueOrNull ??
            const <String, DeviceLinkState>{})[device.hardwareId] ??
        DeviceLinkState.disconnected;
    final DeviceBattery? battery =
        (ref.watch(deviceBatteryProvider).valueOrNull ??
        const <String, DeviceBattery>{})[device.hardwareId];
    final DeviceGpsSignal? gpsSignal =
        (ref.watch(deviceGpsSignalProvider).valueOrNull ??
        const <String, DeviceGpsSignal>{})[device.hardwareId];
    final UnitSystem units = ref.watch(unitsProvider);
    final bool isLowOnCharge =
        link.isConnected &&
        battery != null &&
        battery.isLow &&
        !battery.isCharging;

    return RlScaffold(
      appBar: RlAppBar(
        title: DeviceCard.typeLabel(strings, device.deviceType),
        eyebrow: DeviceCard.roleLabel(strings, device.deviceType),
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        children: <Widget>[
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  const Center(child: DeviceIconPlaceholder(size: 152)),
                  const SizedBox(height: AppSpacing.xl),
                  DeviceReadingsStrip(
                    device: device,
                    link: link,
                    units: units,
                    battery: battery,
                    gpsSignal: gpsSignal,
                  ),
                  if (isLowOnCharge) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      strings.devicesBatteryLowHint,
                      textAlign: TextAlign.center,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.warning,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  // Unpairing leaves: the card this screen describes is gone,
                  // and a detail screen for a device the account no longer
                  // holds is a dead end.
                  DeviceActions(device: device, onRemoved: navigator.pop),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
