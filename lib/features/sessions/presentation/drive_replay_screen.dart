import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_line.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/lap_turns.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/playback_view_controller.dart';
import '../application/retry_saved_session.dart';
import '../application/sessions_providers.dart';
import 'widgets/drive_route_mark.dart';
import 'widgets/lane_guide.dart';
import 'widgets/lap_shape_view.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/playback_controls.dart';
import 'widgets/playback_drive_view.dart';
import 'widgets/playback_graphs_view.dart';
import 'widgets/playback_lanes.dart';
import 'widgets/playback_line_view.dart';
import 'widgets/session_title.dart';

/// A whole lap-less drive played back, in the lap playback's three views: the
/// road from behind the car, the map, and the graphs.
///
/// A drive never crossed a line, so there is no lap to switch, no turn numbers
/// and nothing to compare with. The time of day and the distance driven stand
/// where the lap time does.
class DriveReplayScreen extends ConsumerWidget {
  const DriveReplayScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'drive_replay'),
      builder: (_) => DriveReplayScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final StoredSession? session = ref
        .watch(sessionByIdProvider(sessionId))
        .valueOrNull;
    final AsyncValue<DriveReplay?> replay = ref.watch(
      driveReplayProvider(sessionId),
    );
    final DriveReplay? shown = replay.valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.freeDriveReplayTitle,
        eyebrow: session == null ? null : sessionTitle(session, strings),
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.sliders, size: 18),
            semanticLabel: strings.playbackDisplayTitle,
            onPressed: shown == null
                ? null
                : () => showPlaybackChannelSheet(
                    context: context,
                    available: shown.available,
                    hasPace: false,
                  ),
          ),
        ],
      ),
      body: switch (replay) {
        _ when shown != null => _Replay(
          // The playhead belongs to the recording it runs over.
          key: ObjectKey(shown),
          replay: shown,
          startedAt: session?.startedAt?.toLocal(),
        ),
        AsyncValue<DriveReplay?>(hasError: true, :final Object? error) =>
          RlFailureState(
            error: error,
            onRetry: () => retrySavedSession(ref, sessionId),
          ),
        AsyncData<DriveReplay?>() => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.freeDriveReplayEmptyTitle,
          message: strings.freeDriveReplayEmptyBody,
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

/// How much of the drive the graphs show zoomed in on the car.
const double _closeS = 60;

/// Further out than a lap is followed from, so the streets around it show.
const double _followZoom = 16;

class _Replay extends ConsumerStatefulWidget {
  const _Replay({required this.replay, required this.startedAt, super.key});

  final DriveReplay replay;

  /// When the drive began, so the playhead reads as a time of day. Null puts
  /// it on the drive's own clock instead.
  final DateTime? startedAt;

  @override
  ConsumerState<_Replay> createState() => _ReplayState();
}

class _ReplayState extends ConsumerState<_Replay>
    with TickerProviderStateMixin {
  double _speed = playbackSpeeds.first;

  /// The driver dragged the map off the car. Lasts for this replay only: a
  /// look around is not a change of the saved preference.
  bool _letGo = false;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    // The content, not decoration, so a phone set to remove animations still
    // plays it at its own pace.
    animationBehavior: AnimationBehavior.preserve,
    duration: _realTime,
  );

  /// How far the Graphs tab is zoomed in on the car. A drive opens zoomed in:
  /// whole, it is too dense to read.
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );

  /// The route's colours, and what they were worked out from.
  (Object, List<Color>)? _colors;

  DriveReplay get _replay => widget.replay;

  Duration get _realTime =>
      Duration(microseconds: (_replay.totalS * 1e6).round());

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    if (_controller.isAnimating) {
      _controller.stop();
    } else {
      _controller.forward(from: _controller.isCompleted ? 0 : null);
    }
    setState(() {});
  }

  void _setFollowing(bool following) {
    setState(() => _letGo = false);
    ref.read(playbackViewProvider.notifier).setFollowing(following: following);
  }

  void _zoomIn(bool close) {
    unawaited(close ? _zoom.forward() : _zoom.reverse());
    setState(() {});
  }

  void _scrubGraphs(double fraction) {
    _controller.stop();
    setState(() => _controller.value = fraction.clamp(0.0, 1.0));
  }

  /// One colour for each point of the route.
  List<Color> _routeColors(
    AppPalette palette,
    PlaybackChannel? channel,
    (double, double)? range,
  ) {
    final Object from = (palette, channel);
    if (_colors case (
      final Object held,
      final List<Color> colors,
    ) when held == from) {
      return colors;
    }
    final List<int> samples = _replay.route.samples;
    final List<DrivePhase>? phases = _replay.phases;
    final List<Color> colors;
    if (channel != null && range != null) {
      final List<double?> values = _replay.valuesOf(channel);
      colors = channelColors(palette, <double?>[
        for (final int i in samples) values[i],
      ], range);
    } else if (phases != null) {
      colors = <Color>[
        for (final int i in samples)
          phaseColor(palette, phases[i], onTiles: false),
      ];
    } else {
      colors = List<Color>.filled(samples.length, palette.accent);
    }
    _colors = (from, colors);
    return colors;
  }

  String _clock(double seconds) {
    final Duration into = Duration(milliseconds: (seconds * 1000).round());
    if (widget.startedAt case final DateTime start) {
      return DateFormatting.clockTimeSeconds(
        start.add(into),
        context.strings.localeName,
        use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
      );
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final String rest =
        '${two(into.inMinutes % 60)}:${two(into.inSeconds % 60)}';
    return into.inHours == 0 ? rest : '${into.inHours}:$rest';
  }

  String _distance(double metres, UnitSystem units) {
    final AppStrings strings = context.strings;
    final Distance distance = Distance.fromMetres(metres);
    final NumberFormat format = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 2,
    );
    return units == UnitSystem.imperial
        ? '${format.format(distance.miles)} ${strings.unitMilesShort}'
        : '${format.format(distance.kilometres)} ${strings.unitKilometresShort}';
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DriveReplay replay = _replay;
    final List<PlaybackChannel> available = replay.available;
    final UnitSystem units = ref.watch(unitsProvider);
    final PlaybackTab tab = ref.watch(playbackTabProvider);
    final bool following = ref.watch(playbackViewProvider).following && !_letGo;

    final List<PlaybackPreset> presets = <PlaybackPreset>[
      for (final PlaybackPreset preset in PlaybackPreset.all)
        if (preset.resolve(available).isNotEmpty) preset,
    ];
    final List<String> chosen = ref.watch(playbackChannelsControllerProvider);
    final List<PlaybackChannel> selected =
        !ref.watch(playbackGraphsChosenProvider) && presets.isNotEmpty
        ? presets.first.resolve(available)
        : shownChannels(chosen, available);
    replay.show(selected);
    final PlaybackChannelsController graphs = ref.read(
      playbackChannelsControllerProvider.notifier,
    );
    final Widget presetBar = PlaybackPresetBar(
      presets: presets,
      selected: presets
          .where(
            (PlaybackPreset p) =>
                setEquals(p.resolve(available).toSet(), selected.toSet()),
          )
          .firstOrNull,
      onPreset: (PlaybackPreset preset) => graphs.showPreset(preset, available),
      onCustom: () => pickPlaybackGraphs(
        context: context,
        controller: graphs,
        shown: selected,
        offered: available,
      ),
    );

    final String? mapChannelId = ref.watch(playbackMapChannelProvider);
    final PlaybackChannel? mapChannel = available
        .where((PlaybackChannel c) => c.id == mapChannelId)
        .firstOrNull;
    // Held open as the graphs are, so that a parked car's noise is not drawn
    // as if it ran from one end of the scale to the other.
    final (double, double)? mapRange = switch (mapChannel) {
      final PlaybackChannel channel => laneScale(channel, <double?>[
        replay.rangeOf(channel)?.$1,
        replay.rangeOf(channel)?.$2,
      ]),
      null => null,
    };
    final List<Color> colors = _routeColors(palette, mapChannel, mapRange);
    final Widget legend = PlaybackLegend(
      lap: null,
      other: null,
      showsPhases: mapRange == null && replay.phases != null,
      onTiles: false,
      ramp: mapChannel == null || mapRange == null
          ? null
          : channelRamp(mapChannel, mapRange, units),
    );
    final DriveLap? drive = replay.drive;
    final List<LapInk> inks = _inksAlong(replay.route, colors);
    final Map<String, (double, double)> ranges = <String, (double, double)>{
      for (final PlaybackChannel c in selected) c.id: ?replay.rangeOf(c),
    };

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_controller, _zoom]),
      builder: (BuildContext context, Widget? _) {
        final double totalS = replay.totalS;
        final double liveS = _controller.value * totalS;
        final double atM = replay.motion.metresAt(liveS);
        final String clock = _clock(liveS);
        final String driven = _distance(atM, units);

        Widget map({required bool follow, required bool interactive}) => _Map(
          replay: replay,
          colors: colors,
          atM: atM,
          follow: follow,
          interactive: interactive,
          onFollowReleased: () => setState(() => _letGo = true),
        );

        return PlaybackViewport(
          builder: (BuildContext context, double height) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PlaybackTabs(
                selected: tab,
                routeLabel: strings.playbackTabMap,
                onSelected: ref.read(playbackTabProvider.notifier).show,
              ),
              Expanded(
                child: switch (tab) {
                  PlaybackTab.drive when drive == null =>
                    const SizedBox.shrink(),
                  PlaybackTab.drive => PlaybackDriveView(
                    lap: drive!,
                    seconds: liveS,
                    phases: replay.phases,
                    turns: const <LapTurn>[],
                    turn: null,
                    gapMs: null,
                    moment: (
                      time: clock,
                      detail: driven,
                      semanticLabel: widget.startedAt == null
                          ? strings.freeDriveReplayElapsed
                          : strings.freeDriveReplayTime,
                    ),
                    units: units,
                    presets: presetBar,
                    graphs: selected,
                    inks: inks,
                  ),
                  PlaybackTab.line => PlaybackLineView(
                    map: map(follow: following, interactive: true),
                    legend: legend,
                    clock: _Clock(time: clock, driven: driven),
                    turn: null,
                    following: following,
                    onFollowing: _setFollowing,
                  ),
                  PlaybackTab.graphs => PlaybackGraphsView(
                    map: map(
                      follow: _zoom.isForwardOrCompleted,
                      interactive: false,
                    ),
                    legend: legend,
                    place: clock,
                    costMs: null,
                    following: _zoom.isForwardOrCompleted,
                    onFollowing: _zoomIn,
                    presets: presetBar,
                    laneCount: selected.length,
                    lanes: _lanes(selected, ranges, liveS),
                  ),
                },
              ),
              PlaybackTransport(
                playing: _controller.isAnimating,
                onToggle: _togglePlayback,
                progress: _controller.value,
                onScrubStart: _controller.stop,
                onScrub: (double value) =>
                    setState(() => _controller.value = value),
                onScrubEnd: () {
                  if (_controller.value < 1) _controller.forward();
                  setState(() {});
                },
                timelineLabel: strings.freeDriveReplayTimelineLabel,
                speed: _speed,
                onSpeed: (double speed) => setState(() {
                  _speed = speed;
                  setPlaybackRate(_controller, _realTime, speed);
                }),
              ),
            ],
          ),
        );
      },
    );
  }

  PlaybackLanes _lanes(
    List<PlaybackChannel> selected,
    Map<String, (double, double)> ranges,
    double liveS,
  ) {
    final double totalS = _replay.totalS;
    final double zoom = Curves.easeInOutCubic.transform(_zoom.value);
    // By ratio, so that the zoom runs at an even pace.
    final double windowS =
        totalS * math.pow(math.min(1, _closeS / totalS), zoom);
    const double detailS = _closeS * 1.5;
    final DriveTrace trace = windowS > detailS
        ? _replay.whole(selected)
        : _replay.near(selected, liveS, windowS: detailS);
    final (int index, double fraction) = LapAnalysis.bracketFor(
      trace.elapsedS,
      liveS,
    );
    return PlaybackLanes(
      channels: selected,
      values: trace.values,
      elapsedS: trace.elapsedS,
      gapS: trace.gapS,
      progress: liveS / totalS,
      index: index,
      fraction: fraction,
      maxPlotHeight: 180,
      windowS: zoom == 0 ? null : windowS,
      guide: const LaneGuide(turns: <LaneTurn>[]),
      ranges: ranges,
      onScrub: _scrubGraphs,
    );
  }
}

