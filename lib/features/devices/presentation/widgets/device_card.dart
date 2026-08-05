import 'package:flutter/material.dart';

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
import 'device_link_pill.dart';

/// One paired device, in its own card: what it is, whether we can talk to it
/// right now, and how much charge it has left.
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
    this.onTap,
    super.key,
  });

  final ApiDevice device;
  final DeviceLinkState linkState;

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
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: _Body(
          device: device,
          linkState: linkState,
          battery: battery,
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
}

class _Body extends StatelessWidget {
  const _Body({
    required this.device,
    required this.linkState,
    required this.battery,
    required this.strings,
  });

  final ApiDevice device;
  final DeviceLinkState linkState;
  final DeviceBattery? battery;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const DeviceIconPlaceholder(),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                device.deviceName,
                style: context.typography.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                DeviceCard.typeLabel(strings, device.deviceType),
                style: context.typography.bodySmall?.copyWith(
                  color: context.palette.inkMuted,
                ),
              ),
              if (battery != null && linkState.isConnected) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                DeviceBatteryReadout(battery: battery!, compact: true),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        DeviceLinkPill(state: linkState),
      ],
    );
  }
}
