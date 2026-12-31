import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/ghost_lap.dart';
import '../../application/lap_analysis.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';
import '../../application/playback_lap.dart';
import 'lane_guide.dart';
import 'playback_channel_sheet.dart';
import 'turn_panel.dart';

/// Speed in whole units, as everywhere else in the app: a tenth of a mph is
/// noise at road speed.
int playbackDecimals(PlaybackChannel channel) =>
    channel.id == PlaybackChannel.speedId ? 0 : channel.decimals;

/// [value] as printed: in the driver's units, without naming them.
String playbackReading(
  PlaybackChannel channel,
  double value,
  UnitSystem units,
) => channel
    .displayValue(value, units)
    .toStringAsFixed(playbackDecimals(channel));

/// The stretch of a [totalS] long recording a graph shows, in seconds: [spanS]
/// centred on [nowS], held inside both ends. A null [spanS] shows all of it.
///
/// Where the car [runsFrom] another lap, or [runsOn] into one, the window may
/// pass that end by [overrun] of what it takes to keep the car in the middle.
(double, double) laneWindow(
  double totalS,
  double nowS,
  double? spanS, {
  bool runsFrom = false,
  bool runsOn = false,
  double overrun = 1,
}) {
  if (spanS == null || spanS >= totalS) return (0, totalS);
  final double past = spanS / 2 * overrun;
  final double start = (nowS - spanS / 2).clamp(
    runsFrom ? -past : 0,
    totalS - spanS + (runsOn ? past : 0),
  );
  return (start, start + spanS);
}

/// A lap driven straight before or after the one in the lanes, to carry their
/// lines over the start line.
typedef LaneNeighbour = ({PlaybackLap lap, LapComparison? comparison});

/// The values at a lane's bottom and top, never closer than the channel's
/// [PlaybackChannel.minSpan]. Null when there is nothing to draw.
@visibleForTesting
(double, double)? laneScale(PlaybackChannel channel, List<double?> values) {
  double lo = double.infinity;
  double hi = double.negativeInfinity;
  for (final double? v in values) {
    if (v == null || !v.isFinite) continue;
    if (v < lo) lo = v;
    if (v > hi) hi = v;
  }
  if (lo > hi) return null;
  final double least = channel.minSpan(math.max(lo.abs(), hi.abs()));
  final double span = math.max(hi - lo, least == 0 ? 1 : least);
  if (span == hi - lo) return (lo, hi);
  double bottom = (lo + hi - span) / 2;
  // A channel that never goes negative gets no room below zero.
  if (lo >= 0) bottom = math.max(0, bottom);
  return (bottom, bottom + span);
}

/// One lane per channel, stacked, under a playhead that runs through all of
/// them. Shared by lap playback and drive replay.
///
/// Separate lanes rather than one shared chart: each channel keeps its own
/// scale, and three lines in one box tangle into one. The stack is reordered
/// here, by holding a lane until it lifts, because this is where the order is
/// seen.
class PlaybackLanes extends ConsumerStatefulWidget {
  const PlaybackLanes({
    required this.channels,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.progress,
    required this.index,
    required this.fraction,
    required this.onScrub,
    this.windowS,
    this.comparison,
    this.maxPlotHeight = 44,
    this.gapMs,
    this.guide,
    this.ranges = const <String, (double, double)>{},
    this.before,
    this.after,
    this.overrun = 1,
    super.key,
  });

  /// The least each channel's lane spans, by id: the session's own range, so
  /// the scale holds still from lap to lap.
  final Map<String, (double, double)> ranges;

  final LaneNeighbour? before;
  final LaneNeighbour? after;

  /// See [laneWindow]. Less than 1 only on the way in from the whole lap.
  final double overrun;

  /// The gap to the compared lap at the playhead, for [PlaybackChannel.gap].
  final double? gapMs;

  /// The turns to mark, with a scale beside each lane. Null draws the bare
  /// lines from edge to edge.
  final LaneGuide? guide;

