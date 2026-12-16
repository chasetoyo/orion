import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/bluetooth/device_battery.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_pressable.dart';
import 'device_battery_readout.dart';
import 'device_icon_placeholder.dart';
import 'device_link_label.dart';

/// One paired device, in its own card: what it is, whether we can talk to it
/// right now, and how much charge it has left.
///
/// Laid out in two bands. The top names the hardware beside its mark; the
/// bottom carries the two readings that change — charge on the left, link on
/// the right — so a driver scanning the list reads a column of states rather
/// than hunting for them among labels.
///
/// It used to carry the hardware identifier as a third line. That was a MAC
/// address or a CoreBluetooth UUID — nothing a driver can act on, and nothing
/// that distinguishes two cards, since an account holds one device per type.
/// Charge is the fact that actually changes what someone does next.
class DeviceCard extends StatelessWidget {
  const DeviceCard({
    required this.device,
    required this.linkState,
    this.battery,
    this.pendingSync = false,
    this.onTap,
    super.key,
  });

  final ApiDevice device;
  final DeviceLinkState linkState;

  /// Paired here, but Perseus has not been told yet — the driver was offline.
  ///
  /// Worth a line on the card because the device works either way, and saying
  /// nothing would leave a driver who unpairs it on another phone wondering
  /// why it came back. It is a note, not a warning: nothing is broken and
  /// nothing needs doing.
  final bool pendingSync;

  /// Null for hardware that does not report charge, or has not yet.
  final DeviceBattery? battery;

  /// Opens whatever this device has to configure. Null for hardware with
  /// nothing to set — a RaceBox streams what it streams.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlPressable(
      onPressed: onTap,
      scale: 0.995,
      highlight: onTap == null
          ? null
          : context.palette.ink.withValues(alpha: 0.04),
      child: RlCard(
        child: _Body(
          device: device,
          linkState: linkState,
          battery: battery,
          pendingSync: pendingSync,
          strings: strings,
        ),
      ),
    );
  }

  /// Shared with the detail screen, so one device is never named two things.
  static String typeLabel(AppStrings strings, ApiDeviceType type) =>
      switch (type) {
        ApiDeviceType.raceBoxMini => strings.devicesTypeRaceBoxMini,
        ApiDeviceType.veepeak => strings.devicesTypeVeepeak,
        ApiDeviceType.unknown => strings.devicesTypeUnknown,
      };

  /// What the hardware is *for*, under its name.
  ///
  /// Null for a type this build does not know, which is the one case where we
  /// genuinely cannot say — inventing a role for it would be a guess printed
  /// as a fact.
  static String? roleLabel(AppStrings strings, ApiDeviceType type) =>
      switch (type) {
        ApiDeviceType.raceBoxMini => strings.devicesRoleRaceBoxMini,
        ApiDeviceType.veepeak => strings.devicesRoleVeepeak,
        ApiDeviceType.unknown => null,
      };
}

class _Body extends StatelessWidget {
  const _Body({
    required this.device,
    required this.linkState,
    required this.battery,
    required this.pendingSync,
    required this.strings,
  });

  final ApiDevice device;
  final DeviceLinkState linkState;
  final DeviceBattery? battery;
  final bool pendingSync;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final String? role = DeviceCard.roleLabel(strings, device.deviceType);

    return Row(
      children: <Widget>[
        const DeviceIconPlaceholder(size: 48),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                DeviceCard.typeLabel(strings, device.deviceType),
                style: context.typography.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (role != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  pendingSync ? strings.devicesPendingSync : role,
                  style: context.typography.bodySmall?.copyWith(
                    color: context.palette.inkFaint,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            DeviceLinkLabel(state: linkState),
            // Under the link, not beside the name: charge is the one other
            // thing that changes, and a driver reads the two together.
            if (battery != null && linkState.isConnected) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              DeviceBatteryReadout(battery: battery!, compact: true),
            ],
          ],
        ),
      ],
    );
  }
}
