import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_status_dot.dart';

/// A dot and a word: whether we can reach one device right now.
///
/// Quieter than a chip. On a list of two cards a filled pill per row was the
/// loudest thing on the page for a fact that rarely changes.
class DeviceLinkLabel extends StatelessWidget {
  const DeviceLinkLabel({required this.state, super.key});

  final DeviceLinkState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final (String label, Color tone) = switch (state) {
      DeviceLinkState.connected => (
        strings.devicesStatusConnected,
        palette.linkUp,
      ),
      DeviceLinkState.connecting => (
        strings.devicesStatusConnecting,
        palette.linkPending,
      ),
      DeviceLinkState.disconnected => (
        strings.devicesStatusDisconnected,
        palette.linkDown,
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlStatusDot(
          color: tone,
          size: 8,
          pulsing: state == DeviceLinkState.connecting,
        ),
        const SizedBox(width: AppSpacing.sm - 2),
        Text(label, style: context.typography.bodySmall?.copyWith(color: tone)),
      ],
    );
  }
}
