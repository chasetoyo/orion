import 'package:flutter/widgets.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_sheet.dart';

/// Asks before a session is deleted, saying which one: a track day leaves
/// several at one track on one day, told apart by the time alone.
Future<bool> confirmSessionDelete(
  BuildContext context, {
  required String title,
  required DateTime? startedAt,
}) async {
  final AppStrings strings = context.strings;
  final DateTime? started = startedAt?.toLocal();
  final bool? confirmed = await RlSheet.confirm(
    context: context,
    title: strings.sessionsRemoveSheetTitle,
    message: strings.sessionsRemoveSheetBody(
      <String>[
        title,
        if (started != null) ...<String>[
          DateFormatting.sessionDate(started, strings.localeName),
          DateFormatting.clockTime(
            started,
            strings.localeName,
            use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
          ),
        ],
      ].join(' · '),
    ),
    confirmLabel: strings.sessionsRemoveConfirm,
    cancelLabel: strings.actionCancel,
    isDestructive: true,
  );
  return confirmed ?? false;
}
