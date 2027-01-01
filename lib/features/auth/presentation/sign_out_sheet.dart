import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/recorded_session.dart';
import '../../../widgets/rl_sheet.dart';
import '../../lap_timer/application/recording_upload_controller.dart';

/// Asks before signing out. Recordings still waiting to upload are worth a
/// word, because they look like something a sign-out could lose.
Future<bool> confirmSignOut(
  BuildContext context,
  WidgetRef ref, {
  bool isDestructive = false,
}) async {
  final List<RecordedSession> recordings =
      ref.read(recordingsProvider).valueOrNull ?? const <RecordedSession>[];
  final int waiting = recordings
      .where(
        (RecordedSession r) => r.uploadState != RecordingUploadState.uploaded,
      )
      .length;
  final AppStrings strings = context.strings;
  final bool? confirmed = await RlSheet.confirm(
    context: context,
    title: strings.authSignOutSheetTitle,
    message: waiting == 0 ? null : strings.authSignOutSheetBody(waiting),
    confirmLabel: strings.authSignOutAction,
    cancelLabel: strings.actionCancel,
    isDestructive: isDestructive,
  );
  return confirmed ?? false;
}
