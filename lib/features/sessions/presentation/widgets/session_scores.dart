import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_sheet.dart';

/// Explains how each of the four scores is worked out.
void showScoreInfoSheet(BuildContext context) {
  final AppStrings strings = context.strings;
  showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => RlSheet(
      title: strings.scoresInfoTitle,
      message: strings.scoresInfoBody,
      children: <Widget>[
        RlSheetSection(
          label: strings.scorePace,
          children: <Widget>[_InfoBody(strings.scoresInfoPaceBody)],
        ),
        RlSheetSection(
          label: strings.scoreConsistency,
          children: <Widget>[_InfoBody(strings.scoresInfoConsistencyBody)],
        ),
        RlSheetSection(
          label: strings.scoreControl,
          children: <Widget>[_InfoBody(strings.scoresInfoControlBody)],
        ),
        RlSheetSection(
          label: strings.scoreImprovement,
          children: <Widget>[_InfoBody(strings.scoresInfoImprovementBody)],
        ),
      ],
    ),
  );
}

class _InfoBody extends StatelessWidget {
  const _InfoBody(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: context.typography.bodyMedium?.copyWith(
        color: context.palette.inkMuted,
      ),
    );
  }
}
