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
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../settings/application/units_controller.dart';
import '../../../shell/shell_tab.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/nearest_track.dart';
import '../../application/selected_track_controller.dart';

/// The track the timer is pointed at.
///
/// Tapping opens this track's layouts rather than the whole catalogue: a
/// driver at a circuit is nearly always changing which way round they are
/// going, not which circuit they are at. Changing the circuit is one row
/// further down the same sheet.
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
          showTrackLayoutSheet(context: context, ref: ref, track: track.track),
      scale: 0.99,
      highlight: palette.ink.withValues(alpha: 0.04),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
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
    final AppPalette palette = context.palette;
    final StoredTrackConfig? config = nearby.track.defaultConfig;
    if (config == null) return const SizedBox.shrink();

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
          Icon(Icons.place_outlined, size: 16, color: palette.accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              strings.timerTrackNearbyTitle(nearby.track.name),
              style: context.typography.bodySmall?.copyWith(
                color: palette.accent,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          RlPressable(
            onPressed: () => ref
                .read(selectedTrackConfigIdProvider.notifier)
                .select(config.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Text(
                strings.timerTrackSwitch,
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

/// This track's layouts, plus a way out to the catalogue.
Future<void> showTrackLayoutSheet({
  required BuildContext context,
  required WidgetRef ref,
  required StoredTrack track,
}) {
  final AppStrings strings = context.strings;

  // Read once, outside the builder: `ref.watch` only belongs in a build
  // method, and the sheet is short-lived — it closes as soon as a layout is
  // picked, so it never needs to react to the selection changing under it.
  final String? selectedId = ref.read(selectedTrackConfigIdProvider);

  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => RlSheet(
      title: strings.timerTrackSheetTitle,
      children: <Widget>[
        for (final StoredTrackConfig config in track.configs)
          RlListRow(
            label: config.name,
            subtitle: _hasStartLine(config)
                ? null
                : strings.lapTimerNoStartLine,
            trailing: selectedId == config.id
                ? Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: sheetContext.palette.accent,
                  )
                : null,
            onTap: () {
              ref
                  .read(selectedTrackConfigIdProvider.notifier)
                  .select(config.id);
              Navigator.of(sheetContext).pop();
            },
          ),
        Divider(color: sheetContext.palette.hairline),
        RlListRow(
          label: strings.timerTrackOtherTrack,
          icon: Icons.swap_horiz_rounded,
          onTap: () {
            Navigator.of(sheetContext).pop();
            ref.read(shellTabProvider.notifier).select(ShellTab.tracks);
          },
        ),
      ],
    ),
  );
}

bool _hasStartLine(StoredTrackConfig config) =>
    (config.startLine ?? config.finishLine) != null;
