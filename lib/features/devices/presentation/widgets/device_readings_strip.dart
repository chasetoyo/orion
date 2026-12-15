import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/bluetooth/device_battery.dart';
import '../../../../services/bluetooth/device_gps_signal.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_card.dart';

/// Everything a device is reporting right now, side by side.
///
/// One strip rather than a stack of rows: charge, link and GPS are all answers
/// to "can I go out and record a lap", and a driver checks them together. Read
/// across, not down.
///
/// Every cell here is a *reading* off a live link, which is why the values fall
/// back to a placeholder the moment the link drops while the cells themselves
/// stay put. A strip that lost a column on disconnect would move the two
/// readings that remain, and the thing you were looking at would be somewhere
/// else by the time you looked back.
class DeviceReadingsStrip extends StatelessWidget {
  const DeviceReadingsStrip({
    required this.device,
    required this.link,
    required this.units,
    this.battery,
    this.gpsSignal,
    super.key,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final UnitSystem units;
  final DeviceBattery? battery;
  final DeviceGpsSignal? gpsSignal;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    // Only a RaceBox carries a battery service and a GNSS receiver. An adapter
    // gets the one cell it can actually answer rather than two columns of
    // dashes, which would read as hardware that is failing to report.
    final bool isRaceBox = device.deviceType == ApiDeviceType.raceBoxMini;
    final DeviceBattery? charge = link.isConnected ? battery : null;
    final DeviceGpsSignal? signal = link.isConnected ? gpsSignal : null;

    final List<Widget> cells = <Widget>[
      if (isRaceBox)
        _Cell(
          icon: charge == null
              ? Icons.battery_unknown_rounded
              : charge.isCharging
              ? Icons.battery_charging_full_rounded
              : Icons.battery_full_rounded,
          tone: charge == null
              ? palette.inkFaint
              : charge.isCharging
              ? palette.accent
              // Charging outranks low: a device on a cable is being dealt
              // with, and warning about it trains a driver to ignore the
              // colour.
              : charge.isLow
              ? palette.warning
              : palette.success,
          value: charge == null
              ? strings.devicesValuePlaceholder
              : strings.devicesBatteryPercent(charge.percent),
          label: strings.devicesBatteryLabel,
          detail: charge != null && charge.isCharging
              ? strings.devicesBatteryChargingDetail
              : null,
        ),
      _Cell(
        icon: switch (link) {
          DeviceLinkState.connected => Icons.bluetooth_connected_rounded,
          DeviceLinkState.connecting => Icons.bluetooth_searching_rounded,
          DeviceLinkState.disconnected => Icons.bluetooth_disabled_rounded,
        },
        tone: switch (link) {
          DeviceLinkState.connected => palette.linkUp,
          DeviceLinkState.connecting => palette.linkPending,
          DeviceLinkState.disconnected => palette.linkDown,
        },
        value: switch (link) {
          DeviceLinkState.connected => strings.devicesStatusConnected,
          DeviceLinkState.connecting => strings.devicesStatusConnecting,
          DeviceLinkState.disconnected => strings.devicesStatusDisconnected,
        },
        label: strings.devicesStatusLabel,
      ),
      if (isRaceBox)
        _Cell(
          icon: signal == null
              ? Icons.gps_off_rounded
              : signal.accuracyM != null
              ? Icons.gps_fixed_rounded
              : Icons.gps_not_fixed_rounded,
          tone: signal == null
              ? palette.inkFaint
              : signal.accuracyM != null
              ? palette.success
              : palette.inkFaint,
          // Accuracy is the headline once there is a fix. Until then the
          // satellite count is the only thing moving, and watching it climb is
          // how someone knows to keep waiting rather than to go and restart the
          // device.
          value: switch (signal?.accuracyM) {
            null when signal == null => strings.devicesValuePlaceholder,
            null => strings.timerReadySatellites(signal!.satellites),
            final int accuracyM =>
              units == UnitSystem.metric
                  ? strings.timerReadyAccuracyMetres(accuracyM)
                  : strings.timerReadyAccuracyFeet(
                      Distance.fromMetres(accuracyM.toDouble()).feet.round(),
                    ),
          },
          label: strings.devicesGpsSignalLabel,
          detail: signal != null && signal.accuracyM != null
              ? strings.timerReadySatellites(signal.satellites)
              : null,
        ),
    ];

    return RlCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < cells.length; i++) ...<Widget>[
              if (i > 0) VerticalDivider(width: 1, color: palette.hairline),
              Expanded(child: cells[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// One reading: a tinted mark, the figure, and what it is a figure of.
///
/// The detail line is for the number that would otherwise have to be crammed
/// into the value — the satellite count behind an accuracy figure, say. It
/// reserves no space when there is nothing to put in it, because a blank line
/// under one cell and not its neighbours reads as a missing reading.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.icon,
    required this.tone,
    required this.value,
    required this.label,
    this.detail,
  });

  final IconData icon;
  final Color tone;
  final String value;
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.typography.titleSmall?.copyWith(color: palette.ink),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          if (detail case final String detail) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              detail,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.labelSmall?.copyWith(color: tone),
            ),
          ],
        ],
      ),
    );
  }
}
