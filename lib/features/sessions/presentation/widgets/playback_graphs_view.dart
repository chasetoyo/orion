import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_scroll_cue.dart';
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
    required this.lanes,
    required this.laneCount,
    this.splits,
    this.mapLeads = false,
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

  final PlaybackLanes lanes;
  final int laneCount;

  /// Both laps segment by segment, under the graphs.
  final Widget? splits;

  /// Gives the map about half the screen and holds it still over the graphs, so
  /// that it can be dragged. Otherwise it is a strip that scrolls with them.
  final bool mapLeads;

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
        final double room = panel.maxHeight - _PlaceRow.height;
        final double mapHeight = map == null
            ? 0
            : mapLeads
            ? math.max(
                _leastMap,
                math.min(MediaQuery.sizeOf(context).height / 2, room - least),
              )
            : math.min(room * 0.33, room - least).clamp(_leastMap, _mostMap);
        final List<Widget> top = <Widget>[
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
        ];
        final List<Widget> graphs = <Widget>[
          if (laneCount > 0)
            ConstrainedBox(
              constraints: BoxConstraints(
                // Never less than they need, so the lanes do not
                // scroll inside a page that does.
                maxHeight: math.max(least, room - mapHeight),
              ),
              child: lanes,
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
        ];
        if (mapLeads) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ...top,
              Expanded(
                child: RlScrollCue(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: graphs,
                  ),
                ),
              ),
            ],
          );
        }
        return RlScrollCue(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[...top, ...graphs],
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
