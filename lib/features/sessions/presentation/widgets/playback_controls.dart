import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/links/link_providers.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../services/maps/map_tile_source.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_map.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_scrubber.dart';
import '../../../../widgets/rl_segmented.dart';
import '../../../lap_timer/presentation/widgets/road_map.dart';
import '../../application/playback_view_controller.dart';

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
      child: _TransportChip(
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

/// The three ways to watch a replay. [routeLabel] names the one in the middle:
/// a lap's line, or the map a drive was on.
class PlaybackTabs extends StatelessWidget {
  const PlaybackTabs({
    required this.selected,
    required this.routeLabel,
    required this.onSelected,
    super.key,
  });

  final PlaybackTab selected;
  final String routeLabel;
  final ValueChanged<PlaybackTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.sm,
      ),
      child: RlSegmented(
        semanticLabel: strings.playbackViewLabel,
        segments: <RlSegment>[
          RlSegment(label: strings.playbackViewDrive),
          RlSegment(label: routeLabel),
          RlSegment(label: strings.playbackViewGraphs),
        ],
        selectedIndex: selected.index,
        onSelected: (int i) => onSelected(PlaybackTab.values[i]),
      ),
    );
  }
}

/// Play, the timeline and the speed, along the foot of a replay.
class PlaybackTransport extends StatelessWidget {
  const PlaybackTransport({
    required this.playing,
    required this.onToggle,
    required this.progress,
    required this.onScrubStart,
    required this.onScrub,
    required this.onScrubEnd,
    required this.timelineLabel,
    required this.speed,
    required this.onSpeed,
    super.key,
  });

  final bool playing;
  final VoidCallback onToggle;
  final double progress;
  final VoidCallback onScrubStart;
  final ValueChanged<double> onScrub;
  final VoidCallback onScrubEnd;
  final String timelineLabel;
  final double speed;
  final ValueChanged<double> onSpeed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.gutter,
      vertical: AppSpacing.sm,
    ),
    child: Row(
      children: <Widget>[
        RlIconButton(
          icon: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: context.palette.ink,
          ),
          semanticLabel: playing
              ? context.strings.lapPlaybackPause
              : context.strings.lapPlaybackPlay,
          onPressed: onToggle,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: RlScrubber(
            progress: progress,
            onScrubStart: onScrubStart,
            onScrub: onScrub,
            onScrubEnd: onScrubEnd,
            semanticLabel: timelineLabel,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        PlaybackSpeedChip(speed: speed, onChanged: onSpeed),
      ],
    ),
  );
}

/// A chip of one size whatever it says, so cycling it never moves the
/// scrubber it shares a row with.
class _TransportChip extends StatelessWidget {
  const _TransportChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const double _width = 46;
  static const double _height = 40;

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onTap,
      scale: 0.95,
      semanticLabel: label,
      child: Container(
        width: _width,
        height: _height,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: 0.10)
              : palette.surfaceRaised,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: context.typography.labelMedium?.copyWith(
              color: selected ? palette.accent : palette.inkMuted,
            ),
          ),
        ),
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
    this.followId,
    this.underlayFor,
    this.labelsFor,
    this.followZoom = RlMap.defaultFollowZoom,
    this.bounds,
    this.onTap,
    this.roads = false,
    this.interactive = true,
    super.key,
  });

  final bool showTiles;

  /// False on a page that scrolls, which a drag on the map would fight.
  final bool interactive;

  /// The free drive map's roads, instead of what a lap is replayed over.
  final bool roads;

  /// See [RlMap.follow].
  final GeoPoint? follow;
  final VoidCallback? onFollowReleased;

  /// See [RlMap.followId].
  final Object? followId;

  /// Room for anything the caller floats over the map, such as a legend.
  final EdgeInsets controlsInset;

  final List<GeoPoint> positions;
  final CustomPainter Function(List<Offset> screenPoints) painterFor;

  /// What the map frames, when it should not follow [positions]: stepping from
  /// lap to lap would otherwise re-frame the map each time.
  final GeoBounds? bounds;

  /// A tap, and where the route was on screen at the time.
  final void Function(Offset at, List<Offset> screenPoints)? onTap;

  /// Drawn beneath the route, placed by the same camera.
  final CustomPainter? Function(MapCamera camera)? underlayFor;

  /// Drawn over the route, by the same camera.
  final CustomPainter? Function(MapCamera camera)? labelsFor;

  /// See [RlMap.followZoom].
  final double followZoom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(
      roads
          ? roadMapTileSourceProvider(context.palette.brightness)
          : replayTileSourceProvider,
    );
    void open(Uri link) => ref.read(linkServiceProvider).open(link);
    final ({String attribution, List<RlMapCredit> others})? roadCredits = roads
        ? roadMapCredits(strings, open)
        : null;
    final GeoBounds? bounds = this.bounds ?? GeoBounds.fromPoints(positions);
    if (bounds == null) return const SizedBox.shrink();
    return RlMap(
      tiles: tiles,
      bounds: bounds,
      ground: roads ? const RoadMapGround() : null,
      attribution:
          roadCredits?.attribution ??
          (tiles.isImagery
              ? strings.mapboxAttribution
              : strings.mapAttribution),
      attributionSemanticLabel:
          roadCredits?.attribution ??
          (tiles.isImagery
              ? strings.mapboxAttributionSemantics
              : strings.mapAttributionSemantics),
      // Every one of these, and the logo, is a condition of the imagery.
      logo: tiles.isImagery
          ? Image.asset(
              'assets/mapbox_logo.png',
              width: 88,
              height: 23,
              semanticLabel: strings.mapboxLogo,
            )
          : null,
      stackCredits: roads,
      interactive: interactive,
      extraCredits: <RlMapCredit>[
        ...?roadCredits?.others,
        if (tiles.isImagery)
          for (final (String label, String url) in <(String, String)>[
            (strings.mapCreditOsm, 'https://www.openstreetmap.org/copyright'),
            (strings.mapCreditMaxar, 'https://www.maxar.com/'),
            (strings.mapCreditImprove, 'https://apps.mapbox.com/feedback/'),
          ])
            (label: label, onTap: () => open(Uri.parse(url))),
      ],
      recentreSemanticLabel: strings.playbackMapRecentre,
      controlsInset: controlsInset,
      showTiles: showTiles,
      follow: follow,
      onFollowReleased: onFollowReleased,
      followId: followId,
      followZoom: followZoom,
      onAttributionTap: () => open(tiles.copyright),
      overlayBuilder: (BuildContext context, MapCamera camera) {
        final List<Offset> points = <Offset>[
          for (final GeoPoint p in positions) camera.toScreen(p),
        ];
        final Widget line = CustomPaint(
          size: Size.infinite,
          // The base painter goes under the foreground one.
          painter: underlayFor?.call(camera),
          foregroundPainter: painterFor(points),
        );
        final CustomPainter? labels = labelsFor?.call(camera);
        final Widget route = labels == null
            ? line
            : CustomPaint(foregroundPainter: labels, child: line);
        final void Function(Offset, List<Offset>)? onTap = this.onTap;
        // Taps only: drags and pinches still reach the map.
        return onTap == null
            ? route
            : GestureDetector(
                behavior: HitTestBehavior.translucent,
                excludeFromSemantics: true,
                onTapUp: (TapUpDetails d) => onTap(d.localPosition, points),
                child: route,
              );
      },
    );
  }
}
