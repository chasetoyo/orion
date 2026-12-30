import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scroll_cue.dart';
import '../../application/playback_channel.dart';
import 'playback_controls.dart';
import 'playback_lanes.dart';
import 'turn_panel.dart';

/// A lap's graphs under the lap they were driven on: all of it at once, or
/// zoomed in and running past with the car.
class PlaybackGraphsView extends StatelessWidget {
  const PlaybackGraphsView({
    required this.map,
    required this.legend,
    required this.place,
    required this.costMs,
    required this.following,
    required this.onFollowing,
    required this.presets,
    required this.lanes,
    required this.laneCount,
    this.splits,
    super.key,
  });

  /// Null on a lap that went nowhere.
  final Widget? map;
  final Widget legend;

  /// Where the car is, in words. Null on a layout without turns.
  final String? place;

  /// What that place cost against the compared lap.
  final double? costMs;

  /// Zoomed in on the car.
  final bool following;
  final ValueChanged<bool> onFollowing;

  final Widget presets;
  final PlaybackLanes lanes;
  final int laneCount;

  /// Both laps segment by segment, under the graphs.
  final Widget? splits;

  static const double _leastMap = 130;
  static const double _mostMap = 230;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final Widget? map = this.map;
    final Widget? splits = this.splits;
    // Measured out here: inside the scroll there is no telling how much room
    // there is to fit into.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints panel) {
        final double least = PlaybackLanes.minHeight(
          context,
          laneCount,
          guided: true,
        );
        final double room =
            panel.maxHeight - PlaybackPresetBar.height - _PlaceRow.height;
        final double mapHeight = map == null
            ? 0
            : math.min(room * 0.33, room - least).clamp(_leastMap, _mostMap);
        return RlScrollCue(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (map != null)
                SizedBox(
                  height: mapHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      map,
                      Positioned(
                        top: AppSpacing.sm,
                        right: AppSpacing.md,
                        child: PlaybackFollowToggle(
                          following: following,
                          onChanged: onFollowing,
                        ),
                      ),
                    ],
                  ),
                ),
              _PlaceRow(place: place, costMs: costMs, legend: legend),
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
                      maxHeight: math.max(least, room - mapHeight),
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
    );
  }
}

/// Where the car is and what it cost there, across from the map's colours.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.costMs,
    required this.legend,
  });

  static const double height = 36;

  final String? place;
  final double? costMs;
  final Widget legend;

  @override
  Widget build(BuildContext context) {
    final double? costMs = this.costMs;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        child: Row(
          children: <Widget>[
            if (place case final String place)
              Text(place, style: context.typography.titleMedium),
            if (costMs != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Text(
                turnCostLabel(context.strings, costMs),
                style: AppTypography.numericIn(
                  context,
                  size: 14,
                  color: deltaInk(context.palette, costMs),
                ),
              ),
            ],
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: legend),
              ),
            ),
          ],
        ),
      ),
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
