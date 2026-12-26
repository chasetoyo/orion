import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/playback_view_controller.dart';
import '../application/sessions_providers.dart';
import 'widgets/drive_route_mark.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/playback_controls.dart';
import 'widgets/playback_lanes.dart';
import 'widgets/session_title.dart';

/// A whole lap-less drive played back: the route with the car on it, and up
/// to three channel graphs underneath sharing one playhead.
///
/// The lap playback's counterpart for a drive that never crossed a line, so
/// no lap switcher, gap readout or mini-sector strip. It does not auto-play:
/// a drive is tens of minutes long, not one lap.
class DriveReplayScreen extends ConsumerStatefulWidget {
  const DriveReplayScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => DriveReplayScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  ConsumerState<DriveReplayScreen> createState() => _DriveReplayScreenState();
}

class _DriveReplayScreenState extends ConsumerState<DriveReplayScreen> {
  /// The trace on screen while a changed selection fetches its own, so adding
  /// a lane does not blank the replay.
  DriveTrace? _shown;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AsyncValue<StoredSession?> sessionAsync = ref.watch(
      sessionByIdProvider(widget.sessionId),
    );
    final StoredSession? session = sessionAsync.valueOrNull;
    final List<PlaybackChannel> available = driveChannels(
      session?.summary?.traceChannels,
    );
    final List<String> selectedIds = ref.watch(
      playbackChannelsControllerProvider,
    );
    final String? mapChannelId = ref.watch(playbackMapChannelProvider);

    // Only what is on screen: the lanes, then the map's colour channel.
    final List<String> traceIds = <String>{
      for (final PlaybackChannel c in shownChannels(selectedIds, available))
        c.traceId,
      for (final PlaybackChannel c in available)
        if (c.id == mapChannelId) c.traceId,
    }.take(4).toList();

