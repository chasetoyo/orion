import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_map.dart';

/// Playback rates a driver can cycle through. Real time comes first because
/// replay is read against the clock. Half speed is one tap away, since
/// reaching it through 10x would run the playhead off the corner being
/// studied; the rest are for skimming.
const List<double> playbackSpeeds = <double>[1, 0.5, 2, 5, 10];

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

/// The playback rate, cycled by tapping. Sits at the end of the transport row.
class PlaybackSpeedChip extends StatelessWidget {
  const PlaybackSpeedChip({
    required this.speed,
    required this.onChanged,
    super.key,
  });

  final double speed;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Semantics(
      label: strings.playbackSpeedLabel,
      child: RlChip(
        label: strings.playbackSpeed(_format(speed)),
        selected: speed != playbackSpeeds.first,
        onTap: () => onChanged(nextPlaybackSpeed(speed)),
      ),
    );
  }

  static String _format(double speed) => speed == speed.roundToDouble()
      ? speed.toInt().toString()
      : speed.toString();
}

/// How much of a drive the graphs show around the playhead, in seconds. Null
/// is all of it. A minute first: a whole drive at once is too dense to read.
const List<double?> playbackWindows = <double?>[60, 30, null];

/// The graphs' zoom, cycled by tapping. Nothing on a drive too short to zoom.
class PlaybackWindowChip extends StatelessWidget {
  const PlaybackWindowChip({
    required this.windowS,
    required this.totalS,
    required this.onChanged,
    super.key,
  });

  final double? windowS;
  final double totalS;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<double?> offered = <double?>[
      for (final double? w in playbackWindows)
        if (w == null || w < totalS) w,
    ];
    if (offered.length < 2) return const SizedBox.shrink();
    // A window longer than the drive already shows all of it.
    final int i = offered.contains(windowS)
        ? offered.indexOf(windowS)
        : offered.length - 1;
    final double? shown = offered[i];
    return Semantics(
      label: strings.playbackWindowLabel,
      child: RlChip(
        label: shown == null
            ? strings.playbackWindowAll
            : strings.playbackWindow(shown.toInt()),
        selected: shown != null,
        onTap: () => onChanged(offered[(i + 1) % offered.length]),
      ),
    );
  }
}

/// Swaps the drawn outline for map tiles. Floats in the map card's top
/// corner, so it reads as a property of the picture rather than of playback.
class PlaybackMapToggle extends StatelessWidget {
  const PlaybackMapToggle({
    required this.onMap,
    required this.onChanged,
    super.key,
  });

  final bool onMap;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => _MapCardToggle(
    icon: Icons.map_outlined,
    semanticLabel: context.strings.playbackMapToggle,
    on: onMap,
    onChanged: onChanged,
  );
}

/// Zooms in on the car and keeps it centred, so the line reads corner by
/// corner instead of as a dot on the whole circuit.
class PlaybackFollowToggle extends StatelessWidget {
  const PlaybackFollowToggle({
    required this.following,
    required this.onChanged,
    super.key,
  });

  final bool following;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => _MapCardToggle(
    icon: Icons.directions_car_outlined,
    semanticLabel: context.strings.playbackFollowToggle,
    on: following,
    onChanged: onChanged,
  );
}

class _MapCardToggle extends StatelessWidget {
  const _MapCardToggle({
    required this.icon,
    required this.semanticLabel,
    required this.on,
    required this.onChanged,
  });

  final IconData icon;
  final String semanticLabel;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      toggled: on,
      child: RlIconButton(
        icon: Icon(icon, color: on ? palette.accent : palette.ink),
        semanticLabel: semanticLabel,
        onPressed: () => onChanged(!on),
      ),
    );
  }
}

/// Fills the viewport so the map pans without fighting a page scroll.
/// Below [minHeight] (a short phone at a large text size) the same layout
/// scrolls instead, so nothing overflows.
class PlaybackViewport extends StatelessWidget {
  const PlaybackViewport({required this.builder, super.key});

  static const double minHeight = 480;

  /// Gets the height the layout has to fill.
  final Widget Function(BuildContext context, double height) builder;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          if (constraints.maxHeight >= minHeight) {
            return builder(context, constraints.maxHeight);
          }
          return SingleChildScrollView(
            child: SizedBox(
              height: minHeight,
              child: builder(context, minHeight),
            ),
          );
        },
      ),
    );
  }
}

/// A route that pans and pinches, over real map tiles or, with [showTiles]
/// off, on its own. [painterFor] gets the route already in screen space.
class PlaybackGroundMap extends ConsumerWidget {
  const PlaybackGroundMap({
    required this.positions,
    required this.painterFor,
    this.controlsInset = EdgeInsets.zero,
    this.showTiles = true,
    this.follow,
    this.onFollowReleased,
    super.key,
  });

  final bool showTiles;

  /// See [RlMap.follow].
  final GeoPoint? follow;
  final VoidCallback? onFollowReleased;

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
      showTiles: showTiles,
      follow: follow,
      onFollowReleased: onFollowReleased,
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
