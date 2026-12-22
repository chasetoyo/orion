import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../services/location/location_providers.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../settings/application/units_controller.dart';
import '../../../tracks/presentation/track_detail_screen.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/nearest_track.dart';
import '../../application/personal_best.dart';
import '../../application/selected_track_controller.dart';

/// The track the timer is pointed at.
///
/// Tapping opens this track's layouts, on the layout screen the Tracks tab
/// uses — not a sheet of its own. A driver at a circuit is nearly always
/// changing which way round they are going, and that decision wants the map
/// and the length beside it rather than a list of names in a drawer. Changing
/// *circuit* is a different job and is done from the Tracks tab, which the
/// caption under this card says.
///
/// It also carries what the driver has already done here: the best session on
/// this layout, as its score and its fastest lap. That is the number they came
/// to beat, and it belongs on the card naming the place rather than a tap away
/// in the session list. A layout with no history keeps the card it always had
/// — an empty row reading "—" is a worse answer than no row.
class TimerTrackCard extends ConsumerWidget {
  const TimerTrackCard({required this.timerTrack, super.key});

  final TimerTrack timerTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final SelectedTrack track = timerTrack.track;

    final StoredSession? best = ref.watch(
      bestSessionOnConfigProvider(track.config.id),
    );

    return RlPressable(
      onPressed: () =>
          Navigator.of(context).push(TrackDetailScreen.route(track.track.id)),
      scale: 0.99,
      highlight: palette.ink.withValues(alpha: 0.04),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _Identity(timerTrack: timerTrack),
            if (best != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Divider(height: 1, thickness: 1, color: palette.hairline),
              const SizedBox(height: AppSpacing.md),
              _BestSession(session: best),
            ],
          ],
        ),
      ),
    );
  }
}

/// The track this card names: its layout mark, its circuit and its layout.
class _Identity extends ConsumerWidget {
  const _Identity({required this.timerTrack});

  final TimerTrack timerTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final SelectedTrack track = timerTrack.track;
    final Distance? length = track.config.length;

    return Row(
      children: <Widget>[
        TrackLayoutMark(
          config: track.config,
          size: 96,
          height: 84,
          strokeWidth: 2.6,
          padding: AppSpacing.sm,
          color: palette.accent,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(track.track.name, style: context.typography.titleMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                <String>[
                  track.config.name,
                  if (length != null) length.lengthLabel(units, strings),
                ].join(' · '),
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              if (timerTrack.isSuggestion) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.near_me_outlined,
                      size: 12,
                      color: palette.inkMuted,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        strings.timerTrackSuggested,
                        style: context.typography.labelSmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
      ],
    );
  }
}

/// The drive to beat on this layout: its fastest lap, and how that session was
/// scored.
///
/// The score is the one from *that* session rather than the best ever posted
/// here, so the row describes a single afternoon. Either number can be missing
/// — Perseus computes summaries asynchronously and fills them in field by
/// field — and each one simply leaves rather than standing in as a dash.
class _BestSession extends StatelessWidget {
  const _BestSession({required this.session});

  final StoredSession session;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final LapTime? bestLap = session.summary?.bestLap;

    return Row(
      children: <Widget>[
        Icon(Icons.emoji_events_outlined, size: 15, color: palette.inkFaint),
        const SizedBox(width: AppSpacing.sm),
        Text(
          strings.timerTrackBestLap,
          style: context.typography.labelSmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (bestLap != null)
          Text(
            bestLap.label,
            style: AppTypography.numeric(size: 16, color: palette.ink),
          ),
        const Spacer(),
        if (session.summary?.scoreOverall case final double score)
          RlScoreChip(score: score),
      ],
    );
  }
}

/// Where the other circuits are, said once and quietly.
///
/// The card above it leads to layouts, which is the change a driver at a track
/// actually makes. Without this line there is nothing on the screen to say that
/// changing circuit is possible at all.
class TimerTrackHint extends StatelessWidget {
  const TimerTrackHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        left: AppSpacing.xs,
        right: AppSpacing.xs,
      ),
      child: Text(
        context.strings.timerTrackPickAnother,
        style: context.typography.labelSmall?.copyWith(
          color: context.palette.inkFaint,
        ),
      ),
    );
  }
}

/// Hands the timer back to the nearest track after a driver picked one.
///
/// Sits under the card rather than in it, so it reads as a way out of the
/// choice instead of part of the track's identity.
class TimerUseNearestLink extends ConsumerStatefulWidget {
  const TimerUseNearestLink({super.key});

  @override
  ConsumerState<TimerUseNearestLink> createState() =>
      _TimerUseNearestLinkState();
}

class _TimerUseNearestLinkState extends ConsumerState<TimerUseNearestLink> {
  bool _looking = false;
  bool _failed = false;

  /// Lets go of the picked track only once there is a nearest one to take its
  /// place. Without a position there is none, and the driver would lose the
  /// track they had.
  Future<void> _useNearest() async {
    setState(() {
      _looking = true;
      _failed = false;
    });
    if (ref.read(currentPositionProvider).valueOrNull == null) {
      ref.invalidate(currentPositionProvider);
    }
    await ref.read(currentPositionProvider.future);
    if (!mounted) return;

    final bool found =
        ref.read(closestTrackProvider)?.track.defaultConfig != null;
    setState(() {
      _looking = false;
      _failed = !found;
    });
    if (found) await ref.read(selectedTrackConfigIdProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlButton(
          label: context.strings.timerTrackUseNearest,
          icon: Icons.near_me_outlined,
          variant: RlButtonVariant.ghost,
          size: RlButtonSize.compact,
          expand: false,
          isBusy: _looking,
          onPressed: _useNearest,
        ),
        if (_failed) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          RlNotice(message: context.strings.timerTrackNoLocation),
        ],
      ],
    );
  }
}

/// Offers a nearer circuit than the one selected.
///
/// An offer, never an act. A phone that drives past a track must not rewrite
/// what the driver chose last weekend.
class TrackSwitchNudge extends ConsumerWidget {
  const TrackSwitchNudge({required this.nearby, super.key});

  final NearbyTrack nearby;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final StoredTrackConfig? config = nearby.track.defaultConfig;
    if (config == null) return const SizedBox.shrink();

    return _Nudge(
      icon: Icons.place_outlined,
      label: strings.timerTrackNearbyTitle(nearby.track.name),
      action: strings.timerTrackSwitch,
      onAction: () =>
          ref.read(selectedTrackConfigIdProvider.notifier).select(config.id),
    );
  }
}

/// One accent-tinted line with one thing to do about it.
class _Nudge extends StatelessWidget {
  const _Nudge({
    required this.icon,
    required this.label,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String label;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.08),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: palette.accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: context.typography.bodySmall?.copyWith(
                color: palette.accent,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          RlPressable(
            onPressed: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Text(
                action,
                style: context.typography.labelSmall?.copyWith(
                  color: palette.accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