  /// The least height [count] lanes can be read at.
  static double minHeight(
    BuildContext context,
    int count, {
    required bool guided,
  }) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return count *
            (_LaneBody.minPlotHeight +
                _LaneBody.chromeHeight(scaler, guided: guided)) +
        (guided ? LaneTurnStrip.heightFor(scaler) : 0);
  }

  /// How tall a lane's plot grows when there is room.
  final double maxPlotHeight;

  /// A second lap, drawn under each channel's line. Null draws the one
  /// recording.
  final LapComparison? comparison;

  /// How many seconds fit across the lanes, around the playhead. Null fits
  /// the whole recording.
  final double? windowS;

  /// In the driver's order, each with an entry in [values] but the gap, which
  /// is only among them with a [comparison].
  final List<PlaybackChannel> channels;
  final Map<String, List<double?>> values;
  final List<double> elapsedS;
  final double gapS;
  final double progress;
  final int index;
  final double fraction;
  final ValueChanged<double> onScrub;

  @override
  ConsumerState<PlaybackLanes> createState() => _PlaybackLanesState();
}

class _PlaybackLanesState extends ConsumerState<PlaybackLanes> {
  /// Where a pan began: the touch's x and the playhead under it.
  double _panFromDx = 0;
  double _panFromProgress = 0;

