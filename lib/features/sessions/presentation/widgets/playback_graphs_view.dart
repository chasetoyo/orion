import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scroll_cue.dart';
import '../../application/playback_channel.dart';
import 'playback_lanes.dart';

/// A lap's graphs: one of them standing around the track, and up to three
/// stacked under it, scrolling past the playhead as the lap plays.
class PlaybackGraphsView extends StatelessWidget {
  const PlaybackGraphsView({
    required this.title,
    required this.whole,
    required this.onWhole,
    required this.wall,
    required this.presets,
    required this.lanes,
    required this.laneCount,
    this.splits,
    super.key,
  });

  /// What the wall shows.
  final String title;

  /// Whether the graphs fit the whole lap, or follow the car.
  final bool whole;
  final ValueChanged<bool> onWhole;

  /// Null on a lap that went nowhere.
  final Widget? wall;
  final Widget presets;
  final PlaybackLanes lanes;
  final int laneCount;

  /// Both laps segment by segment, under the graphs.
  final Widget? splits;

  static const double _header = 44;
  static const double _leastWall = 150;
  static const double _mostWall = 270;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final Widget? wall = this.wall;
    final Widget? splits = this.splits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: SizedBox(
            height: _header,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.titleLarge,
                  ),
                ),
                RlPressable(
                  onPressed: () => onWhole(!whole),
                  highlightRadius: AppRadii.sm,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.md,
                    ),
                    child: Text(
                      whole
                          ? strings.playbackFollowCar
                          : strings.playbackWholeLap,
                      style: context.typography.labelLarge?.copyWith(
                        color: context.palette.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          // Measured out here: inside the scroll there is no telling how much
          // room there is to fit into.
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints panel) {
              final double least = PlaybackLanes.minHeight(context, laneCount);
              final double room =
                  panel.maxHeight - PlaybackPresetBar.height - AppSpacing.sm;
              final double wallHeight = wall == null
                  ? 0
                  : math
                        .min(room * 0.48, room - least)
                        .clamp(_leastWall, _mostWall);
              return RlScrollCue(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (wall != null) SizedBox(height: wallHeight, child: wall),
                    presets,
                    if (laneCount > 0)
                      AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppDurations.quick,
                        child: ConstrainedBox(
                          key: lanes.key,
                          constraints: BoxConstraints(
                            // Never less than they need, so the lanes do not
                            // scroll inside a page that does.
                            maxHeight: math.max(least, room - wallHeight),
                          ),
                          child: lanes,
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.gutter),
                        child: Text(
                          strings.playbackGraphsPickEmpty,
                          style: context.typography.bodyMedium,
                        ),
                      ),
                    if (splits != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gutter,
                        ),
                        child: splits,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The lap's graph presets in a row, ending on the driver's own.
///
/// Words over a rule rather than another pill: the pill above already means
/// "a different view", and these only change what this one plots.
class PlaybackPresetBar extends StatelessWidget {
  const PlaybackPresetBar({
    required this.presets,
    required this.selected,
    required this.onPreset,
    required this.onCustom,
    super.key,
  });

  static const double height = 44;

  final List<PlaybackPreset> presets;

  /// Null while the driver's own graphs are up.
  final PlaybackPreset? selected;
  final ValueChanged<PlaybackPreset> onPreset;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Semantics(
      container: true,
      label: strings.playbackPresets,
      child: Container(
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.palette.hairline)),
        ),
        child: Row(
          children: <Widget>[
            for (final PlaybackPreset preset in presets)
              Expanded(
                child: _PresetTab(
                  label: switch (preset.id) {
                    PlaybackPreset.drivingId => strings.playbackPresetDriving,
                    PlaybackPreset.turnsId => strings.playbackPresetTurns,
                    _ => strings.playbackPresetEngine,
                  },
                  selected: preset == selected,
                  onTap: () => onPreset(preset),
                ),
              ),
            Expanded(
              child: _PresetTab(
                label: strings.playbackGraphsCustom,
                selected: selected == null,
                onTap: onCustom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetTab extends StatelessWidget {
  const _PresetTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      selected: selected,
      child: RlPressable(
        onPressed: onTap,
        highlightRadius: AppRadii.sm,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: palette.accent.withValues(alpha: selected ? 1 : 0),
              ),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: context.typography.labelLarge?.copyWith(
                color: selected ? palette.ink : palette.inkMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
