import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../lap_timer/application/recording_upload_controller.dart';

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
    final AppPalette palette = context.palette;
    final bool hasFailed = recording.uploadState == RecordingUploadState.failed;

    return RlSheet(
      title: strings.sessionsPendingSheetTitle,
      message: switch (recording.uploadState) {
        RecordingUploadState.failed => strings.sessionsPendingSheetFailedBody,
        RecordingUploadState.uploaded =>
          strings.sessionsPendingSheetProcessingBody,
        _ => strings.sessionsPendingSheetBody,
      },
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: Text(
            <String>[
              strings.sessionsPendingRecorded(
                DateFormatting.mediumDate(
                  recording.startedAt,
                  strings.localeName,
                ),
              ),
              strings.sessionsLapCount(recording.lapCount),
              strings.sessionsPendingPoints(recording.sampleCount),
            ].join(' · '),
            textAlign: TextAlign.center,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
        ),

        // Only a recording the server actually refused offers a way out.
        // Everything else is going to resolve itself, and offering Discard for
        // a session that is merely waiting invites throwing away a real drive.
        if (hasFailed) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlButton(
            label: strings.sessionsPendingRetry,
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