/// [colors] of [route] at even steps along it, for the small map.
List<LapInk> _inksAlong(DriveRoute route, List<Color> colors) {
  const int steps = 600;
  return <LapInk>[
    for (int i = 0; i <= steps; i++)
      (
        color:
            colors[LapAnalysis.bracketFor(
              route.metres,
              route.metres.last * i / steps,
            ).$1],
        wide: false,
      ),
  ];
}

/// The route on its roads with the car on it.
class _Map extends StatelessWidget {
  const _Map({
    required this.replay,
    required this.colors,
    required this.atM,
    required this.follow,
    required this.interactive,
    required this.onFollowReleased,
  });

  final DriveReplay replay;
  final List<Color> colors;

  /// How far the car has come.
  final double atM;
  final bool follow;
  final bool interactive;
  final VoidCallback onFollowReleased;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final DriveRoute route = replay.route;
    final (int index, double fraction) = LapAnalysis.bracketFor(
      route.metres,
      atM,
    );
    // Always on the roads: without them a drive is a bare line.
    return PlaybackGroundMap(
      positions: route.positions,
      roads: true,
      interactive: interactive,
      followZoom: _followZoom,
      follow: follow
          ? GeoPoint.lerp(
              route.positions[index],
              route.positions[index + 1],
              fraction,
            )
          : null,
      onFollowReleased: onFollowReleased,
      painterFor: (List<Offset> screen) => DriveRoutePainter(
        points: screen,
        fit: false,
        elapsedS: route.elapsedS,
        maxGapS: route.gapS,
        padding: 0,
        halo: palette.surfaceRaised,
        line: palette.inkMuted,
        // Heavier than on a bare card, to stand clear of the roads.
        lineWidth: 4,
        haloWidth: 7,
        mark: palette.ink,
        background: palette.surface,
        pointColors: colors,
        carIndex: index,
        carFraction: fraction,
        car: palette.accent,
      ),
    );
  }
}

/// The time of day, and how far the drive has come.
class _Clock extends StatelessWidget {
  const _Clock({required this.time, required this.driven});

  final String time;
  final String driven;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(
        time,
        style: AppTypography.numeric(size: 17, color: context.palette.ink),
      ),
      const SizedBox(width: AppSpacing.md),
      Text(
        driven,
        style: AppTypography.numeric(size: 17, color: context.palette.inkMuted),
      ),
    ],
  );
}
