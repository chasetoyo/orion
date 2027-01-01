import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../lap_timer/application/recording_upload_controller.dart';
import '../../../shell/application/upload_scheduler.dart';

/// What a session that hasn't reached the server yet can tell you.
///
/// A session card that ignored taps would read as broken, and this is also the
/// only place a genuinely stuck recording can be retried or thrown away from
/// outside the Timer tab.
Future<void> showPendingSessionSheet(
  BuildContext context,
  RecordedSession recording,
) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        _PendingSessionSheet(recording: recording),
  );
}

class _PendingSessionSheet extends ConsumerWidget {
  const _PendingSessionSheet({required this.recording});

  final RecordedSession recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool hasFailed = recording.uploadState == RecordingUploadState.failed;
    final AppFailure? failure =
        ref.watch(uploadFailuresProvider)[recording.id] ??
        (hasFailed ? const UnknownFailure() : null);
    final bool isWaiting =
        recording.uploadState == RecordingUploadState.pending;

    return RlSheet(
      title: hasFailed
          ? strings.sessionsPendingFailed
          : strings.sessionsPendingSheetTitle,
      message: switch (recording.uploadState) {
        RecordingUploadState.uploaded =>
          strings.sessionsPendingSheetProcessingBody,
        RecordingUploadState.failed => strings.sessionsPendingSheetFailedBody,
        _ => strings.sessionsPendingSheetBody,
      },
      children: <Widget>[
        if ((hasFailed || isWaiting) && failure != null) ...<Widget>[
          RlNotice(message: failure.describe(strings)),
          const SizedBox(height: AppSpacing.md),
        ],
        if (isWaiting)
          RlButton(
            label: strings.actionTryAgain,
            variant: RlButtonVariant.secondary,
            onPressed: () {
              Navigator.of(context).pop();
              unawaited(ref.read(uploadSchedulerProvider.notifier).uploadNow());
            },
          ),
        // Only a recording the server actually refused offers a way out.
        // Everything else is going to resolve itself, and offering Discard for
        // a session that is merely waiting invites throwing away a real drive.
        if (hasFailed) ...<Widget>[
          RlButton(
            label: strings.actionTryAgain,
            variant: RlButtonVariant.secondary,
            onPressed: () {
              Navigator.of(context).pop();
              ref
                  .read(recordingUploadControllerProvider.notifier)
                  .retry(recording.id, strings: strings);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.sessionsPendingDiscard,
            variant: RlButtonVariant.danger,
            onPressed: () => _confirmDiscard(context, ref),
          ),
        ],
      ],
    );
  }

  /// The only way to lose a recording, so it asks first. Discarding deletes the
  /// one copy of the drive on this phone, and the sheet it sits in is a single
  /// tap from the list.
  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final RecordingUploadController uploads = ref.read(
      recordingUploadControllerProvider.notifier,
    );
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.sessionsPendingDiscardTitle,
      message: strings.sessionsPendingDiscardBody,
      confirmLabel: strings.sessionsPendingDiscard,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true) return;
    if (context.mounted) Navigator.of(context).pop();
    await uploads.discard(recording.id);
  }
}
