import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/track_projection.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_channel_chart.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../settings/application/units_controller.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/sessions_providers.dart';
import 'widgets/lap_line_painter.dart';
import 'widgets/playback_channel_sheet.dart';

/// Which picture the playback area shows. One playhead drives both, so
/// switching mid-lap changes what you see and never where you are.
enum PlaybackView { map, graph }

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
  List<Offset> _points = const <Offset>[];
  List<int> _miniSectorIndexForPoint = const <int>[];
  List<double> _relativeElapsedS = const <double>[];

  /// Built once per lap alongside the projection — the forward fill walks
  /// every sample, and redoing it on each of sixty frames a second would be
  /// the most expensive thing on the screen.
  List<Map<String, double>> _filledObd = const <Map<String, double>>[];
  List<PlaybackChannel> _available = const <PlaybackChannel>[];

  PlaybackView _view = PlaybackView.map;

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

    final TrackProjection? projection = TrackProjection.forPoints(<GeoPoint>[
      for (final StoredSample s in samples) s.position,
    ]);
    _points = projection == null
        ? const <Offset>[]
        : <Offset>[
            for (final StoredSample s in samples)
              projection.project(s.position),
          ];
    _miniSectorIndexForPoint = LapAnalysis.miniSectorIndexForSamples(samples);
    _filledObd = fillObdForward(samples);
    _available = channelsForLap(samples);

    final double startS = samples.first.elapsedS;
    _relativeElapsedS = <double>[
      for (final StoredSample s in samples) s.elapsedS - startS,
    ];

    final Duration fromSamples = Duration(
      milliseconds: (_relativeElapsedS.last * 1000).round(),
    );
    final Duration total = lap?.duration?.duration ?? fromSamples;

    _controller = AnimationController(
      vsync: this,
      duration: total > Duration.zero ? total : const Duration(seconds: 1),
    )..forward();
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

    final StoredSession? sessionValue = session.valueOrNull;
    final List<StoredSample>? samples = samplesAsync.valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(
        title: sessionValue?.trackName ?? strings.sessionsUnknownTrack,
        eyebrow: strings.sessionSummaryLapNumber(widget.lapNumber),
        showTitle: false,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: Icon(
              _view == PlaybackView.map
                  ? Icons.show_chart_rounded
                  : Icons.map_outlined,
              size: 20,
            ),
            semanticLabel: _view == PlaybackView.map
                ? strings.lapPlaybackShowGraph
                : strings.lapPlaybackShowMap,
            onPressed: () => setState(
              () => _view = _view == PlaybackView.map
                  ? PlaybackView.graph
                  : PlaybackView.map,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          RlIconButton(
            icon: const Icon(Icons.tune_rounded, size: 20),
            semanticLabel: strings.lapPlaybackChannels,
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
          samples: samples,
          lap: _findLap(lapsAsync.valueOrNull, widget.lapNumber),
          analysis: analysisAsync.valueOrNull,
        ),
      },
    );
  }

  StoredLap? _findLap(List<StoredLap>? laps, int lapNumber) {
    if (laps == null) return null;
    for (final StoredLap lap in laps) {
      if (lap.lapNumber == lapNumber) return lap;
    }
    return null;
  }

  Widget _buildPlayback({
    required AppStrings strings,
    required UnitSystem units,
    required List<StoredSample> samples,
    required StoredLap? lap,
    required LapPlaybackAnalysis? analysis,
  }) {
    _ensureController(samples, lap);
    final AnimationController? controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        final double totalSeconds = controller.duration!.inMicroseconds / 1e6;
        final double liveElapsedS = controller.value * totalSeconds;

        final (int index, double fraction) = LapAnalysis.bracketFor(
          _relativeElapsedS,
          liveElapsedS,
        );
        final double speedMph =
            samples[index].speedMph +
            (samples[index + 1].speedMph - samples[index].speedMph) * fraction;

        final List<double> boundaryTimes =
            analysis?.boundaryTimes ?? const <double>[];
        final List<int> cumulativeDeltaMs =
            analysis?.cumulativeDeltaMs ?? const <int>[];
        final int completed = _completedMiniSectors(
          boundaryTimes,
          liveElapsedS,
        );
        final String gapLabel =
            completed > 0 && completed - 1 < cumulativeDeltaMs.length
            ? LapTime.fromMilliseconds(
                cumulativeDeltaMs[completed - 1],
              ).deltaLabel(const LapTime.zero())
            : '—';
        final int activeMiniSector = completed.clamp(
          0,
          LapAnalysis.miniSectorDivisions - 1,
        );

        final List<String> selectedIds = ref.watch(
          playbackChannelsControllerProvider,
        );
        final String? mapChannelId = ref.watch(playbackMapChannelProvider);
        // In the driver's order: the sheet lets them stack the graphs.
        final List<PlaybackChannel> selected = <PlaybackChannel>[
          for (final String id in selectedIds)
            ..._available.where((PlaybackChannel c) => c.id == id),
        ];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ConstrainedBox(
                // Capped rather than a bare `AspectRatio(aspectRatio: 1)`
                // filling the width — on a wide viewport that would make the
                // square taller than the screen, pushing the transport
                // controls below the fold.
                constraints: const BoxConstraints(maxHeight: 340),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.lg),
                      ),
                      border: Border.all(color: palette.hairline),
                    ),
                    child: _view == PlaybackView.map
                        ? CustomPaint(
                            painter: LapLinePainter(
                              points: _points,
                              relativeElapsedS: _relativeElapsedS,
                              miniSectorIndexForPoint: _miniSectorIndexForPoint,
                              tones:
                                  analysis?.tones ?? const <MiniSectorTone>[],
                              liveElapsedS: liveElapsedS,
                              closed: lap?.isClosed ?? false,
                              lineColorFor: (MiniSectorTone tone) =>
                                  switch (tone) {
                                    MiniSectorTone.faster => palette.success,
                                    MiniSectorTone.slower => palette.danger,
                                    MiniSectorTone.best => palette.best,
                                    MiniSectorTone.neutral => palette.inkFaint,
                                  },
                              neutralColor: palette.inkFaint,
                              carColor: palette.accent,
                              pointColors: _mapLineColors(
                                palette,
                                samples,
                                mapChannelId,
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: selected.isEmpty
                                ? Center(
                                    child: RlNotice(
                                      message: strings.lapPlaybackNoChannels,
                                      tone: RlNoticeTone.info,
                                    ),
                                  )
                                : RlChannelChart(
                                    progress: controller.value,
                                    series: _seriesFor(
                                      palette,
                                      samples,
                                      selected,
                                    ),
                                    onScrub: (double value) {
                                      controller.stop();
                                      setState(() => controller.value = value);
                                    },
                                  ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _Readout(
                      label: strings.lapPlaybackSpeed,
                      value: Speed.fromMph(speedMph).label(units, strings),
                    ),
                  ),
                  Expanded(
                    child: _Readout(
                      label: strings.lapPlaybackGap,
                      value: gapLabel,
                    ),
                  ),
                ],
              ),
              if (selected.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                _ChannelReadouts(
                  channels: selected,
                  sample: samples[index],
                  filled: index < _filledObd.length
                      ? _filledObd[index]
                      : const <String, double>{},
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _MiniSectorStrip(
                tones: analysis?.tones ?? const <MiniSectorTone>[],
                activeIndex: activeMiniSector,
              ),
              const SizedBox(height: AppSpacing.md),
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
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Trace colours for the chosen channels, matched to their position in the
  /// selection so a channel keeps one hue across the graph, the picker and the
  /// readout.
  List<RlChannelSeries> _seriesFor(
    AppPalette palette,
    List<StoredSample> samples,
    List<PlaybackChannel> selected,
  ) {
    return <RlChannelSeries>[
      for (int i = 0; i < selected.length; i++)
        RlChannelSeries(
          label: selected[i].label,
          values: seriesFor(selected[i], samples, _filledObd),
          color: palette.channelSeries[i % palette.channelSeries.length],
          decimals: selected[i].decimals,
        ),
    ];
  }

  /// One colour per point when a channel paints the map line, or null to leave
  /// the mini-sector delta colouring alone.
  ///
  /// Scaled to the channel's own range across this lap rather than to any
  /// absolute figure: a lap that never left third gear should still show where
  /// the revs were highest, and there is no universal "hot" for a channel a
  /// driver typed in themselves.
  List<Color>? _mapLineColors(
    AppPalette palette,
    List<StoredSample> samples,
    String? channelId,
  ) {
    if (channelId == null) return null;
    final PlaybackChannel channel = _available.firstWhere(
      (PlaybackChannel c) => c.id == channelId,
      orElse: () => PlaybackChannel.builtIns.first,
    );

    final List<double?> values = seriesFor(channel, samples, _filledObd);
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

/// The selected channels' values at the playhead, colour-matched to their
/// traces so the eye can pair a number with a line without a legend.
class _ChannelReadouts extends StatelessWidget {
  const _ChannelReadouts({
    required this.channels,
    required this.sample,
    required this.filled,
  });

  final List<PlaybackChannel> channels;
  final StoredSample sample;
  final Map<String, double> filled;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        for (int i = 0; i < channels.length; i++)
          _ChannelReadout(
            channel: channels[i],
            color: palette.channelSeries[i % palette.channelSeries.length],
            // A built-in reads off the sample; an engine channel reads the
            // forward-filled value, which is what the graph plots too.
            value: channels[i].isBuiltIn
                ? channels[i].valueFor(sample)
                : filled[channels[i].id],
            strings: strings,
          ),
      ],
    );
  }
}

class _ChannelReadout extends StatelessWidget {
  const _ChannelReadout({
    required this.channel,
    required this.color,
    required this.value,
    required this.strings,
  });

  final PlaybackChannel channel;
  final Color color;
  final double? value;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? reading = value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          // An em dash, not a zero: nothing was known here yet, and zero RPM
          // is a real reading.
          reading == null
              ? '—'
              : strings.lapPlaybackChannelValue(
                  reading.toStringAsFixed(channel.decimals),
                  channel.unit.isEmpty ? '' : ' ${channel.unit}',
                ),
          style: AppTypography.numeric(size: 18, color: color),
        ),
        Text(
          channel.label,
          style: context.typography.labelSmall?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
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

/// The mini-sector strip beneath the map — the same 20 divisions and colours
/// as the line above, with the currently active mini-sector picked out so a
/// glance confirms which stretch of track the car is on right now.
class _MiniSectorStrip extends StatelessWidget {
  const _MiniSectorStrip({required this.tones, required this.activeIndex});

  final List<MiniSectorTone> tones;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return SizedBox(
      height: 10,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < LapAnalysis.miniSectorDivisions; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tones.isEmpty
                      ? palette.hairline
                      : switch (tones[i]) {
                          MiniSectorTone.faster => palette.success,
                          MiniSectorTone.slower => palette.danger,
                          MiniSectorTone.best => palette.best,
                          MiniSectorTone.neutral => palette.hairline,
                        },
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                  border: i == activeIndex
                      ? Border.all(color: palette.ink, width: 1.5)
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
