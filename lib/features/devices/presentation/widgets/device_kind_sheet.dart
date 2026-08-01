import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';

/// Device families the app can pair, in the order the sheet offers them.
const List<ApiDeviceType> pairableDeviceTypes = <ApiDeviceType>[
  ApiDeviceType.veepeak,
  ApiDeviceType.raceBoxMini,
];

/// Asks which kind of device is being paired.
///
/// A sheet rather than a dialog, per the house rule, and a sheet rather than a
/// screen because it is one question with two answers.
///
/// [paired] is the set of types the account already holds. Perseus allows one
/// device of each type, so those rows are shown disabled rather than removed:
/// a driver who cannot find RaceBox in the list is worse off than one who can
/// see it greyed out and read why.
Future<ApiDeviceType?> showDeviceKindSheet(
  BuildContext context, {
  Set<ApiDeviceType> paired = const <ApiDeviceType>{},
}) {
  return showRlSheet<ApiDeviceType>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;
      return RlSheet(
        title: strings.pairingPickTypeTitle,
        children: <Widget>[
          for (final ApiDeviceType type in pairableDeviceTypes)
            _KindRow(
              type: type,
              isPaired: paired.contains(type),
              onTap: () => Navigator.of(sheetContext).pop(type),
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

class _KindRow extends StatelessWidget {
  const _KindRow({
    required this.type,
    required this.isPaired,
    required this.onTap,
  });

  final ApiDeviceType type;
  final bool isPaired;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final (String label, IconData icon) = switch (type) {
      ApiDeviceType.veepeak => (
        strings.devicesTypeVeepeak,
        Icons.settings_input_component_outlined,
      ),
      ApiDeviceType.raceBoxMini => (
        strings.devicesTypeRaceBoxMini,
        Icons.satellite_alt_outlined,
      ),
      ApiDeviceType.unknown => (
        strings.devicesTypeUnknown,
        Icons.help_outline_rounded,
      ),
    };

    return RlListRow(
      label: label,
      icon: icon,
      // The value slot rather than a second line: it is a status, not a
      // subtitle, and it lines up with the other rows' right edge.
      value: isPaired ? strings.devicesAlreadyPaired : null,
      // A null tap is what disables it — the row loses its chevron and its
      // press feedback along with the gesture.
      onTap: isPaired ? null : onTap,
      tone: isPaired ? context.palette.inkFaint : null,
    );
  }
}
