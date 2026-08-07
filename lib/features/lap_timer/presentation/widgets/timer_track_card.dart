import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../settings/application/units_controller.dart';
import '../../../tracks/application/track_editor_target.dart';
import '../../../tracks/presentation/track_detail_screen.dart';
import '../../../tracks/presentation/track_editor_screen.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/nearest_track.dart';
import '../../application/selected_track_controller.dart';

/// The track the timer is pointed at.
///
/// Tapping opens this track's layouts, on the layout screen the Tracks tab
/// uses — not a sheet of its own. A driver at a circuit is nearly always
/// changing which way round they are going, and that decision wants the map
/// and the length beside it rather than a list of names in a drawer. Changing
/// *circuit* is a different job and is done from the Tracks tab, which the
/// caption under this card says.
class TimerTrackCard extends ConsumerWidget {
  const TimerTrackCard({required this.timerTrack, super.key});

  final TimerTrack timerTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final SelectedTrack track = timerTrack.track;
    final Distance? length = track.config.length;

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
          border: Border.all(color: palette.hairline),
        ),
        child: Row(
          children: <Widget>[
            TrackLayoutMark(config: track.config, size: 48),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          track.track.name,
                          style: context.typography.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (timerTrack.isSuggestion) ...<Widget>[
                        const SizedBox(width: AppSpacing.sm),
                        RlChip.static(label: strings.timerTrackSuggested),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    <String>[
                      track.config.name,
                      if (length != null) length.lengthLabel(units, strings),
                    ].join(' · '),
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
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

/// Offers to draw the place the driver is actually standing in.
///
/// The catalog is 295 seeded circuits and every one of them is American, so a
/// driver at an airfield sprint, a car park autocross or anywhere outside the
/// United States is at a venue Orion has never heard of. Timing their laps
/// against a circuit two hundred miles away is the one outcome worse than
/// having no track at all, and this is the moment to say so — before the
/// session, not after it.
class TrackCreateNudge extends ConsumerWidget {
  const TrackCreateNudge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    return _Nudge(
      icon: Icons.add_location_alt_outlined,
      label: strings.timerTrackNotAtTrack,
      action: strings.timerTrackDraw,
      onAction: () => createTrackForTimer(context, ref),
    );
  }
}

/// Draw a track, then time laps on it — one gesture, not two.
///
/// The editor pops itself back to the timer, so leaving the layout list out of
/// the way is the whole trick: the driver ends up on the screen they started
/// from, pointed at what they just drew. Anything in between is a list with one
/// row in it, asking a question whose answer is already known.
Future<void> createTrackForTimer(BuildContext context, WidgetRef ref) async {
  final String? created = await Navigator.of(
    context,
  ).push<String?>(TrackEditorScreen.route(const NewTrack()));
  if (created == null) return;
  await ref.read(selectedTrackConfigIdProvider.notifier).selectTrack(created);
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
