import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../lap_timer/presentation/widgets/session_type_display.dart';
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
    this.filled = true,
    super.key,
  });

  /// Sits on a filled card. Off, the row is flat with a hairline beneath it,
  /// for a list that already lives on the page.
  final bool filled;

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
    final AppPalette palette = context.palette;
    final String trackName = _title(strings);
    final bool pending = listing is PendingSessionListing;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.gutter,
        right: AppSpacing.gutter,
        bottom: filled ? AppSpacing.sm : 0,
      ),
      child: RlPressable(
        onPressed: onTap,
        highlightRadius: AppRadii.xl + 2,
        semanticLabel: trackName,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: filled
              ? BoxDecoration(
                  color: palette.surface,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.xl + 2),
                  ),
                )
              : BoxDecoration(
                  border: Border(bottom: BorderSide(color: palette.hairline)),
                ),
          child: filled
              ? _filledBody(context, ref, strings, palette, trackName)
              : Row(
                  children: <Widget>[
                    if (pending)
                      const _PendingMark()
                    else if (showLayout)
                      TrackLayoutMark(
                        config: ref.watch(
                          trackConfigsByIdProvider,
                        )[_trackConfigId],
                        size: 96,
                        height: 72,
                        strokeWidth: 2.2,
                        padding: AppSpacing.xs,
                        color: palette.inkMuted,
                      ),
                    if (pending || showLayout)
                      const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            trackName,
                            style: context.typography.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _subtitle(strings),
                            style: context.typography.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _Trailing(listing: listing, bestLap: _bestLap),
                  ],
                ),
        ),
      ),
    );
  }

  /// The card: the layout large at the left edge, the name in full, then the
  /// details, with best lap and score on one bottom line. It is the Sessions
  /// tab's card, so it gives the drive room to read as an achievement.
  Widget _filledBody(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    AppPalette palette,
    String trackName,
  ) {
    final LapTime? lap = _bestLap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (listing is PendingSessionListing)
          const _PendingMark()
        else if (showLayout)
          TrackLayoutMark(
            config: ref.watch(trackConfigsByIdProvider)[_trackConfigId],
            size: 200,
            height: 120,
            strokeWidth: 2.4,
            padding: AppSpacing.xs,
            color: palette.inkMuted,
          ),
        if (listing is PendingSessionListing || showLayout)
          const SizedBox(height: AppSpacing.lg),
        Text(
          trackName,
          style: context.typography.headlineLarge,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _subtitle(strings),
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (lap != null)
                    Text(
                      lap.label,
                      style: AppTypography.numeric(
                        size: 20,
                        color: palette.ink,
                        weight: FontWeight.w600,
                      ).copyWith(letterSpacing: 0),
                    ),
                  if (lap != null)
                    Text(
                      strings.summaryBestLapLabel,
                      style: context.typography.labelSmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            _Status(listing: listing),
          ],
        ),
      ],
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

  /// A recording knows its own lap count before anything has been uploaded;
  /// a synced session takes the server's, which is null until the summary is
  /// computed.
  int? get _lapCount {
    // An untimed session genuinely has none, and "0 laps" reads as a drive
    // that failed to record any rather than as one that was never counting.
    if (!listing.timesLaps) return null;
    return switch (listing) {
      SyncedSessionListing(:final StoredSession session) =>
        session.summary?.lapCount,
      PendingSessionListing(:final RecordedSession recording) =>
        recording.lapCount,
    };
  }

  String _title(AppStrings strings) {
    if (grouping == SessionGrouping.track && listing.configName != null) {
      return listing.configName!;
    }
    final String? trackName = listing.trackName;
    if (trackName != null) return trackName;

    // **"Unknown track" is a sync problem; a free drive is not.** An untimed
    // session with no track attached is exactly what the driver asked for, and
    // a row that reports it as a missing name sends them looking for a fault.
    // Named by its discipline instead, which is the only true thing the row
    // has to lead with.
    final SessionType? type = listing.sessionType;
    if (type != null && !type.timesLaps) return type.label(strings);
    return strings.sessionsUnknownTrack;
  }

  String _subtitle(AppStrings strings) {
    final bool titleIsConfig =
        grouping == SessionGrouping.track && listing.configName != null;
    final SessionType? type = listing.sessionType;

    final List<String> parts = <String>[
      // Only where it isn't already the title, and never for a circuit — every
      // row in this list was one until now, so saying so on all of them would
      // add a word to every line to distinguish nothing.
      if (type != null &&
          !type.timesLaps &&
          _title(strings) != type.label(strings))
        type.label(strings),
      if (!titleIsConfig && listing.configName != null) listing.configName!,
      if (listing.startedAt != null)
        grouping == SessionGrouping.date
            ? DateFormatting.dayOfWeekDate(
                listing.startedAt!,
                strings.localeName,
              )
            : DateFormatting.mediumDate(listing.startedAt!, strings.localeName),
      if (listing is PendingSessionListing && _lapCount != null)
        strings.sessionsLapCount(_lapCount!),
    ];
    return parts.join(' · ');
  }
}

/// The right-hand edge: the best lap over its score, or why there isn't one
/// yet.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.listing, required this.bestLap});

  final SessionListing listing;

  /// Absent on a pending row, and on a synced one Perseus hasn't summarised.
  final LapTime? bestLap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (bestLap case final LapTime lap) ...<Widget>[
          Text(
            // The full thousandths: this is the figure the row is about.
            lap.label,
            style: AppTypography.numeric(
              size: 24,
              color: palette.ink,
              weight: FontWeight.w600,
            ).copyWith(letterSpacing: 0),
          ),
          const SizedBox(height: AppSpacing.xs + 1),
        ],
        _Status(listing: listing),
      ],
    );
  }
}

/// Where a pending row's layout would be: a cloud on a raised tile, since
/// the drive is waiting on the network rather than on a track.
class _PendingMark extends StatelessWidget {
  const _PendingMark();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: 56,
      height: 40,
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md + 2)),
      ),
      alignment: Alignment.center,
      child: RlGlyph(RlGlyphs.cloud, color: palette.inkMuted),
    );
  }
}

/// A score, or why there isn't one yet.
class _Status extends StatelessWidget {
  const _Status({required this.listing});

  final SessionListing listing;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    switch (listing) {
      case PendingSessionListing(:final RecordedSession recording):
        final bool moving =
            recording.uploadState == RecordingUploadState.uploading ||
            recording.uploadState == RecordingUploadState.uploaded;
        return RlChip.status(
          label: _pendingLabel(recording, strings),
          tone: moving ? palette.accent : palette.inkMuted,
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
          style: context.typography.bodySmall,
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
