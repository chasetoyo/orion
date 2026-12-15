import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';

/// A single message with a single way out — the shape every async action in
/// settings reports its outcome through.
Future<void> showSettingsOutcomeSheet(
  BuildContext context, {
  required String title,
  required String message,
  IconData? icon,
}) {
  final AppStrings strings = context.strings;
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => RlSheet(
      title: title,
      message: message,
      icon: icon,
      children: <Widget>[
        RlButton(
          label: strings.actionDone,
          onPressed: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
  );
}