  @override
  Widget build(BuildContext context) {
    final PlaybackLanes(
      :List<PlaybackChannel> channels,
      :Map<String, List<double?>> values,
      :List<double> elapsedS,
      :double gapS,
      :int index,
      :double fraction,
      :ValueChanged<double> onScrub,
    ) = widget;
    final double progress = widget.progress.clamp(0.0, 1.0);
    final double totalS = elapsedS.last <= 0 ? 1 : elapsedS.last;
    final LaneGuide? guide = widget.guide;
    final (double startS, double endS) = laneWindow(
      totalS,
      progress * totalS,
      widget.windowS,
      runsFrom: widget.before != null,
      runsOn: widget.after != null,
      overrun: widget.overrun,
    );
    final List<_Beside> beside = <_Beside>[
      if (startS < 0)
        if (widget.before case final LaneNeighbour b)
          (of: b, fromS: -b.lap.elapsedS.last),
      if (endS > totalS)
        if (widget.after case final LaneNeighbour a) (of: a, fromS: totalS),
    ];
    final double shownS = endS - startS;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double left = guide == null ? 0 : LaneGuide.left;
        final double width =
            constraints.maxWidth - left - (guide == null ? 0 : LaneGuide.right);
        void scrubTo(double dx) => onScrub(
          (startS + ((dx - left) / width).clamp(0, 1) * shownS) / totalS,
        );
        // The whole recording is on screen, so nothing pans.
        final bool still = shownS >= totalS;
        final LapComparison? comparison = widget.comparison;
        final double? gapMs = comparison == null ? null : widget.gapMs;
        final int laneCount = channels.length;
        // Each lane gives up plot height before the stack has to scroll, so
        // a few channels fit on a short screen without moving anything.
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final double chrome = _LaneBody.chromeHeight(
          scaler,
          guided: guide != null,
        );
        final double strip = guide == null || guide.turns.isEmpty
            ? 0
            : LaneTurnStrip.heightFor(scaler);
        final double spare = constraints.hasBoundedHeight
            ? constraints.maxHeight -
                  strip -
                  laneCount * (chrome + _LaneBody.minPlotHeight)
            : laneCount * (widget.maxPlotHeight - _LaneBody.minPlotHeight);
        // All the same height: which graph matters is the driver's to say.
        final double plotHeight = (_LaneBody.minPlotHeight + spare / laneCount)
            .clamp(_LaneBody.minPlotHeight, widget.maxPlotHeight);
        final bool overflows = spare < 0;
        void dragStart(double dx) {
          _panFromDx = dx;
          _panFromProgress = progress;
          if (still) scrubTo(dx);
        }

        // Zoomed in, the window recentres as the playhead moves, so a drag
        // pulls the trace along instead of chasing it.
        void dragUpdate(double dx) => still
            ? scrubTo(dx)
            : onScrub(
                _panFromProgress - (dx - _panFromDx) / width * shownS / totalS,
              );

        final (int, double)? otherAt = comparison == null
            ? null
            : LapAnalysis.bracketFor(comparison.atS, progress * totalS);
        Widget gapLane(int position) => comparison == null || gapMs == null
            ? const SizedBox.shrink(
                key: ValueKey<String>(PlaybackChannel.gapId),
              )
            : _GapLane(
                key: const ValueKey<String>(PlaybackChannel.gapId),
                position: position,
                comparison: comparison,
                beside: beside,
                elapsedS: elapsedS,
                gapMs: gapMs,
                startS: startS,
                endS: endS,
                plotHeight: plotHeight,
                guide: guide,
                playheadS: progress * totalS,
                onTap: scrubTo,
                onDragStart: dragStart,
                onDragUpdate: dragUpdate,
              );
        return Stack(
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (guide != null && guide.turns.isNotEmpty)
                  LaneTurnStrip(guide: guide, startS: startS, endS: endS),
                Flexible(
                  child: ReorderableListView(
                    shrinkWrap: true,
                    physics: overflows
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.zero,
                    onReorderStart: (_) => AppHaptics.action(),
                    proxyDecorator:
                        (
                          Widget child,
                          int index,
                          Animation<double> animation,
                        ) => _LiftedLane(animation: animation, child: child),
                    onReorderItem: (int from, int to) {
                      final List<String> order = <String>[
                        for (final PlaybackChannel c in channels) c.id,
                      ];
                      order.insert(to, order.removeAt(from));
                      ref
                          .read(playbackChannelsControllerProvider.notifier)
                          .reorder(order);
                    },
                    children: <Widget>[
                      for (int i = 0; i < channels.length; i++)
                        if (channels[i].id == PlaybackChannel.gapId)
                          gapLane(i)
                        else
                          _Lane(
                            key: ValueKey<String>(channels[i].id),
                            position: i,
                            channel: channels[i],
                            values: values[channels[i].id]!,
                            elapsedS: elapsedS,
                            gapS: gapS,
                            units: units,
                            plotHeight: plotHeight,
                            guide: guide,
                            playheadS: progress * totalS,
                            now: laneValueAt(
                              values[channels[i].id]!,
                              index,
                              fraction,
                            ),
                            startS: startS,
                            endS: endS,
                            onTap: scrubTo,
                            comparison: comparison,
                            beside: beside,
                            range: widget.ranges[channels[i].id],
                            otherNow: switch ((
                              otherAt,
                              comparison?.ghost.values[channels[i].id],
                            )) {
                              (
                                (final int at, final double t),
                                final List<double?> v,
                              ) =>
                                laneValueAt(v, at, t),
                              _ => null,
                            },
                            onDragStart: dragStart,
                            onDragUpdate: dragUpdate,
                          ),
                    ],
                  ),
                ),
              ],
            ),
            // With a guide each lane draws its own, clear of the words.
            if (guide == null)
              Positioned(
                top: 0,
                bottom: 0,
                left: ((progress * totalS - startS) / shownS * width).clamp(
                  0,
                  width - 1,
                ),
                child: IgnorePointer(
                  child: Container(width: 1, color: palette.accent),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A channel's value at the playhead; across a missing reading, the nearer
/// side, or null when neither has one.
double? laneValueAt(List<double?> values, int index, double fraction) {
  final int next = index + 1 < values.length ? index + 1 : index;
  final double? a = values[index];
  final double? b = values[next];
  if (a == null || b == null) return fraction < 0.5 ? a ?? b : b ?? a;
  return a + (b - a) * fraction;
}

/// A neighbouring lap, and when it began on this lap's clock.
typedef _Beside = ({LaneNeighbour of, double fromS});

class _Lane extends StatelessWidget {
  const _Lane({
    required this.position,
    required this.channel,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.units,
    required this.plotHeight,
    required this.now,
    required this.startS,
    required this.endS,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.guide,
    required this.playheadS,
    required this.beside,
    required this.range,
    this.comparison,
    this.otherNow,
    super.key,
  });

  final List<_Beside> beside;
  final (double, double)? range;

  final LaneGuide? guide;
  final double playheadS;

  final LapComparison? comparison;

  /// The compared lap's reading at the same place on the track.
  final double? otherNow;

  final int position;
  final double plotHeight;
  final PlaybackChannel channel;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final UnitSystem units;
  final double? now;

  /// The stretch of the recording on screen.
  final double startS;
  final double endS;

  /// Called with the touch's x in the lane. Only the plot scrubs, and only on
  /// a tap's release or a horizontal drag, so holding a lane to lift it never
  /// moves the playhead.
  final ValueChanged<double> onTap;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    // Two laps are told apart by colour, so the channel gives up its own.
    final Color color = comparison == null
        ? playbackChannelColor(palette, channel.id)
        : palette.accent;
    String shown(double value) => playbackReading(channel, value, units);
    final LaneGuide? guide = this.guide;
    final TextStyle figure = AppTypography.numericIn(
      context,
      size: _LaneBody.figureSize(guided: guide != null),
      color: comparison == null ? palette.ink : palette.accent,
      weight: comparison == null && guide == null
          ? FontWeight.w400
          : FontWeight.w700,
    ).copyWith(letterSpacing: 0, height: _LaneBody.labelLineHeight);
    final (double, double)? scale = _scale();
    double? shareOf(double? value) => value == null || scale == null
        ? null
        : (value - scale.$1) / (scale.$2 - scale.$1);
    // A hold anywhere lifts the lane. The delay is what lets a quick
    // horizontal drag on the plot claim the gesture first and scrub.
    return ReorderableDelayedDragStartListener(
      index: position,
      child: Semantics(
        hint: strings.playbackMoveChannel(channel.title),
        child: _LaneBody(
          label: channel.name,
          color: comparison == null ? color : null,
          reading: TextSpan(
            text: now == null ? strings.gpsValueUnknown : shown(now!),
            style: figure,
            children: <InlineSpan>[
              if (otherNow case final double other)
                TextSpan(
                  text: '  ${shown(other)}',
                  style: TextStyle(color: palette.compareLap),
                ),
              if (channel.unitFor(units).isNotEmpty)
                TextSpan(
                  text: ' ${channel.unitFor(units)}',
                  style: _LaneBody.labelStyle(
                    context,
                  ).copyWith(color: palette.inkMuted),
                ),
            ],
          ),
          plotHeight: plotHeight,
          onTap: onTap,
          onDragStart: onDragStart,
          onDragUpdate: onDragUpdate,
          backdrop: guide == null || scale == null
              ? null
              : LaneBackdropPainter.of(
                  context,
                  guide: guide,
                  startS: startS,
                  endS: endS,
                  low: channel.displayValue(scale.$1, units),
                  high: channel.displayValue(scale.$2, units),
                ),
          playhead: guide == null
              ? null
              : LanePlayheadPainter(
                  share: (playheadS - startS) / (endS - startS),
                  ink: palette.ink,
                  ring: palette.canvas,
                  dots: <LaneDot>[
                    if (shareOf(otherNow) case final double at)
                      (at: at, color: palette.compareLap),
                    if (shareOf(now) case final double at)
                      (at: at, color: color),
                  ],
                ),
          painter: _LanePainter(
            channel: channel,
            scale: scale,
            width: guide == null ? 1.5 : 2,
            startS: startS,
            endS: endS,
            values: values,
            elapsedS: elapsedS,
            gapS: gapS,
            color: color,
            comparison: comparison,
            beside: beside,
            otherColor: palette.compareLap,
          ),
        ),
      ),
    );
  }

  /// Fitted to the whole recording, so the line keeps its height as a window
  /// moves over it.
  (double, double)? _scale() => laneScale(channel, <double?>[
    if (range case (final double low, final double high)) ...<double>[
      low,
      high,
    ],
    ...values,
    ...?comparison?.ghost.values[channel.id],
  ]);
}

/// The gap to the compared lap: level where the two are matched, climbing red
/// where time is being lost and falling green where it is won back.
class _GapLane extends StatelessWidget {
  const _GapLane({
    required this.position,
    required this.comparison,
    required this.beside,
    required this.elapsedS,
    required this.gapMs,
    required this.startS,
    required this.endS,
    required this.plotHeight,
    required this.guide,
    required this.playheadS,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    super.key,
  });

  final int position;
  final LapComparison comparison;
  final List<_Beside> beside;
  final List<double> elapsedS;
  final double gapMs;
  final double startS;
  final double endS;
  final double plotHeight;
  final LaneGuide? guide;
  final double playheadS;
  final ValueChanged<double> onTap;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final LaneGuide? guide = this.guide;
    final (double low, double high) = _GapPainter.scaleOf(<LapComparison>[
      comparison,
      for (final _Beside b in beside) ?b.of.comparison,
    ]);
    return ReorderableDelayedDragStartListener(
      index: position,
      child: Semantics(
        hint: context.strings.playbackMoveChannel(
          context.strings.lapPlaybackGap,
        ),
        child: _LaneBody(
          label: context.strings.lapPlaybackGap,
          reading: TextSpan(
            text: LapTime.fromMilliseconds(
              gapMs.round(),
            ).deltaLabel(const LapTime.zero()),
            style: AppTypography.numericIn(
              context,
              size: _LaneBody.figureSize(guided: guide != null),
              color: deltaInk(palette, gapMs),
            ).copyWith(letterSpacing: 0, height: _LaneBody.labelLineHeight),
            children: <InlineSpan>[
              TextSpan(
                text: ' ${context.strings.unitSecondsShort}',
                style: _LaneBody.labelStyle(
                  context,
                ).copyWith(color: palette.inkMuted),
              ),
            ],
          ),
          plotHeight: plotHeight,
          backdrop: guide == null
              ? null
              : LaneBackdropPainter.of(
                  context,
                  guide: guide,
                  startS: startS,
                  endS: endS,
                  low: low / 1000,
                  high: high / 1000,
                  signed: true,
                ),
          playhead: guide == null
              ? null
              : LanePlayheadPainter(
                  share: (playheadS - startS) / (endS - startS),
                  ink: palette.ink,
                  ring: palette.canvas,
                  dots: const <LaneDot>[],
                ),
          onTap: onTap,
          onDragStart: onDragStart,
          onDragUpdate: onDragUpdate,
          painter: _GapPainter(
            comparison: comparison,
            beside: beside,
            low: low,
            high: high,
            elapsedS: elapsedS,
            startS: startS,
            endS: endS,
            lost: palette.danger,
            gained: palette.success,
            level: palette.inkFaint,
          ),
        ),
      ),
    );
  }
}

/// A lane's label row over its plot, and the scrubbing on it.
class _LaneBody extends StatelessWidget {
  const _LaneBody({
    required this.label,
    required this.plotHeight,
    required this.painter,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    this.color,
    this.reading,
    this.backdrop,
    this.playhead,
  });

