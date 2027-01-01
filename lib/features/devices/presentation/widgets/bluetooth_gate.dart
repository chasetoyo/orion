import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/bluetooth_providers.dart';
import '../../../../services/bluetooth/bluetooth_service.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';

/// Checks the radio before an action that needs it, and explains in a sheet
/// when it can't be had.
///
/// The gate sits on the button press rather than on the screen. A driver who
/// opens Device Info wants to read the device's facts; replacing the Connect
/// button with a lecture about the radio answers a question they didn't ask,
/// and leaves them nothing to press when they've since switched Bluetooth on.
/// So the button is always there, and this is what happens if they mean it.
///
/// Returns true when the caller may go ahead. False means the driver has been
/// told why not and has already dismissed the sheet.
Future<bool> ensureBluetoothReady(BuildContext context, WidgetRef ref) async {
  final BluetoothService bluetooth = ref.read(bluetoothServiceProvider);
  BluetoothAvailability availability = await bluetooth.availability();

  // Never asked yet: the system prompt is the answer. Sending someone to
  // Settings for a permission they have not been offered is a dead end.
  if (availability.isRequestable) {
    availability = await bluetooth.request();
  }

  if (!context.mounted) return false;
  ref.invalidate(bluetoothAvailabilityProvider);
  if (availability.isReady) return true;

  await _showBlockedSheet(context, ref, availability);
  return false;
}

/// Why the radio is unavailable, and the one thing that can be done about it.
///
/// Deliberately not a route to a device's *bond*: none of the
/// supported devices encrypts its characteristics, so none is ever paired at the
/// OS level and none appears in the phone's Bluetooth list. Telling a driver
/// to forget it there sends them looking for a row that does not exist.
Future<void> _showBlockedSheet(
  BuildContext context,
  WidgetRef ref,
  BluetoothAvailability availability,
) {
  final AppStrings strings = context.strings;

  final (String title, String message) = switch (availability) {
    BluetoothAvailability.adapterOff => (
      strings.bluetoothOffSheetTitle,
      strings.bluetoothOffSheetBody,
    ),
    BluetoothAvailability.unsupported => (
      strings.bluetoothUnsupportedSheetTitle,
      strings.errorBluetoothUnsupported,
    ),
    _ => (strings.bluetoothAccessSheetTitle, strings.bluetoothAccessSheetBody),
  };

  // The button opens Orion's own page in Settings. Only a permission is there:
  // the Bluetooth switch is not, and a missing radio is nowhere.
  final bool isFixable =
      availability != BluetoothAvailability.unsupported &&
      availability != BluetoothAvailability.adapterOff;

  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => RlSheet(
      title: title,
      message: message,
      children: <Widget>[
        if (isFixable) ...<Widget>[
          RlButton(
            label: strings.bluetoothSettingsAction,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              ref.read(bluetoothServiceProvider).openAppSettings();
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        RlButton(
          label: isFixable ? strings.actionCancel : strings.actionClose,
          variant: RlButtonVariant.ghost,
          onPressed: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
  );
}
