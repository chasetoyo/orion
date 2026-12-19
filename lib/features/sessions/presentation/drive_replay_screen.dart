import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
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
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/sessions_providers.dart';
import 'widgets/lap_line_painter.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/session_title.dart';

/// A whole lap-less drive played back: the route with the car on it, and up
/// to three channel graphs underneath sharing one playhead.
///
/// The lap playback's counterpart for a drive that never crossed a line, so
/// no lap switcher, gap readout or mini-sector strip. It does not auto-play:
/// a drive is tens of minutes long, not one lap.
class DriveReplayScreen extends ConsumerWidget {
  const DriveReplayScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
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
    final AsyncValue<DriveTrace> trace = ref.watch(
      driveTraceProvider(sessionId),
    );
    final List<PlaybackChannel> available =
        trace.valueOrNull?.channels ?? const <PlaybackChannel>[];

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.freeDriveReplayTitle,
        eyebrow: session == null ? null : sessionTitle(session, strings),
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const Icon(Icons.tune_rounded, size: 20),
            semanticLabel: strings.lapPlaybackChannels,
            onPressed: available.isEmpty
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
        AsyncLoading<DriveTrace>() => const SizedBox.shrink(),
        AsyncError<DriveTrace>(:final Object error) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        AsyncData<DriveTrace>(:final DriveTrace value)
            when value.positions.length >= 2 =>
          _Replay(trace: value),
        _ => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.freeDriveReplayEmptyTitle,
          message: strings.freeDriveReplayEmptyBody,
        ),
      },
    );
  }
}

class _Replay extends ConsumerStatefulWidget {
  const _Replay({required this.trace});

  final DriveTrace trace;

  @override
  ConsumerState<_Replay> createState() => _ReplayState();
}

class _ReplayState extends ConsumerState<_Replay>
    with SingleTickerProviderStateMixin {
  /// Played this many times faster than it was driven, so half an hour on
  /// the road takes a minute and a half to watch rather than half an hour.
  static const double _speedUp = 20;

  late final AnimationController _controller;
  late final List<Offset> _points;
  late final double _gapS = dropoutGapS(widget.trace.elapsedS);

  @override
  void initState() {
    super.initState();
    final TrackProjection? projection = TrackProjection.forPoints(
      widget.trace.positions,
    );
    _points = projection == null
        ? const <Offset>[]
        : <Offset>[
            for (final GeoPoint p in widget.trace.positions)
              projection.project(p),
          ];
    final double total = widget.trace.elapsedS.last;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: total <= 0 ? 1000 : (total * 1000 / _speedUp).round(),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DriveTrace trace = widget.trace;
    final List<PlaybackChannel> available = trace.channels;
    final List<String> selectedIds = ref.watch(
      playbackChannelsControllerProvider,
    );
    final String? mapChannelId = ref.watch(playbackMapChannelProvider);
    final List<PlaybackChannel> selected = <PlaybackChannel>[
      for (final PlaybackChannel channel in available)
        if (selectedIds.contains(channel.id)) channel,
    ];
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
        // The chart spaces points evenly by index, not by time, so its
        // playhead is the point position; the two differ across a dropout.
        final double chartProgress =
            (index + fraction) / (trace.elapsedS.length - 1);

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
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
                  child: CustomPaint(
                    painter: LapLinePainter(
                      points: _points,
                      relativeElapsedS: trace.elapsedS,
                      miniSectorIndexForPoint: const <int>[],
                      tones: const <MiniSectorTone>[],
                      liveElapsedS: liveS,
                      lineColorFor: (MiniSectorTone _) => palette.inkFaint,
                      neutralColor: palette.inkFaint,
                      carColor: palette.accent,
                      pointColors: _overlayColors(palette, mapChannelId),
                      maxGapS: _gapS,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                RlIconButton(
                  icon: Icon(
                    _controller.isAnimating
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: palette.ink,
                  ),
                  semanticLabel: _controller.isAnimating
                      ? strings.lapPlaybackPause
                      : strings.lapPlaybackPlay,
                  onPressed: _togglePlayback,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: RlScrubber(
                    progress: _controller.value,
                    onScrubStart: _controller.stop,
                    onScrub: (double value) =>
                        setState(() => _controller.value = value),
                    onScrubEnd: () {},
                    semanticLabel: strings.freeDriveReplayTimelineLabel,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  LapTime.fromMilliseconds((liveS * 1000).round()).label,
                  style: AppTypography.numeric(
                    size: 14,
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (selected.isEmpty)
              RlNotice(
                message: strings.lapPlaybackNoChannels,
                tone: RlNoticeTone.info,
              )
            else ...<Widget>[
              _Readouts(
                channels: selected,
                values: <double>[
                  for (final PlaybackChannel channel in selected)
                    _valueAt(trace.values[channel.id]!, index, fraction),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 200,
                child: RlChannelChart(
                  progress: chartProgress,
                  series: <RlChannelSeries>[
                    for (int i = 0; i < selected.length; i++)
                      RlChannelSeries(
                        label: selected[i].label,
                        values: trace.values[selected[i].id]!,
                        color: palette
                            .channelSeries[i % palette.channelSeries.length],
                        decimals: selected[i].decimals,
                      ),
                  ],
                  onScrub: (double value) {
                    _controller.stop();
                    setState(() => _controller.value = _timeFractionAt(value));
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// The playhead time for a position along the chart's evenly spaced points.
  double _timeFractionAt(double chartFraction) {
    final List<double> times = widget.trace.elapsedS;
    final double total = times.last;
    if (total <= 0) return 0;
    final double at = chartFraction * (times.length - 1);
    final int i = at.floor().clamp(0, times.length - 2);
    final double t = times[i] + (times[i + 1] - times[i]) * (at - i);
    return (t / total).clamp(0.0, 1.0);
  }

  static double _valueAt(List<double> values, int index, double fraction) =>
      values[index] + (values[index + 1] - values[index]) * fraction;

  /// One colour per point for the channel painting the map, scaled to its
  /// own range across the drive, or null for a plain line. Same rule as the
  /// lap playback, so a channel reads the same on both maps.
  List<Color>? _overlayColors(AppPalette palette, String? channelId) {
    final List<double>? values = widget.trace.values[channelId];
    if (values == null || values.isEmpty) return null;
    double min = double.infinity;
    double max = double.negativeInfinity;
    for (final double v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    final double span = max - min;
    return <Color>[
      for (final double v in values)
        span == 0
            ? palette.inkFaint
            : Color.lerp(
                palette.channelRampCool,
                palette.channelRampHot,
                (v - min) / span,
              )!,
    ];
  }
}

/// The chosen channels at the playhead, colour-matched to their traces.
class _Readouts extends StatelessWidget {
  const _Readouts({required this.channels, required this.values});

  final List<PlaybackChannel> channels;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        for (int i = 0; i < channels.length; i++)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                strings.lapPlaybackChannelValue(
                  values[i].toStringAsFixed(channels[i].decimals),
                  ' ${channels[i].unit}',
                ),
                style: AppTypography.numeric(
                  size: 18,
                  color:
                      palette.channelSeries[i % palette.channelSeries.length],
                ),
              ),
              Text(
                channels[i].label,
                style: context.typography.labelSmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