  /// The turns and the scale, behind the line, and the playhead over it. Both
  /// null without a guide.
  final CustomPainter? backdrop;
  final CustomPainter? playhead;

  static const double minPlotHeight = 28;
  static const double labelSize = 13;
  static const double labelLineHeight = 1.3;
  static const double _padding = AppSpacing.xs + AppSpacing.xxs;

  /// Everything in a lane but its plot: padding, label row, gap, divider.
  static double chromeHeight(TextScaler scaler, {required bool guided}) =>
      _padding * 2 +
      scaler.scale(figureSize(guided: guided)) * labelLineHeight +
      AppSpacing.xxs +
      1;

  /// Beside a scale the reading is the headline, not a caption.
  static double figureSize({required bool guided}) => guided ? 16 : labelSize;

  static TextStyle labelStyle(BuildContext context) => context
      .typography
      .bodySmall!
      .copyWith(fontSize: labelSize, height: labelLineHeight);

  final String label;

  /// The line's colour, for the swatch by the label. Null draws none.
  final Color? color;

  /// The value at the playhead.
  final InlineSpan? reading;
  final double plotHeight;
  final CustomPainter painter;
  final ValueChanged<double> onTap;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final CustomPainter? backdrop = this.backdrop;
    final CustomPainter? playhead = this.playhead;
    final bool guided = playhead != null;
    Widget plot = CustomPaint(painter: painter);
    if (guided) {
      plot = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Only the playhead moves from frame to frame.
          RepaintBoundary(
            child: CustomPaint(
              painter: backdrop,
              child: Padding(
                padding: const EdgeInsets.only(
                  left: LaneGuide.left,
                  right: LaneGuide.right,
                ),
                child: SizedBox.expand(child: plot),
              ),
            ),
          ),
          CustomPaint(painter: playhead),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: _padding),
      decoration: guided
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.surfaceRaised)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: guided ? AppSpacing.gutter : 0,
            ),
            child: Row(
              children: <Widget>[
                if (color != null) ...<Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: guided ? 1 : null,
                    overflow: guided ? TextOverflow.ellipsis : null,
                    style: labelStyle(context).copyWith(
                      color: guided ? palette.ink : palette.inkMuted,
                      fontWeight: guided ? FontWeight.w600 : null,
                    ),
                  ),
                ),
                if (reading case final InlineSpan reading) Text.rich(reading),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails d) => onTap(d.localPosition.dx),
            onHorizontalDragStart: (DragStartDetails d) =>
                onDragStart(d.localPosition.dx),
            onHorizontalDragUpdate: (DragUpdateDetails d) =>
                onDragUpdate(d.localPosition.dx),
            child: SizedBox(height: plotHeight, child: plot),
          ),
        ],
      ),
    );
  }
}

