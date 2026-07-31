import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';

/// Asks which kind of device is being paired.
///
/// A sheet rather than a dialog, per the house rule, and a sheet rather than a
/// screen because it is one question with two answers.
Future<ApiDeviceType?> showDeviceKindSheet(BuildContext context) {
  return showRlSheet<ApiDeviceType>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;
      return RlSheet(
        title: strings.pairingPickTypeTitle,
        children: <Widget>[
          RlListRow(
            label: strings.devicesTypeVeepeak,
            icon: Icons.settings_input_component_outlined,
            onTap: () => Navigator.of(sheetContext).pop(ApiDeviceType.veepeak),
          ),
          RlListRow(
            label: strings.devicesTypeRaceBoxMini,
            icon: Icons.satellite_alt_outlined,
            // Perseus already accepts the type, and the app already lists a
            // paired one — but reading a RaceBox needs the UBX framer that
            // lands with racebox_ble, so pairing one now would register a
            // device this build cannot actually talk to.
            value: strings.comingSoonLabel,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            strings.devicesSwipeHint,
            style: sheetContext.typography.labelSmall?.copyWith(
              color: sheetContext.palette.inkFaint,
            ),
          ),
        ],
      );
    },
  );
}