    final AsyncValue<DriveTrace>? trace = sessionAsync.isLoading
        ? null
        : ref.watch(
            driveTraceProvider(DriveTraceKey(widget.sessionId, traceIds)),
          );
    if (trace?.valueOrNull case final DriveTrace value) _shown = value;
    final DriveTrace? shown = _shown;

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
                    available: available,
                    forLap: false,
                  ),
          ),
        ],
      ),
      body: switch (trace) {
        _ when shown != null && shown.positions.length >= 2 => _Replay(
          trace: shown,
          available: available,
          startedAt: session?.startedAt?.toLocal(),
        ),
        AsyncError<DriveTrace>(:final Object error) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        AsyncData<DriveTrace>() => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.freeDriveReplayEmptyTitle,
          message: strings.freeDriveReplayEmptyBody,
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _Replay extends ConsumerStatefulWidget {
  const _Replay({
    required this.trace,
    required this.available,
    required this.startedAt,
  });

  final DriveTrace trace;

  /// Every channel the drive offers, for resolving the selection.
  final List<PlaybackChannel> available;

  /// When the drive began, so the playhead reads as a time of day. Null puts
  /// it on the drive's own clock instead.
  final DateTime? startedAt;

  @override
  ConsumerState<_Replay> createState() => _ReplayState();
}

class _ReplayState extends ConsumerState<_Replay>
    with SingleTickerProviderStateMixin {
  double _speed = playbackSpeeds.first;

  /// shortcut: zooms the points already fetched, about one every 5 s on a
  /// three hour drive; refetch the window once the trace endpoint takes a range.
  double? _windowS = playbackWindows.first;

  /// The driver dragged the map off the car. Lasts for this replay only: a
  /// look around is not a change of the saved preference.
  bool _letGo = false;

  late final AnimationController _controller;
  late double _gapS;

  /// Metres driven by each point, for the distance over the scrubber. The
  /// trace has no distance of its own on a free drive.
  late List<double> _metres;

  @override
  void initState() {
    super.initState();
    _derive();
    _controller = AnimationController(vsync: this, duration: _realTime());
  }

  /// A refetch for a changed selection is a new downsample with its own
  /// points, so everything indexed by point is rebuilt. The playhead keeps its
  /// place as a fraction of the drive.
  @override
  void didUpdateWidget(_Replay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trace != widget.trace) {
      _derive();
      setPlaybackRate(_controller, _realTime(), _speed);
    }
  }

  Duration _realTime() {
    final double total = widget.trace.elapsedS.last;
    return Duration(milliseconds: total <= 0 ? 1000 : (total * 1000).round());
  }

  void _derive() {
    _gapS = dropoutGapS(widget.trace.elapsedS);
    final List<GeoPoint> positions = widget.trace.positions;
    final List<double> metres = <double>[0];
    for (int i = 1; i < positions.length; i++) {
      final bool gap =
          widget.trace.elapsedS[i] - widget.trace.elapsedS[i - 1] > _gapS;
      metres.add(
        metres.last +
            (gap ? 0 : haversineBetween(positions[i - 1], positions[i]).metres),
      );
    }
    _metres = metres;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    if (_controller.isCompleted) {
      _controller.forward(from: 0);
    } else if (_controller.isAnimating) {
      _controller.stop();
    } else {
      _controller.forward();
    }
    setState(() {});
  }

  void _setFollowing(bool following) {
    setState(() => _letGo = false);
    ref.read(playbackViewProvider.notifier).setFollowing(following: following);
  }

  void _scrubTo(double fraction) {
    _controller.stop();
    setState(() => _controller.value = fraction.clamp(0.0, 1.0));
  }

  String _clock(double seconds) {
    final DateTime? start = widget.startedAt;
    if (start == null) {
      final Duration d = Duration(milliseconds: (seconds * 1000).round());
      final String m = d.inMinutes.toString();
      return '$m:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    }
    return DateFormatting.clockTimeSeconds(
      start.add(Duration(milliseconds: (seconds * 1000).round())),
      context.strings.localeName,
      use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DriveTrace trace = widget.trace;
    final UnitSystem units = ref.watch(unitsProvider);
    final List<String> selectedIds = ref.watch(
      playbackChannelsControllerProvider,
    );
    final String? mapChannelId = ref.watch(playbackMapChannelProvider);
    final PlaybackView view = ref.watch(playbackViewProvider);
    // Only channels this trace carries: a lane just added has none until its
    // refetch lands.
    final List<PlaybackChannel> plotted = <PlaybackChannel>[
      for (final PlaybackChannel c in widget.available)
        if (trace.values.containsKey(c.id)) c,
    ];
    final List<PlaybackChannel> selected = shownChannels(selectedIds, plotted);
    final PlaybackChannel? overlay = plotted
        .where((PlaybackChannel c) => c.id == mapChannelId)
        .firstOrNull;
    final double totalS = trace.elapsedS.last;

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        final double liveS = _controller.value * totalS;
        final (int index, double fraction) = LapAnalysis.bracketFor(
          trace.elapsedS,
          liveS,
        );
        final (double startS, double endS) = laneWindow(
          totalS,
          liveS,
          _windowS,
        );
        final double metresNow = _lerp(_metres, index, fraction);
        final Distance distance = Distance.fromMetres(metresNow);

        return PlaybackViewport(
          builder: (BuildContext context, double height) => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md - AppSpacing.xxs,
              AppSpacing.page,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The map takes whatever the lanes leave, so the page never
                // scrolls and a pan on the map is only ever a pan.
                Expanded(
                  child: _Map(
                    trace: trace,
                    gapS: _gapS,
                    overlay: overlay,
                    units: units,
                    index: index,
                    fraction: fraction,
                    onMap: view.onMap,
                    onMapChanged: (bool onMap) => ref
                        .read(playbackViewProvider.notifier)
                        .setOnMap(onMap: onMap),
                    following: view.following && !_letGo,
                    onFollowingChanged: _setFollowing,
                    onFollowReleased: () => setState(() => _letGo = true),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: <Widget>[
                    RlPressable(
                      onPressed: _togglePlayback,
                      semanticLabel: _controller.isAnimating
                          ? strings.lapPlaybackPause
                          : strings.lapPlaybackPlay,
                      highlightRadius: 20,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                        ),
                        child: RlGlyph(
                          _controller.isAnimating
                              ? RlGlyphs.pause
                              : RlGlyphs.play,
                          size: 14,
                          color: palette.onAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          DefaultTextStyle(
                            style: AppTypography.numeric(
                              size: 12,
                              color: palette.inkMuted,
                              weight: FontWeight.w400,
                            ).copyWith(letterSpacing: 0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(_clock(liveS)),
                                Text(
                                  '${NumberFormat.decimalPatternDigits(locale: strings.localeName, decimalDigits: 2).format(units == UnitSystem.imperial ? distance.miles : distance.kilometres)} ${units == UnitSystem.imperial ? strings.unitMilesShort : strings.unitKilometresShort}',
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 28,
                            child: OverflowBox(
                              maxHeight: 36,
                              child: RlScrubber(
                                progress: _controller.value,
                                onScrubStart: _controller.stop,
                                onScrub: _scrubTo,
                                onScrubEnd: () {},
                                semanticLabel:
                                    strings.freeDriveReplayTimelineLabel,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    PlaybackSpeedChip(
                      speed: _speed,
                      onChanged: (double speed) => setState(() {
                        _speed = speed;
                        setPlaybackRate(_controller, _realTime(), speed);
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                // Capped so the map keeps most of the height; the lanes shrink
                // inside it before they scroll.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: height * 0.4),
                  child: selected.isEmpty
                      ? const SizedBox.shrink()
                      : PlaybackLanes(
                          channels: selected,
                          values: trace.values,
                          elapsedS: trace.elapsedS,
                          gapS: _gapS,
                          progress: _controller.value,
                          index: index,
                          fraction: fraction,
                          onScrub: _scrubTo,
                          windowS: _windowS,
                        ),
                ),
                const SizedBox(height: AppSpacing.xs),
                DefaultTextStyle(
                  style: AppTypography.numeric(
                    size: 11,
                    color: palette.inkMuted,
                    weight: FontWeight.w400,
                  ).copyWith(letterSpacing: 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(_clock(startS)),
                      if (selected.isNotEmpty)
                        PlaybackWindowChip(
                          windowS: _windowS,
                          totalS: totalS,
                          onChanged: (double? windowS) =>
                              setState(() => _windowS = windowS),
                        ),
                      Text(_clock(endS)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

double _lerp(List<double> values, int index, double fraction) {
  final int next = index + 1 < values.length ? index + 1 : index;
  return values[index] + (values[next] - values[index]) * fraction;
}

/// The route with the car on it, painted by the overlay channel, and that
/// channel's scale along the bottom.
class _Map extends StatelessWidget {
  const _Map({
    required this.trace,
    required this.gapS,
    required this.overlay,
    required this.units,
    required this.index,
    required this.fraction,
    required this.onMap,
    required this.onMapChanged,
    required this.following,
    required this.onFollowingChanged,
    required this.onFollowReleased,
  });

  final bool onMap;
  final ValueChanged<bool> onMapChanged;
  final bool following;
  final ValueChanged<bool> onFollowingChanged;
  final VoidCallback onFollowReleased;
  final DriveTrace trace;
  final double gapS;
  final PlaybackChannel? overlay;
  final UnitSystem units;
  final int index;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<double?>? values = trace.values[overlay?.id];
    double peak = 0;
    for (final double? v in values ?? const <double?>[]) {
      if (v != null && v.abs() > peak) peak = v.abs();
    }
    // As in the lanes: noise from a parked car is not a full-scale reading.
    if (overlay case final PlaybackChannel channel) {
      peak = math.max(peak, channel.minSpan(peak));
    }
    // Scaled by magnitude from zero, so a braking and a cornering G read on
    // the same ramp as how hard, not which way.
    final List<Color>? colors = values == null
        ? null
        : <Color>[
            for (final double? v in values)
              v == null
                  ? palette.inkFaint
                  : Color.lerp(
                      palette.channelRampCool,
                      palette.channelRampHot,
                      peak == 0 ? 0 : v.abs() / peak,
                    )!,
          ];

    DriveRoutePainter painter(List<Offset> screen) => DriveRoutePainter(
      points: screen,
      fit: false,
      elapsedS: trace.elapsedS,
      maxGapS: gapS,
      padding: 0,
      halo: palette.surfaceRaised,
      line: palette.inkFaint.withValues(alpha: 0.45),
      lineWidth: 3,
      mark: palette.ink,
      background: palette.surface,
      pointColors: colors,
      carIndex: index,
      carFraction: fraction,
      car: palette.accent,
    );

    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      child: ColoredBox(
        color: palette.surface,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              // One map for both looks, so switching the tiles on keeps the
              // zoom and the place.
              child: PlaybackGroundMap(
                positions: trace.positions,
                showTiles: onMap,
                follow: following
                    ? GeoPoint.lerp(
                        trace.positions[index],
                        trace.positions[index + 1],
                        fraction,
                      )
                    : null,
                onFollowReleased: onFollowReleased,
                // The legend sits along the bottom edge.
                controlsInset: overlay == null
                    ? EdgeInsets.zero
                    : const EdgeInsets.only(bottom: AppSpacing.xxl),
                painterFor: painter,
              ),
            ),
            if (overlay case final PlaybackChannel channel)
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                bottom: AppSpacing.md - AppSpacing.xxs,
                child: _Legend(channel: channel, peak: peak, units: units),
              ),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: Row(
                children: <Widget>[
                  PlaybackFollowToggle(
                    following: following,
                    onChanged: onFollowingChanged,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  PlaybackMapToggle(onMap: onMap, onChanged: onMapChanged),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.channel,
    required this.peak,
    required this.units,
  });

  final PlaybackChannel channel;
  final UnitSystem units;
  final double peak;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextStyle figure = AppTypography.numeric(
      size: 11,
      color: palette.inkMuted,
      weight: FontWeight.w400,
    ).copyWith(letterSpacing: 0);
    return Row(
      children: <Widget>[
        Text('0', style: figure),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Container(
            height: 5,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(3)),
              gradient: LinearGradient(
                colors: <Color>[
                  palette.channelRampCool,
                  palette.channelRampHot,
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          '${channel.displayValue(peak, units).toStringAsFixed(playbackDecimals(channel))} ${channel.unitFor(units)}',
          style: figure,
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          channel.label,
          style: context.typography.bodySmall?.copyWith(
            fontSize: 12,
            color: palette.ink,
          ),
        ),
      ],
    );
  }
}