/// The lane while it is held: lifted off the stack, a touch larger and
/// shadowed, the way a held row lifts on iOS.
class _LiftedLane extends StatelessWidget {
  const _LiftedLane({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeOut.transform(animation.value);
        return Transform.scale(
          scale: 1 + 0.03 * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surfaceRaised,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.md),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: palette.glassShadow.withValues(
                    alpha: palette.glassShadow.a * t,
                  ),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _GapPainter extends CustomPainter {
  const _GapPainter({
    required this.comparison,
    required this.beside,
    required this.low,
    required this.high,
    required this.elapsedS,
    required this.startS,
    required this.endS,
    required this.lost,
    required this.gained,
    required this.level,
  });

  final LapComparison comparison;
  final List<_Beside> beside;

  /// The gaps at the bottom and top.
  final double low;
  final double high;
  final List<double> elapsedS;
  final double startS;
  final double endS;
  final Color lost;
  final Color gained;
  final Color level;

  /// The least a lane spans, so two even laps are not drawn as a storm.
  static const double _minSpanMs = 200;

  /// The gaps at the bottom and top, level always between them.
  static (double, double) scaleOf(List<LapComparison> comparisons) {
    double lo = 0;
    double hi = 0;
    for (final LapComparison comparison in comparisons) {
      for (final double g in comparison.gapMs) {
        lo = math.min(lo, g);
        hi = math.max(hi, g);
      }
    }
    final double span = math.max(hi - lo, _minSpanMs);
    lo = (lo + hi - span) / 2;
    return (lo, lo + span);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double span = high - low;
    double y(double gap) =>
        size.height - 2 - (gap - low) / span * (size.height - 4);

    canvas.clipRect(Offset.zero & size);
    final Paint dash = Paint()..color = level;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawRect(Rect.fromLTWH(x, y(0) - 0.5, 3, 1), dash);
    }
    final Path losing = Path();
    final Path gaining = Path();
    final Path behind = Path();
    final Path ahead = Path();
    void trace(LapComparison comparison, List<double> elapsedS, double fromS) {
      final double startS = this.startS - fromS;
      final double endS = this.endS - fromS;
      for (int i = 0; i + 1 < elapsedS.length; i++) {
        if (elapsedS[i + 1] < startS) continue;
        if (elapsedS[i] > endS) break;
        double x(int at) =>
            (elapsedS[at] - startS) / (endS - startS) * size.width;
        final double from = comparison.gapMs[i];
        final double to = comparison.gapMs[i + 1];
        (comparison.losing[i] ? losing : gaining)
          ..moveTo(x(i), y(from))
          ..lineTo(x(i + 1), y(to));
        (from + to > 0 ? behind : ahead)
          ..moveTo(x(i), y(0))
          ..lineTo(x(i), y(from))
          ..lineTo(x(i + 1), y(to))
          ..lineTo(x(i + 1), y(0))
          ..close();
      }
    }

    trace(comparison, elapsedS, 0);
    for (final _Beside b in beside) {
      if (b.of.comparison case final LapComparison c) {
        trace(c, b.of.lap.elapsedS, b.fromS);
      }
    }
    canvas
      // No antialiasing, which would leave a seam between the slices.
      ..drawPath(
        behind,
        Paint()
          ..color = lost.withValues(alpha: 0.24)
          ..isAntiAlias = false,
      )
      ..drawPath(
        ahead,
        Paint()
          ..color = gained.withValues(alpha: 0.24)
          ..isAntiAlias = false,
      )
      ..drawPath(losing, _LanePainter._stroke(lost, 2))
      ..drawPath(gaining, _LanePainter._stroke(gained, 2));
  }

  @override
  bool shouldRepaint(_GapPainter old) =>
      old.comparison != comparison ||
      !listEquals(old.beside, beside) ||
      old.low != low ||
      old.high != high ||
      old.startS != startS ||
      old.endS != endS ||
      old.lost != lost ||
      old.gained != gained;
}

/// A channel against time on its own scale, broken at dropouts.
class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.channel,
    required this.scale,
    required this.width,
    required this.startS,
    required this.endS,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.color,
    required this.otherColor,
    required this.beside,
    this.comparison,
  });

  final List<_Beside> beside;

  /// The lap drawn underneath, on the same scale.
  final LapComparison? comparison;
  final Color otherColor;

  final PlaybackChannel channel;

  /// The values at the bottom and top. Null when there is nothing to draw.
  final (double, double)? scale;
  final double width;
  final double startS;
  final double endS;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final (double, double)? scale = this.scale;
    if (scale == null) return;
    canvas.clipRect(Offset.zero & size);
    void ghost(LapComparison? of, double fromS) {
      final List<double?>? other = of?.ghost.values[channel.id];
      if (of == null || other == null) return;
      canvas.drawPath(
        _line(
          size,
          scale,
          other,
          at: of.atS,
          clock: of.ghost.elapsedS,
          dropoutS: of.dropoutS,
          fromS: fromS,
        ),
        _stroke(otherColor, width),
      );
    }

    void own(
      List<double?> values,
      List<double> at,
      double gapS,
      double fromS,
    ) => canvas.drawPath(
      _line(
        size,
        scale,
        values,
        at: at,
        clock: at,
        dropoutS: gapS,
        fromS: fromS,
      ),
      _stroke(color, width),
    );

    ghost(comparison, 0);
    for (final _Beside b in beside) {
      ghost(b.of.comparison, b.fromS);
    }
    own(values, elapsedS, gapS, 0);
    for (final _Beside b in beside) {
      final PlaybackLap lap = b.of.lap;
      if (lap.values[channel.id] case final List<double?> values) {
        own(values, lap.elapsedS, lap.gapS, b.fromS);
      }
    }
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round;

  /// [values] drawn at the moments [at], broken where the recording's own
  /// [clock] skips more than [dropoutS] and wherever there is no reading.
  /// [fromS] is when that recording began on the lanes' clock.
  Path _line(
    Size size,
    (double, double) scale,
    List<double?> values, {
    required List<double> at,
    required List<double> clock,
    required double dropoutS,
    required double fromS,
  }) {
    final double startS = this.startS - fromS;
    final double endS = this.endS - fromS;
    final (double lo, double hi) = scale;
    final Path path = Path();
    bool pen = false;
    for (int i = 0; i < values.length; i++) {
      // One point past each edge, so the line runs off both sides.
      if (i + 1 < values.length && at[i + 1] < startS) continue;
      if (i > 0 && at[i - 1] > endS) break;
      final double? v = values[i];
      if (v == null || !v.isFinite) {
        pen = false;
        continue;
      }
      final Offset p = Offset(
        (at[i] - startS) / (endS - startS) * size.width,
        size.height - 2 - (v - lo) / (hi - lo) * (size.height - 4),
      );
      if (pen && clock[i] - clock[i - 1] <= dropoutS) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
      }
      pen = true;
    }
    return path;
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.values != values ||
      !listEquals(old.beside, beside) ||
      old.comparison != comparison ||
      old.scale != scale ||
      old.startS != startS ||
      old.endS != endS ||
      old.color != color ||
      old.otherColor != otherColor;
}
