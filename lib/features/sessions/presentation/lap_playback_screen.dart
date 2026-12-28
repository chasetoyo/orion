import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_bounds.dart';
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
import '../../../widgets/rl_scroll_cue.dart';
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
import 'widgets/compare_pill.dart';
import 'widgets/comparison_splits.dart';
import 'widgets/ghost_lap_painter.dart';
import 'widgets/lap_line_painter.dart';
import 'widgets/lap_picker_sheet.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/playback_controls.dart';
import 'widgets/playback_lanes.dart';

/// A single lap's racing line, played back over its own recorded position, and
/// the one place two laps are compared.
///
/// The map keeps at least half the height and stays put; the graphs scroll
/// under it. The header steps through the session's laps in place, keeping the
/// comparison, so one lap can be held against each of the others in turn.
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

  /// The lap it opens on.
  final int lapNumber;

  @override
  ConsumerState<LapPlaybackScreen> createState() => _LapPlaybackScreenState();
}

class _LapPlaybackScreenState extends ConsumerState<LapPlaybackScreen>
    with TickerProviderStateMixin {
  late int _lapNumber = widget.lapNumber;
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

  /// The lap compared with. Lasts until this screen closes.
  LapKey? _ghost;

  /// The comparison last worked out. Placing every sample of one lap on the
  /// other is too much to repeat on each frame.
  LapComparison? _comparison;

  /// The driver dragged the map off the car. Lasts for this replay only: a
  /// look around is not a change of the saved preference.
  bool _letGo = false;

  /// Only the lap the screen opens on. One stepped to waits at its start line.
  bool _autoPlay = true;

  /// The first lap's, kept for the rest: every lap covers the same ground, and
  /// re-framing the map a few metres differently for each one makes it jump.
  GeoBounds? _bounds;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  LapKey get _key => (sessionId: widget.sessionId, lapNumber: _lapNumber);

  /// Swaps the lap in place, paused at its start. The comparison stays, unless it is the lap being
  /// stepped onto: a lap against itself says nothing.
  void _showLap(int lapNumber) {
    final AnimationController? old = _controller;
    setState(() {
      _lapNumber = lapNumber;
      _controller = null;
      _autoPlay = false;
      _comparison = null;
      if (_ghost == _key) _ghost = null;
    });
    // Once the rebuild has let go of it.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  /// [ghost] against this lap, worked out once for each pair.
  LapComparison _comparisonWith(GhostLap ghost) {
    final LapComparison? held = _comparison;
    if (held != null && identical(held.ghost, ghost)) return held;
    return _comparison = LapComparison.of(
      ghost,
      elapsedS: _relativeElapsedS,
      metres: _metres,
    );
  }

  /// Built once for each lap, the first time its samples arrive — everything
  /// here is derived purely from [samples] and [lap], neither of which changes
  /// while that lap is showing.
  void _ensureController(List<StoredSample> samples, StoredLap? lap) {
    if (_controller != null || samples.length < 2) return;

    _positions = <GeoPoint>[for (final StoredSample s in samples) s.position];
    _bounds ??= GeoBounds.fromPoints(_positions);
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
    final LapKey? ghostKey = _ghost;
    final int ghostMs = ghostKey == null
        ? 0
        : ref.read(ghostLapProvider(ghostKey)).valueOrNull?.durationMs ?? 0;
    final Duration ghostTime = Duration(milliseconds: ghostMs);
    _realTime = ghostTime > _lapTime ? ghostTime : _lapTime;

    final AnimationController controller = AnimationController(vsync: this);
    setPlaybackRate(controller, _realTime, _speed);
    _controller = controller;
    if (_autoPlay) controller.forward();
  }

  void _setFollowing(bool following) {
    setState(() => _letGo = false);
    ref.read(playbackViewProvider.notifier).setFollowing(following: following);
  }

  Future<void> _pickGhost() async {
    final ({LapKey? ghost})? choice = await showLapPickerSheet(
      context: context,
      replayed: _key,
      current: _ghost,
      clearLabel: context.strings.compareOff,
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
    final LapKey key = _key;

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
        ?.where((StoredLap l) => l.lapNumber == _lapNumber)
        .firstOrNull;
    // Before the app bar, whose Display button needs the lap's channels.
    if (samples != null) _ensureController(samples, lap);

    final (int? previous, int? next) = _neighbours(
      lapsAsync.valueOrNull ?? const <StoredLap>[],
    );
    // Held ready, colours included, so stepping swaps the lap without a blank
    // or grey frame. This watches the samples too.
    for (final int? near in <int?>[previous, next]) {
      if (near != null) {
        ref.watch(
          lapPlaybackAnalysisProvider((
            sessionId: widget.sessionId,
            lapNumber: near,
          )),
        );
      }
    }

    return RlScaffold(
      appBar: RlAppBar(
        title: sessionValue?.trackName ?? strings.sessionsUnknownTrack,
        centre: _LapStepper(
          lapNumber: _lapNumber,
          onPrevious: previous == null ? null : () => _showLap(previous),
          onNext: next == null ? null : () => _showLap(next),
        ),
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
                    zoom: (
                      windowS: _windowS,
                      totalS: _lapTime.inMicroseconds / 1e6,
                      onChanged: (double? windowS) =>
                          setState(() => _windowS = windowS),
                    ),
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

  /// The raced laps either side of this one, whatever the classifier made of
  /// them: any of them can be opened, so each can be stepped back to. Null at
  /// each end.
  (int?, int?) _neighbours(List<StoredLap> laps) {
    int? previous;
    int? next;
    for (final StoredLap lap in laps) {
      final int n = lap.lapNumber;
      if (!lap.isRaced) continue;
      if (n < _lapNumber && n > (previous ?? -1)) previous = n;
      if (n > _lapNumber && (next == null || n < next)) next = n;
    }
    return (previous, next);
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
    final LapComparison? comparison = ghost == null
        ? null
        : _comparisonWith(ghost);
    // Settled with nothing to draw: the download failed, or it has no line.
    final bool ghostMissing =
        ghostAsync != null && !ghostAsync.isLoading && ghost == null;
    final ComparedLap? ghostName = ghostKey == null
        ? null
        : watchComparedLap(
            ref,
            strings,
            here: widget.sessionId,
            other: ghostKey,
          );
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
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The map takes whatever the rest leaves and never scrolls, so
                // a pan on it is only ever a pan.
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
                            bounds: _bounds,
                            showTiles: view.onMap,
                            follow: following ? car : null,
                            followId: _lapNumber,
                            controlsInset: _mapInset,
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
                          left: AppSpacing.sm,
                          right: AppSpacing.sm,
                          child: Row(
                            children: <Widget>[
                              _MapPanel(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    _Readout(
                                      label: strings.lapPlaybackTime,
                                      value: LapTime.fromMilliseconds(
                                        (liveElapsedS * 1000).round(),
                                      ).label,
                                    ),
                                    if (gapMs != null ||
                                        (ghostAsync?.isLoading ??
                                            false)) ...<Widget>[
                                      const SizedBox(width: AppSpacing.md),
                                      _Readout(
                                        label: strings.lapPlaybackGap,
                                        value: gapMs == null
                                            ? '—'
                                            : LapTime.fromMilliseconds(
                                                gapMs.round(),
                                              ).deltaLabel(
                                                const LapTime.zero(),
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  // Solid behind: the pill's own tint is too
                                  // faint to read over imagery.
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      borderRadius: const BorderRadius.all(
                                        Radius.circular(AppRadii.lg),
                                      ),
                                    ),
                                    child: ComparePill(
                                      against: ghostName?.lap,
                                      date: ghostName?.date,
                                      onTap: _pickGhost,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              PlaybackFollowToggle(
                                following: following,
                                onChanged: _setFollowing,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: AppSpacing.sm,
                          right: AppSpacing.sm,
                          bottom: AppSpacing.sm,
                          child: _MapPanel(
                            child: Row(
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
                                    onScrub: (double value) => setState(
                                      () => controller.value = value,
                                    ),
                                    onScrubEnd: () {
                                      if (controller.value < 1) {
                                        controller.forward();
                                      }
                                    },
                                    semanticLabel:
                                        strings.lapPlaybackTimelineLabel,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                PlaybackSpeedChip(
                                  speed: _speed,
                                  onChanged: (double speed) => setState(() {
                                    _speed = speed;
                                    setPlaybackRate(
                                      controller,
                                      _realTime,
                                      speed,
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // At most half, so the map always has the other half.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: height / 2 - AppSpacing.sm * 2,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (ghostMissing) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        RlNotice(message: strings.compareUnavailable),
                      ],
                      if (selected.isNotEmpty || comparison != null)
                        Flexible(
                          // Measured out here: inside the scroll the graphs
                          // cannot tell how much room there is to fit into.
                          child: LayoutBuilder(
                            builder:
                                (
                                  BuildContext context,
                                  BoxConstraints panel,
                                ) => RlScrollCue(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.sm,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      // One lap's graphs dissolve into the next's.
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: math.max(
                                            0,
                                            panel.maxHeight - AppSpacing.sm,
                                          ),
                                        ),
                                        child: AnimatedSwitcher(
                                          duration:
                                              MediaQuery.disableAnimationsOf(
                                                context,
                                              )
                                              ? Duration.zero
                                              : AppDurations.quick,
                                          child: PlaybackLanes(
                                            key: ValueKey<int>(_lapNumber),
                                            channels: selected,
                                            values: _values,
                                            elapsedS: _relativeElapsedS,
                                            gapS: _gapS,
                                            progress: liveElapsedS / lapSeconds,
                                            index: index,
                                            fraction: fraction,
                                            windowS: _windowS,
                                            comparison: comparison,
                                            onScrub: (double value) {
                                              controller.stop();
                                              setState(
                                                () => controller.value =
                                                    value.clamp(0.0, 1.0) *
                                                    lapSeconds /
                                                    totalSeconds,
                                              );
                                            },
                                          ),
                                        ),
                                      ),

                                      if (comparison != null)
                                        ComparisonSplits(
                                          lap: _key,
                                          other: ghostKey!,
                                          otherName: ghostName!,
                                        ),
                                    ],
                                  ),
                                ),
                          ),
                        ),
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

  /// The room the two rows of controls take at the top and bottom of the map.
  static const EdgeInsets _mapInset = EdgeInsets.symmetric(vertical: 72);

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
}

/// A backing for controls floating over the map, legible over imagery.
class _MapPanel extends StatelessWidget {
  const _MapPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.surface.withValues(alpha: 0.9),
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: child,
    ),
  );
}

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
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

/// "Lap 5" between its neighbours. An arrow with nowhere to go is greyed.
class _LapStepper extends StatelessWidget {
  const _LapStepper({
    required this.lapNumber,
    required this.onPrevious,
    required this.onNext,
  });

  final int lapNumber;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    Widget arrow(RlGlyphs glyph, String label, VoidCallback? onPressed) =>
        RlIconButton.plain(
          icon: RlGlyph(
            glyph,
            size: 20,
            color: onPressed == null ? palette.inkFaint : palette.ink,
          ),
          semanticLabel: label,
          onPressed: onPressed,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        arrow(RlGlyphs.chevronLeft, strings.lapPlaybackPrevious, onPrevious),
        Text(
          strings.sessionSummaryLapNumber(lapNumber),
          style: context.typography.titleMedium,
        ),
        arrow(RlGlyphs.chevronRight, strings.lapPlaybackNext, onNext),
      ],
    );
  }
}
