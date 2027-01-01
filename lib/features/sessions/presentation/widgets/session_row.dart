import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../lap_timer/presentation/widgets/session_type_display.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/drive_trace.dart';
import '../../application/session_filters.dart';
import '../../application/session_listing.dart';
import 'drive_route_mark.dart';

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

  /// Where the filled card sits in its row, and how round it is, for whatever
  /// has to line up with it.
  static const EdgeInsets cardInsets = EdgeInsets.only(
    left: AppSpacing.gutter,
    right: AppSpacing.gutter,
    bottom: AppSpacing.md,
  );
  static const double cardRadius = AppRadii.xl + 2;

  /// The mark sets the card's height. Tall enough to hold a wrapped name over
  /// a wrapped subtitle, so the list doesn't alternate between card sizes.
  static const double _markWidth = 96;
  static const double _markHeight = 88;

  /// Rows with no mark keep the same height.
  static const double _minHeight = _markHeight + AppSpacing.sm * 2;

  /// The star on a personal best, in the card's top right corner.
  static const double _starSize = 14;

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
    final bool isPersonalBest = listing.isPersonalBest;

    return Padding(
      padding: filled ? cardInsets : cardInsets.copyWith(bottom: 0),
      child: RlPressable(
        onPressed: onTap,
        highlightRadius: cardRadius,
        semanticLabel: trackName,
        child: Container(
          // A flat row has no card to fill, and its text starts on the page
          // edge like the heading above it.
          constraints: BoxConstraints(minHeight: filled ? _minHeight : 0),
          padding: EdgeInsets.symmetric(
            horizontal: filled ? AppSpacing.md : AppSpacing.xs,
            vertical: filled ? AppSpacing.sm : AppSpacing.md,
          ),
          decoration: filled
              ? BoxDecoration(
                  color: palette.surface,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(cardRadius),
                  ),
                )
              : BoxDecoration(
                  border: Border(bottom: BorderSide(color: palette.hairline)),
                ),
          child: Stack(
            // The row still fills the card's minimum height and centres in it.
            fit: StackFit.passthrough,
            children: <Widget>[
              Row(
                children: <Widget>[
                  if (pending)
                    const _PendingMark()
                  else if (showLayout && _freeDriveId != null)
                    _DriveMark(sessionId: _freeDriveId!)
                  else if (showLayout)
                    // Quiet on purpose: the outline says which circuit at a glance,
                    // and the accent is kept for the things that can be tapped.
                    TrackLayoutMark(
                      config: ref.watch(
                        trackConfigsByIdProvider,
                      )[_trackConfigId],
                      size: _markWidth,
                      height: _markHeight,
                      strokeWidth: 2.6,
                      padding: AppSpacing.xs,
                      color: palette.inkMuted,
                    ),
                  if (pending || showLayout)
                    const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(trackName, style: context.typography.titleMedium),
                        const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
                        Text(
                          _subtitle(strings),
                          style: context.typography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _Trailing(
                    listing: listing,
                    bestLap: _bestLap,
                    isPersonalBest: isPersonalBest,
                  ),
                ],
              ),
              if (isPersonalBest)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Semantics(
                    label: strings.sessionsPersonalBest,
                    child: RlGlyph(
                      RlGlyphs.star,
                      size: _starSize,
                      // Softened: a mark on the card, not its headline. Blended
                      // rather than translucent, or the glyph's stroke would
                      // show as a rim over its fill.
                      color: Color.alphaBlend(
                        palette.accent.withValues(alpha: 0.7),
                        palette.surface,
                      ),
                    ),
                  ),
                ),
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

  /// Set for an uploaded free drive, which has a route to draw where other
  /// sessions have a layout.
  String? get _freeDriveId => switch (listing) {
    SyncedSessionListing(:final StoredSession session)
        when session.isFreeDrive =>
      session.id,
    _ => null,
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
      // Non-breaking spaces so a wrapping subtitle never splits the date.
      if (listing.startedAt != null)
        DateFormatting.sessionDate(
          listing.startedAt!.toLocal(),
          strings.localeName,
        ).replaceAll(' ', '\u00a0'),
      if (listing is PendingSessionListing && _lapCount != null)
        strings.sessionsLapCount(_lapCount!),
    ];
    return parts.join(' · ');
  }
}

/// The right-hand edge: the best lap over its score, or why there isn't one
/// yet.
class _Trailing extends StatelessWidget {
  const _Trailing({
    required this.listing,
    required this.bestLap,
    required this.isPersonalBest,
  });

  final SessionListing listing;

  /// Absent on a pending row, and on a synced one Perseus hasn't summarised.
  final LapTime? bestLap;

  /// Leaves the corner above the time free for the star.
  final bool isPersonalBest;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget figures = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (bestLap case final LapTime lap) ...<Widget>[
          Text(
            // The full thousandths: this is the figure the row is about, so it
            // is the heaviest thing on the card without crowding the name.
            lap.label,
            style: AppTypography.numeric(
              size: 16,
              color: palette.ink,
              weight: FontWeight.w600,
            ).copyWith(letterSpacing: 0),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _Status(listing: listing),
      ],
    );
    if (!isPersonalBest) return figures;
    return Padding(
      padding: const EdgeInsets.only(
        top: SessionRow._starSize + AppSpacing.xxs,
      ),
      child: figures,
    );
  }
}

/// Where a free drive went, in the slot a circuit's outline has.
///
/// Empty while the route loads, then a car if there is none to draw: the
/// not-driven-yet ring would be wrong for a drive that happened.
class _DriveMark extends ConsumerWidget {
  const _DriveMark({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ApiSessionTrace> trace = ref.watch(
      driveRouteProvider(sessionId),
    );
    final List<ApiTracePoint> points =
        trace.valueOrNull?.points ?? const <ApiTracePoint>[];
    final List<double> elapsed = <double>[
      for (final ApiTracePoint p in points) p.elapsedS,
    ];
    return SizedBox(
      width: SessionRow._markWidth,
      height: SessionRow._markHeight,
      child: points.length >= 2
          ? RepaintBoundary(
              child: DriveRouteMark(
                positions: <GeoPoint>[
                  for (final ApiTracePoint p in points) p.position,
                ],
                elapsedS: elapsed,
                maxGapS: dropoutGapS(elapsed),
                compact: true,
              ),
            )
          : trace.isLoading
          ? null
          : Icon(SessionType.freeDrive.icon, color: context.palette.inkMuted),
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
      width: SessionRow._markWidth,
      height: SessionRow._markHeight,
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
          tone: recording.uploadState == RecordingUploadState.failed
              ? palette.destructive
              : moving
              ? palette.accent
              : palette.inkMuted,
        );

      case SyncedSessionListing(:final StoredSession session):
        final StoredSessionSummary? summary = session.summary;
        // A free drive is never scored, so it has nothing to wait for and
        // nothing to show here; its discipline is already the title.
        if (!session.timesLaps ||
            summary?.scoreReasons.reasonFor(SessionScore.overall) ==
                ScoreReason.notScoredFreeDrive) {
          return const SizedBox.shrink();
        }
        // Only a session with no summary is still being scored. One with a
        // summary and no overall is finished, and one the server gave up on
        // will never have one.
        if (summary == null && !session.analysisStalled) {
          return Text(
            strings.sessionsScoring,
            style: context.typography.bodySmall,
          );
        }
        return RlScoreChip(
          score: summary?.scoreOverall,
          lowConfidence: summary?.isLowConfidence ?? false,
        );
    }
  }

  /// Vague about an upload that hasn't landed yet: that is the app's problem to
  /// solve. One the server refused is the driver's, and nothing happens to it
  /// until they open it.
  static String _pendingLabel(RecordedSession recording, AppStrings strings) {
    return switch (recording.uploadState) {
      RecordingUploadState.uploading => strings.sessionsPendingUploading,
      RecordingUploadState.uploaded => strings.sessionsPendingProcessing,
      RecordingUploadState.failed => strings.sessionsPendingFailed,
      _ => strings.sessionsPendingWaiting,
    };
  }
}
