import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/session_filters.dart';
import '../../application/session_listing.dart';

/// One session in the list: track and layout, when it was, the best lap, and
/// the score as a corner chip.
///
/// A row still waiting to reach the server renders the same shape with a
/// status pill where the score goes, and no lap time — the times that matter
/// are the server's, computed from the sample timestamps, and showing a local
/// guess that changes an hour later is worse than showing none.
class SessionRow extends ConsumerWidget {
  const SessionRow({
    required this.listing,
    required this.onTap,
    this.showLayout = true,
    this.grouping = SessionGrouping.none,
    super.key,
  });

  final SessionListing listing;
  final VoidCallback onTap;

  /// Draws the circuit outline on the left. Off on the track page, where every
  /// row is the same circuit and the layout is already drawn above the list.
  final bool showLayout;

  /// What the enclosing list has already said in its section heading, so the
  /// row doesn't repeat it. Under a date heading the row drops the date; under
  /// a track heading it leads with the layout instead of the track name.
  final SessionGrouping grouping;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final String trackName = listing.trackName ?? strings.sessionsUnknownTrack;

    return Padding(
      // The gap between cards, and the page gutter — see [TrackRow], which
      // shares the shape.
      padding: const EdgeInsets.only(
        left: AppSpacing.gutter,
        right: AppSpacing.gutter,
        bottom: AppSpacing.sm,
      ),
      child: RlPressable(
        onPressed: onTap,
        scale: 0.99,
        highlightRadius: AppRadii.lg,
        semanticLabel: trackName,
        child: RlCard(
          // Tighter vertically than horizontally: these lists run to
          // hundreds of rows, and a card that breathes on all four sides
          // costs a whole row of the screen every three or four entries.
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (showLayout) ...<Widget>[
                TrackLayoutTile(
                  config: ref.watch(trackConfigsByIdProvider)[_trackConfigId],
                  size: 48,
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _title(strings),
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
                      _BestLap(lap: bestLap),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              _Trailing(listing: listing),
            ],
          ),
        ),
      ),
    );
  }

  /// The config this session was driven on, where the row knows it. A synced
  /// session carries the id; a pending recording's is reachable, but only
  /// through the recording, and the placeholder outline is the honest answer
  /// for a drive whose track hasn't synced down yet.
  String? get _trackConfigId => switch (listing) {
    SyncedSessionListing(:final StoredSession session) => session.trackConfigId,
    PendingSessionListing(:final RecordedSession recording) =>
      recording.trackConfigId,
  };

  LapTime? get _bestLap => switch (listing) {
    SyncedSessionListing(:final StoredSession session) =>
      session.summary?.bestLap,
    PendingSessionListing() => null,
  };

  String _title(AppStrings strings) {
    if (grouping == SessionGrouping.track && listing.configName != null) {
      return listing.configName!;
    }
    return listing.trackName ?? strings.sessionsUnknownTrack;
  }

  String _subtitle(AppStrings strings) {
    final bool titleIsConfig =
        grouping == SessionGrouping.track && listing.configName != null;
    final List<String> parts = <String>[
      if (!titleIsConfig && listing.configName != null) listing.configName!,
      if (grouping != SessionGrouping.date && listing.startedAt != null)
        DateFormatting.mediumDate(listing.startedAt!, strings.localeName),
      if (listing case PendingSessionListing(:final RecordedSession recording))
        strings.sessionsPendingLaps(recording.lapCount),
    ];
    return parts.join(' · ');
  }
}

/// The session's quickest lap, named rather than left as a bare number.
///
/// Green, as the spec's "faster" green: in a list of sessions this number is
/// the one to beat rather than a delta against one, the same reading the
/// summary's lap list gives its fastest row. Which is exactly why it needs the
/// label — green on its own, in a row that also carries a date and a score,
/// does not say *what* was fast.
class _BestLap extends StatelessWidget {
  const _BestLap({required this.lap});

  final LapTime lap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Flexible(
          child: Text(
            context.strings.sessionSummaryBestLap.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.labelSmall,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          lap.label,
          style: AppTypography.numeric(size: 17, color: palette.success),
        ),
      ],
    );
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
