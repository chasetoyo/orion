import 'package:flutter/material.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/session_listing.dart';

/// One session in the list: track and layout, when it was, the best lap, and
/// the score as a corner chip.
///
/// A row still waiting to reach the server renders the same shape with a
/// status pill where the score goes, and no lap time — the times that matter
/// are the server's, computed from the sample timestamps, and showing a local
/// guess that changes an hour later is worse than showing none.
class SessionRow extends StatelessWidget {
  const SessionRow({required this.listing, required this.onTap, super.key});

  final SessionListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String trackName = listing.trackName ?? strings.sessionsUnknownTrack;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: trackName,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    trackName,
                    style: context.typography.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _subtitle(strings),
                    style: context.typography.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_bestLap case final LapTime bestLap) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      bestLap.label,
                      style: AppTypography.numeric(
                        size: 17,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            _Trailing(listing: listing),
          ],
        ),
      ),
    );
  }

  LapTime? get _bestLap => switch (listing) {
    SyncedSessionListing(:final StoredSession session) =>
      session.summary?.bestLap,
    PendingSessionListing() => null,
  };

  String _subtitle(AppStrings strings) {
    final List<String> parts = <String>[
      if (listing.configName != null) listing.configName!,
      if (listing.startedAt case final DateTime startedAt)
        DateFormatting.mediumDate(startedAt, strings.localeName),
      if (listing case PendingSessionListing(:final RecordedSession recording))
        strings.sessionsPendingLaps(recording.lapCount),
    ];
    return parts.join(' · ');
  }
}

/// The right-hand slot: a score, or why there isn't one yet.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.listing});

  final SessionListing listing;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    switch (listing) {
      case PendingSessionListing(:final RecordedSession recording):
        return RlChip.status(
          label: _pendingLabel(recording, strings),
          tone: recording.uploadState == RecordingUploadState.failed
              ? palette.danger
              : palette.warning,
        );

      case SyncedSessionListing(:final StoredSession session):
        // A session with no summary yet reads as "scoring" rather than a
        // zero — Perseus computes summaries asynchronously, and a session
        // this sync just learned about may not have one yet.
        if (session.summary?.scoreOverall case final double score) {
          return RlScoreChip(score: score);
        }
        return Text(
          strings.sessionsScoring,
          style: context.typography.labelMedium?.copyWith(
            color: palette.inkFaint,
          ),
        );
    }
  }

  /// Deliberately vague about failure. An upload that hasn't landed is the
  /// app's problem to solve, not something to interrupt someone with — the
  /// detail, and the way out, live in the sheet behind a tap.
  static String _pendingLabel(RecordedSession recording, AppStrings strings) {
    return switch (recording.uploadState) {
      RecordingUploadState.uploading => strings.sessionsPendingUploading,
      RecordingUploadState.uploaded => strings.sessionsPendingProcessing,
      _ => strings.sessionsPendingWaiting,
    };
  }
}
