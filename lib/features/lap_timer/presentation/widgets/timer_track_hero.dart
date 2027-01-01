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
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../settings/application/units_controller.dart';
import '../../../tracks/presentation/track_detail_screen.dart';
import '../../../tracks/presentation/widgets/layout_picker.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/nearest_track.dart';
import '../../application/personal_best.dart';
import '../../application/selected_track_controller.dart';

/// The track the timer is pointed at, as large as the screen lets it be.
///
/// Tapping opens this track's layouts, on the layout screen the Tracks tab
/// uses — not a sheet of its own. A driver at a circuit is nearly always
/// changing which way round they are going, and that decision wants the map
/// and the length beside it rather than a list of names in a drawer. Changing
/// *circuit* is a different job and is done from the Tracks tab.
///
/// Under it is the best lap the driver has done here, which is the number they
/// came to beat. A layout with no history leaves it out rather than reading
/// "—".
class TimerTrackHero extends ConsumerWidget {
  const TimerTrackHero({
    required this.timerTrack,
    required this.outlineHeight,
    super.key,
  });

  final TimerTrack timerTrack;

  /// Null fills whatever height is left.
  final double? outlineHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final SelectedTrack track = timerTrack.track;
    final LapTime? bestLap = ref
        .watch(bestSessionOnConfigProvider(track.config.id))
        ?.summary
        ?.bestLap;

    final Widget outline = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          TrackLayoutMark(
            config: track.config,
            size: constraints.maxWidth,
            height: constraints.maxHeight,
            strokeWidth: 5,
            padding: AppSpacing.md,
            color: palette.accent,
            dot: palette.ink,
            dotRing: palette.canvas,
          ),
    );

    return RlPressable(
      onPressed: () => Navigator.of(
        context,
      ).push(TrackDetailScreen.route(track.track.id, fromTimer: true)),
      scale: 0.98,
      // The press shade is clipped to rounded corners, and there is no card here
      // to round: it cut into the type along the left edge.
      darkenOnPress: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (outlineHeight case final double height)
            SizedBox(height: height, child: outline)
          else
            Expanded(child: outline),
          const SizedBox(height: AppSpacing.md),
          _Identity(timerTrack: timerTrack),
          if (bestLap != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      bestLap.label,
                      style: AppTypography.numeric(
                        size: 56,
                        color: palette.ink,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    strings.timerTrackBestLap,
                    style: context.typography.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The circuit, the layout, and the way to the others.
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                track.track.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.typography.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                <String>[
                  track.config.name,
                  if (length != null) length.lengthLabel(units, strings),
                  if (timerTrack.isSuggestion) strings.timerTrackSuggested,
                ].join(' · '),
                style: context.typography.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RlGlyph(RlGlyphs.chevronRight, size: 20, color: palette.inkMuted),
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
      onAction: () async {
        final SelectedTrackController selected = ref.read(
          selectedTrackConfigIdProvider.notifier,
        );
        final String? layout = await pickTimedLayout(
          context,
          nearby.track,
          fallback: config,
        );
        if (layout != null) await selected.select(layout);
      },
    );
  }
}

/// Which layout of [track] to time, asked only where there is a choice.
///
/// GPS can say which circuit this is and not which way round it is being run.
/// Guessing puts a whole session on the wrong start line.
Future<String?> pickTimedLayout(
  BuildContext context,
  StoredTrack track, {
  required StoredTrackConfig fallback,
}) async {
  final List<StoredTrackConfig> timed = <StoredTrackConfig>[
    for (final StoredTrackConfig config in track.configs)
      if (SelectedTrack(track: track, config: config).canTimeLaps) config,
  ];
  if (timed.length < 2) return fallback.id;
  return showLayoutPicker(
    context,
    title: context.strings.timerLayoutPickerTitle,
    layouts: timed,
  );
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
