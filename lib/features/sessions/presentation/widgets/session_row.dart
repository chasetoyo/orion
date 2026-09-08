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
import '../../../../services/api/models/api_session.dart';
import '../../../../services/database/recorded_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_chip.dart';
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

  /// The card's height as well as the layout's, since the layout fills it —
  /// same as [TrackRow], so the two tabs keep one rhythm.
  static const double _tileSize = 80;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final String trackName = _title(strings);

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
          // No padding of its own: the layout fills the leading edge corner to
          // corner, and the padding that would have inset it belongs to the
          // text beside it instead. See [TrackRow], which is the same card.
          padding: EdgeInsets.zero,
          child: Row(
            children: <Widget>[
              if (showLayout)
                TrackLayoutTile(
                  config: ref.watch(trackConfigsByIdProvider)[_trackConfigId],
                  size: _tileSize,
                ),
              // Everything the row says, stacked. A second column of numbers
              // beside this one was costing the track name half its width,
              // and a circuit's name is what the eye is actually looking for
              // — "Barber Motorsports Park" now fits where it used to
              // ellipse.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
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
                      const SizedBox(height: AppSpacing.xs),
                      _Result(bestLap: _bestLap, lapCount: _lapCount),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: _Trailing(listing: listing),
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
      if (grouping != SessionGrouping.date && listing.startedAt != null)
        DateFormatting.mediumDate(listing.startedAt!, strings.localeName),
    ];
    return parts.join(' · ');
  }
}

/// What the drive came to: the best lap, and how many laps it took.
///
/// The lap time carries no label. It is the only green number on the row, it
/// is set in the numeric face, and it sits at the foot of the card where a
/// result sits — which between them say "lap time" more quietly than the word
/// would, and the word was costing a line.
class _Result extends StatelessWidget {
  const _Result({required this.bestLap, required this.lapCount});

  /// Absent on a pending row, and on a synced one Perseus hasn't summarised.
  final LapTime? bestLap;

  final int? lapCount;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (bestLap case final LapTime lap)
          Text(
            // Hundredths, as on the stopwatch: three decimals of a lap time
            // read as noise in a list being scanned, and the thousandth is
            // there on the summary for anyone who wants it.
            lap.shortLabel,
            // Green, as the spec's "faster" green: in a list of sessions this
            // number is the one to beat rather than a delta against one, the
            // same reading the summary's lap list gives its fastest row.
            style: AppTypography.numeric(size: 19, color: palette.success),
          ),
        if (lapCount case final int laps)
          Padding(
            padding: EdgeInsets.only(top: bestLap == null ? 0 : AppSpacing.xxs),
            child: Text(
              context.strings.sessionsLapCount(laps),
              style: context.typography.labelMedium?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ),
      ],
    );
  }
}

/// The right-hand edge: the score, and the affordance under it.
///
/// Narrow by design — a column rather than a row, so the only width it takes
/// is the wider of a score chip and a chevron, and everything else goes to
/// the name.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.listing});

  final SessionListing listing;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        _Status(listing: listing),
        const SizedBox(height: AppSpacing.sm),
        Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: context.palette.inkFaint,
        ),
      ],
    );
  }
}

/// A score, or why there isn't one.
///
/// **Three states, not two.** A missing score used to mean one thing — the
/// summary hadn't arrived — so every session without one read as "scoring".
/// It no longer does: Perseus withholds the overall score on a fully computed
/// summary whenever its confidence falls under the floor, because two laps of
/// 3 Hz GPS cannot support a headline verdict. Telling that driver to check
/// back is a promise nothing will ever keep, so the analysed-but-unscored case
/// says so and leaves the explanation to the summary screen, which has the
/// reason and the room to give it.
class _Status extends StatelessWidget {
  const _Status({required this.listing});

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

      // A drive with no laps has no overall score and never will — the scorer
      // has no pace, consistency or improvement to weigh. The row already
      // leads with the discipline, so a slot saying "not scored" would only
      // restate it as though something had gone wrong.
      case SyncedSessionListing() when !listing.timesLaps:
        return const SizedBox.shrink();

      case SyncedSessionListing(:final StoredSession session):
        if (session.summary?.scoreOverall case final double score) {
          return RlScoreChip(score: score);
        }
        return Text(
          // Running covers pending, processing and failed alike: the server
          // retries failures on its own, so none of the three is the driver's
          // to act on and none earns its own wording in a list being scanned.
          session.scoring == SessionScoring.unscored
              ? strings.scoreUnavailable
              : strings.sessionsScoring,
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
