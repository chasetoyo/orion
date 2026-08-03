import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_chip.dart';

/// Whether we can talk to one device right now.
///
/// Breathes while connecting. Discovery runs for up to twelve seconds and
/// nothing else on the card moves in that time, so a static "Connecting" chip
/// is indistinguishable from one that has hung — which is exactly the doubt a
/// driver has about Bluetooth in the first place.
///
/// **The pulse repeats for as long as the state holds**, so `pumpAndSettle`
/// will not return while a device is connecting. Widget tests covering that
/// state must `pump` a fixed duration instead.
class DeviceLinkPill extends StatefulWidget {
  const DeviceLinkPill({required this.state, super.key});

  final DeviceLinkState state;

  @override
  State<DeviceLinkPill> createState() => _DeviceLinkPillState();
}

class _DeviceLinkPillState extends State<DeviceLinkPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    // Slow enough to read as breathing rather than blinking. A fast pulse on a
    // status indicator reads as an alarm, and waiting for a connection is not
    // one.
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(DeviceLinkPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// Only ever running while connecting. A settled state must not leave a
  /// ticker scheduling frames — that is a flat battery on a screen the driver
  /// left open in a cradle.
  void _syncPulse() {
    final bool shouldPulse = widget.state == DeviceLinkState.connecting;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final (String label, Color tone, IconData icon) = switch (widget.state) {
      DeviceLinkState.connected => (
        strings.devicesStatusConnected,
        palette.linkUp,
        Icons.bluetooth_connected_rounded,
      ),
      DeviceLinkState.connecting => (
        strings.devicesStatusConnecting,
        palette.linkPending,
        Icons.bluetooth_searching_rounded,
      ),
      DeviceLinkState.disconnected => (
        strings.devicesStatusDisconnected,
        palette.linkDown,
        Icons.bluetooth_disabled_rounded,
      ),
    };

    final Widget chip = RlChip.status(label: label, tone: tone, icon: icon);
    if (widget.state != DeviceLinkState.connecting ||
        MediaQuery.disableAnimationsOf(context)) {
      return chip;
    }

    return FadeTransition(
      // Never to nothing. A pill that disappears entirely on every cycle reads
      // as a rendering fault rather than as activity.
      opacity: _pulse.drive(Tween<double>(begin: 1, end: 0.45)),
      child: chip,
    );
  }
}
