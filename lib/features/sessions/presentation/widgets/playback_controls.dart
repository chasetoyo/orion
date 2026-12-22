import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_map.dart';

/// Playback rates a driver can cycle through. Real time comes first because
/// replay is read against the clock; the rest are for skimming.
const List<double> playbackSpeeds = <double>[1, 2, 5, 10];

/// The rate after [speed], wrapping back to real time.
double nextPlaybackSpeed(double speed) {
  final int i = playbackSpeeds.indexOf(speed);
  return playbackSpeeds[(i + 1) % playbackSpeeds.length];
}

/// Points [controller] at a new rate without moving the playhead. A running
/// replay keeps running at the new rate.
void setPlaybackRate(
  AnimationController controller,
  Duration realTime,
  double speed,
) {
  controller.duration = Duration(
    microseconds: (realTime.inMicroseconds / speed).round(),
  );
  if (controller.isAnimating) controller.forward();
}

/// Speed and map toggles that sit under a replay's transport.
class PlaybackOptions extends StatelessWidget {
  const PlaybackOptions({
    required this.speed,
    required this.onMap,
    required this.onSpeedChanged,
    required this.onMapChanged,
    super.key,
  });

  final double speed;
  final bool onMap;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<bool> onMapChanged;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Wrap(
      spacing: AppSpacing.sm,
      children: <Widget>[
        Semantics(
          label: strings.playbackSpeedLabel,
          child: RlChip(
            label: strings.playbackSpeed(_format(speed)),
            selected: speed != playbackSpeeds.first,
            onTap: () => onSpeedChanged(nextPlaybackSpeed(speed)),
          ),
        ),
        RlChip(
          label: strings.playbackMapToggle,
          icon: Icons.map_outlined,
          selected: onMap,
          onTap: () => onMapChanged(!onMap),
        ),
      ],
    );
  }

  static String _format(double speed) => speed == speed.roundToDouble()
      ? speed.toInt().toString()
      : speed.toString();
}

/// A route drawn over real map tiles. [painterFor] gets the route already in
/// screen space, so the same painter that draws the outline draws it here.
class PlaybackGroundMap extends ConsumerWidget {
  const PlaybackGroundMap({
    required this.positions,
    required this.painterFor,
    this.controlsInset = EdgeInsets.zero,
    super.key,
  });

  /// Room for anything the caller floats over the map, such as a legend.
  final EdgeInsets controlsInset;

  final List<GeoPoint> positions;
  final CustomPainter Function(List<Offset> screenPoints) painterFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);
    final GeoBounds? bounds = GeoBounds.fromPoints(positions);
    if (bounds == null) return const SizedBox.shrink();
    return RlMap(
      tiles: tiles,
      bounds: bounds,
      attribution: strings.mapAttribution,
      attributionSemanticLabel: strings.mapAttributionSemantics,
      recentreSemanticLabel: strings.playbackMapRecentre,
      controlsInset: controlsInset,
      onAttributionTap: () =>
          ref.read(linkServiceProvider).open(tiles.copyright),
      overlayBuilder: (BuildContext context, MapCamera camera) => CustomPaint(
        size: Size.infinite,
        painter: painterFor(<Offset>[
          for (final GeoPoint p in positions) camera.toScreen(p),
        ]),
      ),
    );
  }
}
