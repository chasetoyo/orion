import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/maps/map_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_trace.dart';
import '../application/ghost_lap.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/playback_view_controller.dart';
import '../application/session_delta_controller.dart';
import '../application/sessions_providers.dart';
import 'widgets/ghost_lap_painter.dart';
import 'widgets/ghost_lap_sheet.dart';
import 'widgets/lap_line_painter.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/playback_controls.dart';
import 'widgets/playback_lanes.dart';

/// A single lap's racing line, played back over its own recorded position.
///
/// Auto-plays on entry and stops cleanly at the end of the lap — it never
/// loops, which matters for tests: a free-running animation would make
/// `pumpAndSettle()` hang forever, so tests drive this with explicit
/// `pump(Duration)` instead.
class LapPlaybackScreen extends ConsumerStatefulWidget {
  const LapPlaybackScreen({
    required this.sessionId,
    required this.lapNumber,
    super.key,
  });

  static Route<void> route({
    required String sessionId,
    required int lapNumber,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) =>
          LapPlaybackScreen(sessionId: sessionId, lapNumber: lapNumber),
    );
  }

  final String sessionId;
  final int lapNumber;

  @override
  ConsumerState<LapPlaybackScreen> createState() => _LapPlaybackScreenState();
}

class _LapPlaybackScreenState extends ConsumerState<LapPlaybackScreen>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  List<int> _miniSectorIndexForPoint = const <int>[];
  List<double> _relativeElapsedS = const <double>[];

  /// Metres driven by each sample, to place the playhead on the gap's
  /// distance grid.
  List<double> _metres = const <double>[];

  /// Every available channel's series, built once per lap alongside the
  /// projection: the forward fill walks every sample, and redoing it on each
  /// of sixty frames a second would be the most expensive thing on screen.
  Map<String, List<double?>> _values = const <String, List<double?>>{};
  List<PlaybackChannel> _available = const <PlaybackChannel>[];
  double _gapS = driveGapS;
  List<GeoPoint> _positions = const <GeoPoint>[];
  Duration _lapTime = Duration.zero;

  /// How long the replay runs: the lap, or the ghost when it takes longer.
  Duration _realTime = Duration.zero;
  double _speed = playbackSpeeds.first;

  /// Opens on the whole lap, which unlike a drive is short enough to read.
  double? _windowS;

  /// The lap raced against. Lasts for this replay only.
  LapKey? _ghost;

  /// The driver dragged the map off the car. Lasts for this replay only: a
  /// look around is not a change of the saved preference.
  bool _letGo = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// Built once, the first time this lap's samples arrive — everything here
  /// is derived purely from [samples] and [lap], neither of which changes
  /// for the lifetime of this screen.
  void _ensureController(List<StoredSample> samples, StoredLap? lap) {
    if (_controller != null || samples.length < 2) return;

    _positions = <GeoPoint>[for (final StoredSample s in samples) s.position];
    _miniSectorIndexForPoint = LapAnalysis.miniSectorIndexForSamples(samples);
    final List<Map<String, double>> filled = fillObdForward(samples);
    _available = channelsForLap(samples);
    _values = <String, List<double?>>{
      for (final PlaybackChannel c in _available)
        c.id: seriesFor(c, samples, filled),
    };

    final double startS = samples.first.elapsedS;
    _relativeElapsedS = <double>[
      for (final StoredSample s in samples) s.elapsedS - startS,
    ];
    _gapS = dropoutGapS(_relativeElapsedS);
    final List<double> metres = <double>[0];
    for (int i = 1; i < samples.length; i++) {
      metres.add(
        metres.last +
            haversineBetween(
              samples[i - 1].position,
              samples[i].position,
            ).metres,
      );
    }
    _metres = metres;

    final Duration fromSamples = Duration(
      milliseconds: (_relativeElapsedS.last * 1000).round(),
    );
    final Duration total = lap?.duration?.duration ?? fromSamples;
    _lapTime = total > Duration.zero ? total : const Duration(seconds: 1);
    _realTime = _lapTime;

    _controller = AnimationController(vsync: this, duration: _realTime)
      ..forward();
  }

  void _setFollowing(bool following) {
    setState(() => _letGo = false);
    ref.read(playbackViewProvider.notifier).setFollowing(following: following);
  }

  Future<void> _pickGhost() async {
    final ({LapKey? ghost})? choice = await showGhostLapSheet(
      context: context,
      replayed: (sessionId: widget.sessionId, lapNumber: widget.lapNumber),
      current: _ghost,
    );
    if (choice == null || !mounted) return;
    final LapKey? key = choice.ghost;
    setState(() => _ghost = key);
    GhostLap? ghost;
    if (key != null) {
      try {
        ghost = await ref.read(ghostLapProvider(key).future);
      } on Object {
        // Said by the notice, which watches the same provider.
      }
    }
    if (mounted && _ghost == key) _fitReplayTo(ghost);
  }

  /// Runs the replay until both cars are home, holding the playhead's moment.
  void _fitReplayTo(GhostLap? ghost) {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    final Duration ghostTime = Duration(milliseconds: ghost?.durationMs ?? 0);
    final Duration total = ghostTime > _lapTime ? ghostTime : _lapTime;
    if (total == _realTime) return;
    final bool wasPlaying = controller.isAnimating;
    final double at = controller.value * _realTime.inMicroseconds;
    setState(() {
      _realTime = total;
      controller.value = (at / total.inMicroseconds).clamp(0.0, 1.0);
      setPlaybackRate(controller, total, _speed);
      if (wasPlaying) controller.forward();
    });
  }

  /// "Lap 3", with its date when another session drove it.
  String _ghostName(LapKey ghost) {
    final AppStrings strings = context.strings;
    final String lap = strings.sessionSummaryLapNumber(ghost.lapNumber);
    if (ghost.sessionId == widget.sessionId) return lap;
    final DateTime? at = ref
        .watch(sessionByIdProvider(ghost.sessionId))
        .valueOrNull
        ?.startedAt;
    return at == null
        ? lap
        : '${DateFormatting.dayMonth(at.toLocal(), strings.localeName)} · $lap';
  }

  void _togglePlayback() {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    if (controller.isCompleted) {
      controller.forward(from: 0);
    } else if (controller.isAnimating) {
      controller.stop();
    } else {
      controller.forward();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final LapKey key = (
      sessionId: widget.sessionId,
      lapNumber: widget.lapNumber,
    );

    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(widget.sessionId),
    );
    final AsyncValue<List<StoredSample>> samplesAsync = ref.watch(
      sessionLapSamplesProvider(key),
    );
    final AsyncValue<List<StoredLap>> lapsAsync = ref.watch(
      sessionLapsProvider(widget.sessionId),
    );
    final AsyncValue<LapPlaybackAnalysis> analysisAsync = ref.watch(
      lapPlaybackAnalysisProvider(key),
    );
    final ApiSessionDelta? gapDelta = ref
        .watch(lapGapDeltaProvider(key))
        .valueOrNull;

    final StoredSession? sessionValue = session.valueOrNull;
    final List<StoredSample>? samples = samplesAsync.valueOrNull;
    final StoredLap? lap = lapsAsync.valueOrNull
        ?.where((StoredLap l) => l.lapNumber == widget.lapNumber)
        .firstOrNull;
    // Before the app bar, whose Display button needs the lap's channels.
    if (samples != null) _ensureController(samples, lap);

    return RlScaffold(
      appBar: RlAppBar(
        title: sessionValue?.trackName ?? strings.sessionsUnknownTrack,
        eyebrow: strings.sessionSummaryLapNumber(widget.lapNumber),
        showTitle: false,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.sliders, size: 18),
            semanticLabel: strings.playbackDisplayTitle,
            onPressed: _available.isEmpty
                ? null
                : () => showPlaybackChannelSheet(
                    context: context,
                    available: _available,
                  ),
          ),
        ],
      ),
      body: switch (samplesAsync) {
        AsyncLoading<List<StoredSample>>() => const SizedBox.shrink(),
        AsyncError<List<StoredSample>>() => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.errorTitle,
          message: strings.errorUnknown,
        ),
        _ when samples == null || samples.length < 2 => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.lapPlaybackEmptyTitle,
          message: strings.lapPlaybackEmptyBody,
        ),
        _ => _buildPlayback(
          strings: strings,
          units: units,
          lap: lap,
          analysis: analysisAsync.valueOrNull,
          gapDelta: gapDelta,
        ),
      },
    );
  }

  Widget _buildPlayback({
    required AppStrings strings,
    required UnitSystem units,
    required StoredLap? lap,
    required LapPlaybackAnalysis? analysis,
    required ApiSessionDelta? gapDelta,
  }) {
    final AnimationController? controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    final PlaybackView view = ref.watch(playbackViewProvider);
    final bool following = view.following && !_letGo;
    final LapKey? ghostKey = _ghost;
    final AsyncValue<GhostLap?>? ghostAsync = ghostKey == null
        ? null
        : ref.watch(ghostLapProvider(ghostKey));
    final GhostLap? ghost = ghostAsync?.valueOrNull;
    // Settled with nothing to draw: the download failed, or it has no line.
    final bool ghostMissing =
        ghostAsync != null && !ghostAsync.isLoading && ghost == null;
    final String? ghostName = ghostKey == null ? null : _ghostName(ghostKey);
    final bool overImagery =
        view.onMap && ref.watch(replayTileSourceProvider).isImagery;

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        // Real time, not the controller's duration, which shrinks with speed.
        final double totalSeconds = _realTime.inMicroseconds / 1e6;
        final double replayS = controller.value * totalSeconds;
        final double lapSeconds = _lapTime.inMicroseconds / 1e6;
        // The car waits at the line while a slower ghost finishes.
        final bool finished = replayS >= lapSeconds;
        final double liveElapsedS = finished ? lapSeconds : replayS;

        final (int index, double fraction) = LapAnalysis.bracketFor(
          _relativeElapsedS,
          liveElapsedS,
        );

        final List<double> boundaryTimes =
            analysis?.boundaryTimes ?? const <double>[];
        final int completed = _completedMiniSectors(
          boundaryTimes,
          liveElapsedS,
        );
        // The playhead's share of the lap's distance, read off the delta grid
        // at the same share. Both span one lap, so the two line up closely
        // enough for a readout without a second projection onto the racing
        // line.
        final double share = _metres.last <= 0
            ? 0
            : (_metres[index] +
                      (_metres[index + 1] - _metres[index]) * fraction) /
                  _metres.last;
        final double? gapMs = switch (gapDelta) {
          _ when ghost != null =>
            finished
                ? (_lapTime.inMilliseconds - ghost.durationMs).toDouble()
                : ghost.gapMsAt(share: share, seconds: liveElapsedS),
          // Never the session best's gap under the ghost's name.
          _ when ghostKey != null => null,
          // At the line the gap is the lap times' difference, exactly. The
          // grid only spans the distance both laps covered, so its last point
          // can miss a few tenths either side of the line.
          final ApiSessionDelta delta when finished =>
            (delta.durationMs - delta.reference.durationMs).toDouble(),
          final ApiSessionDelta delta when _metres.last > 0 =>
            delta.deltaMs[(share * (delta.deltaMs.length - 1)).round().clamp(
              0,
              delta.deltaMs.length - 1,
            )],
          _ => null,
        };
        final int activeMiniSector = completed.clamp(
          0,
          LapAnalysis.miniSectorDivisions - 1,
        );

        final List<String> selectedIds = ref.watch(
          playbackChannelsControllerProvider,
        );
        final String? mapChannelId = ref.watch(playbackMapChannelProvider);
        // In the driver's order, which they set by dragging the lanes.
        final List<PlaybackChannel> selected = shownChannels(
          selectedIds,
          _available,
        );

        final GeoPoint car = GeoPoint.lerp(
          _positions[index],
          _positions[index + 1],
          fraction,
        );

        LapLinePainter linePainter(List<Offset> points) => LapLinePainter(
          points: points,
          relativeElapsedS: _relativeElapsedS,
          miniSectorIndexForPoint: _miniSectorIndexForPoint,
          tones: analysis?.tones ?? const <MiniSectorTone>[],
          liveElapsedS: liveElapsedS,
          closed: lap?.isClosed ?? false,
          widenSlower: palette.colorSafe,
          lineColorFor: (MiniSectorTone tone) => switch (tone) {
            MiniSectorTone.faster => palette.success,
            MiniSectorTone.slower => palette.danger,
            MiniSectorTone.best => palette.best,
            MiniSectorTone.neutral => palette.inkFaint,
          },
          neutralColor: palette.inkFaint,
          carColor: palette.accent,
          pointColors: _mapLineColors(palette, mapChannelId),
          casing: overImagery ? palette.surfaceRaised : null,
        );

        return PlaybackViewport(
          builder: (BuildContext context, double height) => Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The map takes whatever the lanes leave, so the page never
                // scrolls and a pan on the map is only ever a pan.
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.lg),
                      ),
                      border: Border.all(color: palette.hairline),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        // One map for both looks, so switching the tiles on
                        // keeps the zoom and the place.
                        ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(AppRadii.lg),
                          ),
                          child: PlaybackGroundMap(
                            positions: _positions,
                            showTiles: view.onMap,
                            follow: following ? car : null,
                            onFollowReleased: () =>
                                setState(() => _letGo = true),
                            painterFor: linePainter,
                            underlayFor: ghost == null
                                ? null
                                : (MapCamera camera) => GhostLapPainter(
                                    points: <Offset>[
                                      for (final GeoPoint p in ghost.positions)
                                        camera.toScreen(p),
                                    ],
                                    car: camera.toScreen(
                                      ghost.positionAt(replayS),
                                    ),
                                    ink: palette.ink,
                                    fill: palette.surface,
                                    casing: overImagery
                                        ? palette.surfaceRaised
                                        : null,
                                  ),
                          ),
                        ),
                        Positioned(
                          top: AppSpacing.sm,
                          right: AppSpacing.sm,
                          child: Row(
                            children: <Widget>[
                              PlaybackGhostButton(
                                on: ghostKey != null,
                                onPressed: _pickGhost,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              PlaybackFollowToggle(
                                following: following,
                                onChanged: _setFollowing,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              PlaybackMapToggle(
                                onMap: view.onMap,
                                onChanged: (bool onMap) => ref
                                    .read(playbackViewProvider.notifier)
                                    .setOnMap(onMap: onMap),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (ghostMissing) ...<Widget>[
                  RlNotice(message: strings.ghostUnavailable),
                  const SizedBox(height: AppSpacing.md),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _Readout(
                        label: strings.lapPlaybackTime,
                        value: LapTime.fromMilliseconds(
                          (liveElapsedS * 1000).round(),
                        ).label,
                      ),
                    ),
                    if (gapMs != null || (ghostAsync?.isLoading ?? false))
                      Expanded(
                        child: _Readout(
                          label: ghostName == null
                              ? strings.lapPlaybackGap
                              : strings.ghostGap(ghostName),
                          value: gapMs == null
                              ? '—'
                              : LapTime.fromMilliseconds(
                                  gapMs.round(),
                                ).deltaLabel(const LapTime.zero()),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                // All neutral means nothing to compare yet: show nothing rather
                // than an empty strip. Hidden too while a channel paints the
                // line, since then the strip's colours match nothing above it.
                if (_mapLineColors(palette, mapChannelId) == null &&
                    (analysis?.tones.any(
                          (MiniSectorTone t) => t != MiniSectorTone.neutral,
                        ) ??
                        false)) ...<Widget>[
                  _MiniSectorStrip(
                    tones: analysis!.tones,
                    deltaMs: analysis.deltasMs[activeMiniSector],
                    activeIndex: activeMiniSector,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Row(
                  children: <Widget>[
                    RlIconButton(
                      icon: Icon(
                        controller.isAnimating
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: palette.ink,
                      ),
                      semanticLabel: controller.isAnimating
                          ? strings.lapPlaybackPause
                          : strings.lapPlaybackPlay,
                      onPressed: _togglePlayback,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: RlScrubber(
                        progress: controller.value,
                        onScrubStart: controller.stop,
                        onScrub: (double value) =>
                            setState(() => controller.value = value),
                        onScrubEnd: () {
                          if (controller.value < 1) controller.forward();
                        },
                        semanticLabel: strings.lapPlaybackTimelineLabel,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    if (selected.isNotEmpty)
                      PlaybackWindowChip(
                        windowS: _windowS,
                        totalS: lapSeconds,
                        onChanged: (double? windowS) =>
                            setState(() => _windowS = windowS),
                      ),
                    PlaybackSpeedChip(
                      speed: _speed,
                      onChanged: (double speed) => setState(() {
                        _speed = speed;
                        setPlaybackRate(controller, _realTime, speed);
                      }),
                    ),
                  ],
                ),
                if (selected.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  // Capped so the map keeps most of the height; the lanes
                  // shrink inside it before they scroll.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: height * 0.4),
                    child: PlaybackLanes(
                      channels: selected,
                      values: _values,
                      elapsedS: _relativeElapsedS,
                      gapS: _gapS,
                      progress: liveElapsedS / lapSeconds,
                      index: index,
                      fraction: fraction,
                      windowS: _windowS,
                      onScrub: (double value) {
                        controller.stop();
                        setState(
                          () => controller.value =
                              value.clamp(0.0, 1.0) * lapSeconds / totalSeconds,
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// One colour per point when a channel paints the map line, or null to leave
  /// the mini-sector delta colouring alone.
  ///
  /// Scaled to the channel's own range across this lap rather than to any
  /// absolute figure: a lap that never left third gear should still show where
  /// the revs were highest, and there is no universal "hot" for a channel a
  /// driver typed in themselves.
  List<Color>? _mapLineColors(AppPalette palette, String? channelId) {
    // A saved choice this lap never recorded falls back to the pace colours,
    // the default, rather than quietly painting speed.
    final List<double?>? values = _values[channelId];
    if (values == null) return null;
    double min = double.infinity;
    double max = double.negativeInfinity;
    for (final double? v in values) {
      if (v == null || v.isNaN || v.isInfinite) continue;
      if (v < min) min = v;
      if (v > max) max = v;
    }
    if (min == double.infinity) return null;

    final double span = max - min;
    return <Color>[
      for (final double? v in values)
        v == null || v.isNaN || v.isInfinite || span == 0
            ? palette.inkFaint
            : Color.lerp(
                palette.channelRampCool,
                palette.channelRampHot,
                (v - min) / span,
              )!,
    ];
  }

  int _completedMiniSectors(List<double> boundaryTimes, double liveElapsedS) {
    int count = 0;
    for (int i = 1; i < boundaryTimes.length; i++) {
      if (boundaryTimes[i] <= liveElapsedS) count++;
    }
    return count;
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(value, style: AppTypography.numeric(size: 22, color: palette.ink)),
        Text(
          label,
          style: context.typography.labelMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// The lap as a strip of mini-sectors, in the colours of the line above. A
/// frame sits on the one being driven and glides to the next as the car
/// crosses into it, and the caption says what that box means.
class _MiniSectorStrip extends StatelessWidget {
  const _MiniSectorStrip({
    required this.tones,
    required this.activeIndex,
    required this.deltaMs,
  });

  /// The active one against the session's other laps.
  final int deltaMs;

  final List<MiniSectorTone> tones;
  final int activeIndex;

  static const double _gap = 2;
  static const double _boxHeight = 10;

  /// How far the frame stands outside its box, so it reads as laid over the
  /// strip rather than as one box's own border.
  static const double _frameOutset = 3;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? caption = context.typography.labelSmall;
    final String gap = (deltaMs.abs() / 1000).toStringAsFixed(2);
    final (String verdict, Color verdictColor) = switch (tones[activeIndex]) {
      MiniSectorTone.best => (
        // A dead heat has no margin to state.
        deltaMs.abs() < 5
            ? strings.lapPlaybackMiniSectorBest
            : strings.lapPlaybackMiniSectorBestBy(gap),
        palette.best,
      ),
      MiniSectorTone.faster => (
        strings.lapPlaybackMiniSectorFaster,
        palette.success,
      ),
      MiniSectorTone.slower => (
        strings.lapPlaybackMiniSectorSlower(gap),
        palette.danger,
      ),
      MiniSectorTone.neutral => (
        strings.lapPlaybackMiniSectorLevel,
        palette.inkMuted,
      ),
    };

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                strings.lapPlaybackMiniSector(activeIndex + 1, tones.length),
                style: caption,
              ),
            ),
            Text(verdict, style: caption?.copyWith(color: verdictColor)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: _boxHeight + _frameOutset * 2,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double step = (constraints.maxWidth + _gap) / tones.length;
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned.fill(
                    top: _frameOutset,
                    bottom: _frameOutset,
                    child: Row(
                      children: <Widget>[
                        for (int i = 0; i < tones.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: _gap),
                          Expanded(child: _MiniSectorBox(tone: tones[i])),
                        ],
                      ],
                    ),
                  ),
                  AnimatedPositioned(
                    duration: AppDurations.quick,
                    curve: AppCurves.standard,
                    left: step * activeIndex - _frameOutset,
                    top: 0,
                    bottom: 0,
                    width: step - _gap + _frameOutset * 2,
                    child: DecoratedBox(
                      key: const ValueKey<String>('mini-sector-frame'),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(AppRadii.xs),
                        ),
                        border: Border.all(color: palette.ink, width: 2),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MiniSectorBox extends StatelessWidget {
  const _MiniSectorBox({required this.tone});

  final MiniSectorTone tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return FractionallySizedBox(
      alignment: Alignment.bottomCenter,
      // Slower drops to the lower half, so it reads without colour.
      heightFactor: palette.colorSafe && tone == MiniSectorTone.slower
          ? 0.5
          : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: switch (tone) {
            MiniSectorTone.faster => palette.success,
            MiniSectorTone.slower => palette.danger,
            MiniSectorTone.best => palette.best,
            MiniSectorTone.neutral => palette.hairline,
          },
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
        ),
      ),
    );
  }
}
