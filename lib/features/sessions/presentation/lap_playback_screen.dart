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
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/session_delta_controller.dart';
import '../application/sessions_providers.dart';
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
  List<Offset> _points = const <Offset>[];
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
  Duration _realTime = Duration.zero;
  double _speed = playbackSpeeds.first;
  bool _onMap = false;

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
    _positions = <GeoPoint>[for (final StoredSample s in samples) s.position];
    _points = projection == null
        ? const <Offset>[]
        : <Offset>[
            for (final StoredSample s in samples)
              projection.project(s.position),
          ];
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
    _realTime = total > Duration.zero ? total : const Duration(seconds: 1);

    _controller = AnimationController(vsync: this, duration: _realTime)
      ..forward();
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
          samples: samples,
          lap: lapsAsync.valueOrNull
              ?.where((StoredLap l) => l.lapNumber == widget.lapNumber)
              .firstOrNull,
          analysis: analysisAsync.valueOrNull,
          gapDelta: gapDelta,
        ),
      },
    );
  }

  Widget _buildPlayback({
    required AppStrings strings,
    required UnitSystem units,
    required List<StoredSample> samples,
    required StoredLap? lap,
    required LapPlaybackAnalysis? analysis,
    required ApiSessionDelta? gapDelta,
  }) {
    _ensureController(samples, lap);
    final AnimationController? controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        // Real time, not the controller's duration, which shrinks with speed.
        final double totalSeconds = _realTime.inMicroseconds / 1e6;
        final double liveElapsedS = controller.value * totalSeconds;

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
        final double? gapMs = switch (gapDelta) {
          // At the line the gap is the lap times' difference, exactly. The
          // grid only spans the distance both laps covered, so its last point
          // can miss a few tenths either side of the line.
          final ApiSessionDelta delta when controller.value >= 1 =>
            (delta.durationMs - delta.reference.durationMs).toDouble(),
          final ApiSessionDelta delta when _metres.last > 0 =>
            delta.deltaMs[(((_metres[index] +
                            (_metres[index + 1] - _metres[index]) * fraction) /
                        _metres.last) *
                    (delta.deltaMs.length - 1))
                .round()
                .clamp(0, delta.deltaMs.length - 1)],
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
        final List<PlaybackChannel> selected = <PlaybackChannel>[
          for (final String id in selectedIds)
            ..._available.where((PlaybackChannel c) => c.id == id),
        ];

        LapLinePainter linePainter({
          required List<Offset> points,
          required bool fit,
        }) => LapLinePainter(
          points: points,
          fit: fit,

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
                        if (_onMap)
                          ClipRRect(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(AppRadii.lg),
                            ),
                            child: PlaybackGroundMap(
                              positions: _positions,
                              painterFor: (List<Offset> screen) =>
                                  linePainter(points: screen, fit: false),
                            ),
                          )
                        else
                          CustomPaint(
                            painter: linePainter(points: _points, fit: true),
                          ),
                        Positioned(
                          top: AppSpacing.sm,
                          right: AppSpacing.sm,
                          child: PlaybackMapToggle(
                            onMap: _onMap,
                            onChanged: (bool onMap) =>
                                setState(() => _onMap = onMap),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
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
                    if (gapMs != null)
                      Expanded(
                        child: _Readout(
                          label: strings.lapPlaybackGap,
                          value: LapTime.fromMilliseconds(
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
                    PlaybackSpeedChip(
                      speed: _speed,
                      onChanged: (double speed) => setState(() {
                        _speed = speed;
                        setPlaybackRate(controller, _realTime, speed);
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                // Capped so the map keeps most of the height; the lanes
                // shrink inside it before they scroll.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: height * 0.4),
                  child: selected.isEmpty
                      ? RlNotice(
                          message: strings.lapPlaybackNoChannels,
                          tone: RlNoticeTone.info,
                        )
                      : PlaybackLanes(
                          channels: selected,
                          values: _values,
                          elapsedS: _relativeElapsedS,
                          gapS: _gapS,
                          progress: controller.value,
                          index: index,
                          fraction: fraction,
                          onScrub: (double value) {
                            controller.stop();
                            setState(
                              () => controller.value = value.clamp(0.0, 1.0),
                            );
                          },
                        ),
                ),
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
              child: FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                // Slower drops to the lower half, so it reads without colour.
                heightFactor:
                    palette.colorSafe &&
                        tones.isNotEmpty &&
                        tones[i] == MiniSectorTone.slower
                    ? 0.5
                    : 1,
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
            ),
          ],
        ],
      ),
    );
  }
}
