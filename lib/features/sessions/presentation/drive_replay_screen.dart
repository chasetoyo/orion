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
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_trace.dart';
import '../application/lap_analysis.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/sessions_providers.dart';
import 'widgets/drive_route_mark.dart';
import 'widgets/playback_channel_sheet.dart';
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
      for (final String id in <String>[...selectedIds, ?mapChannelId])
        for (final PlaybackChannel c in available)
          if (c.id == id) c.traceId,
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
  /// Played this many times faster than it was driven, so half an hour on
  /// the road takes a minute and a half to watch rather than half an hour.
  static const double _speedUp = 20;

  late final AnimationController _controller;
  late List<Offset> _points;
  late double _gapS;

  /// Metres driven by each point, for the distance over the scrubber. The
  /// trace has no distance of its own on a free drive.
  late List<double> _metres;

  @override
  void initState() {
    super.initState();
    _derive();
    _controller = AnimationController(vsync: this, duration: _duration());
  }

  /// A refetch for a changed selection is a new downsample with its own
  /// points, so everything indexed by point is rebuilt. The playhead keeps its
  /// place as a fraction of the drive.
  @override
  void didUpdateWidget(_Replay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trace != widget.trace) {
      _derive();
      _controller.duration = _duration();
    }
  }

  Duration _duration() {
    final double total = widget.trace.elapsedS.last;
    return Duration(
      milliseconds: total <= 0 ? 1000 : (total * 1000 / _speedUp).round(),
    );
  }

  void _derive() {
    _gapS = dropoutGapS(widget.trace.elapsedS);
    _points = projectRoute(widget.trace.positions) ?? const <Offset>[];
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
    // Only channels this trace carries: a lane just added has none until its
    // refetch lands.
    final List<PlaybackChannel> plotted = <PlaybackChannel>[
      for (final PlaybackChannel c in widget.available)
        if (trace.values.containsKey(c.id)) c,
    ];
    final List<PlaybackChannel> selected = <PlaybackChannel>[
      for (final String id in selectedIds)
        ...plotted.where((PlaybackChannel c) => c.id == id),
    ];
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
        final double metresNow = _lerp(_metres, index, fraction);
        final Distance distance = Distance.fromMetres(metresNow);

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.md - AppSpacing.xxs,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            _Map(
              points: _points,
              trace: trace,
              gapS: _gapS,
              overlay: overlay,
              index: index,
              fraction: fraction,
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
                      _controller.isAnimating ? RlGlyphs.pause : RlGlyphs.play,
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
                            semanticLabel: strings.freeDriveReplayTimelineLabel,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md - AppSpacing.xxs),
            if (selected.isEmpty)
              RlNotice(
                message: strings.lapPlaybackNoChannels,
                tone: RlNoticeTone.info,
              )
            else
              _Lanes(
                trace: trace,
                channels: selected,
                gapS: _gapS,
                progress: _controller.value,
                index: index,
                fraction: fraction,
                onScrub: _scrubTo,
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
                children: <Widget>[Text(_endClock(0)), Text(_endClock(totalS))],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The ends of the timeline, to the minute.
  String _endClock(double seconds) {
    final DateTime? start = widget.startedAt;
    if (start == null) return _clock(seconds);
    return DateFormatting.clockTime(
      start.add(Duration(milliseconds: (seconds * 1000).round())),
      context.strings.localeName,
    );
  }
}

/// Speed in whole units, as everywhere else in the app: a tenth of a mph is
/// noise at road speed.
int _decimals(PlaybackChannel channel) =>
    channel.id == PlaybackChannel.speedId ? 0 : channel.decimals;

double _lerp(List<double> values, int index, double fraction) {
  final int next = index + 1 < values.length ? index + 1 : index;
  return values[index] + (values[next] - values[index]) * fraction;
}

/// A channel's value at the playhead; across a missing reading, the nearer
/// side, or null when neither has one.
double? _valueAt(List<double?> values, int index, double fraction) {
  final int next = index + 1 < values.length ? index + 1 : index;
  final double? a = values[index];
  final double? b = values[next];
  if (a == null || b == null) return fraction < 0.5 ? a ?? b : b ?? a;
  return a + (b - a) * fraction;
}

/// The route with the car on it, painted by the overlay channel, and that
/// channel's scale along the bottom.
class _Map extends StatelessWidget {
  const _Map({
    required this.points,
    required this.trace,
    required this.gapS,
    required this.overlay,
    required this.index,
    required this.fraction,
  });

  final List<Offset> points;
  final DriveTrace trace;
  final double gapS;
  final PlaybackChannel? overlay;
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

    return SizedBox(
      height: 300,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        child: ColoredBox(
          color: palette.surface,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: DriveRoutePainter(
                    points: points,
                    elapsedS: trace.elapsedS,
                    maxGapS: gapS,
                    padding: 30,
                    halo: palette.surfaceRaised,
                    line: palette.inkFaint.withValues(alpha: 0.45),
                    lineWidth: 3,
                    mark: palette.ink,
                    background: palette.surface,
                    pointColors: colors,
                    carIndex: index,
                    carFraction: fraction,
                    car: palette.accent,
                  ),
                ),
              ),
              if (overlay case final PlaybackChannel channel)
                Positioned(
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  bottom: AppSpacing.md - AppSpacing.xxs,
                  child: _Legend(channel: channel, peak: peak),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.channel, required this.peak});

  final PlaybackChannel channel;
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
          '${peak.toStringAsFixed(_decimals(channel))} ${channel.unit}',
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

/// One lane per channel, stacked, under a playhead that runs through all of
/// them. Separate lanes rather than one shared chart: each channel keeps its
/// own scale, and three lines in one box tangle into one.
class _Lanes extends StatelessWidget {
  const _Lanes({
    required this.trace,
    required this.channels,
    required this.gapS,
    required this.progress,
    required this.index,
    required this.fraction,
    required this.onScrub,
  });

  final DriveTrace trace;
  final List<PlaybackChannel> channels;
  final double gapS;
  final double progress;
  final int index;
  final double fraction;
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        void scrub(Offset local) => onScrub(local.dx / width);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (TapDownDetails d) => scrub(d.localPosition),
          onHorizontalDragStart: (DragStartDetails d) => scrub(d.localPosition),
          onHorizontalDragUpdate: (DragUpdateDetails d) =>
              scrub(d.localPosition),
          child: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  for (final PlaybackChannel channel in channels)
                    _Lane(
                      key: ValueKey<String>(channel.id),
                      channel: channel,
                      values: trace.values[channel.id]!,
                      elapsedS: trace.elapsedS,
                      gapS: gapS,
                      now: _valueAt(trace.values[channel.id]!, index, fraction),
                    ),
                ],
              ),
              Positioned(
                top: 0,
                bottom: 0,
                left: (progress.clamp(0.0, 1.0) * width).clamp(0, width - 1),
                child: Container(width: 1, color: palette.accent),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Lane extends StatelessWidget {
  const _Lane({
    required this.channel,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.now,
    super.key,
  });

  final PlaybackChannel channel;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final double? now;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color color = driveChannelColor(palette, channel.id);
    final TextStyle small = context.typography.bodySmall!.copyWith(
      fontSize: 13,
      height: 1.3,
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xs + AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.surfaceRaised)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
              const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
              Expanded(
                child: Text(
                  channel.label,
                  style: small.copyWith(color: palette.inkMuted),
                ),
              ),
              Text.rich(
                TextSpan(
                  text:
                      now?.toStringAsFixed(_decimals(channel)) ??
                      context.strings.gpsValueUnknown,
                  style: AppTypography.numeric(
                    size: 13,
                    color: palette.ink,
                    weight: FontWeight.w400,
                  ).copyWith(letterSpacing: 0, height: 1.3),
                  children: <InlineSpan>[
                    TextSpan(
                      text: ' ${channel.unit}',
                      style: small.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          SizedBox(
            height: 44,
            child: CustomPaint(
              painter: _LanePainter(
                values: values,
                elapsedS: elapsedS,
                gapS: gapS,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A channel against time on its own scale, broken at dropouts.
class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.color,
  });

  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    for (final double? v in values) {
      if (v == null) continue;
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    if (lo > hi) return;
    final double span = hi - lo == 0 ? 1 : hi - lo;
    final double total = elapsedS.last == 0 ? 1 : elapsedS.last;
    final Path path = Path();
    // Broken at dropouts and wherever the channel has no reading.
    bool pen = false;
    for (int i = 0; i < values.length; i++) {
      final double? v = values[i];
      if (v == null) {
        pen = false;
        continue;
      }
      final Offset p = Offset(
        elapsedS[i] / total * size.width,
        size.height - 2 - (v - lo) / span * (size.height - 4),
      );
      if (pen && elapsedS[i] - elapsedS[i - 1] <= gapS) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
      }
      pen = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.values != values || old.color != color;
}
