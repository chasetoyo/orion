import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/ghost_lap.dart';
import '../../application/lap_analysis.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';
import 'playback_channel_sheet.dart';

/// Speed in whole units, as everywhere else in the app: a tenth of a mph is
/// noise at road speed.
int playbackDecimals(PlaybackChannel channel) =>
    channel.id == PlaybackChannel.speedId ? 0 : channel.decimals;

/// The stretch of a [totalS] long recording a graph shows, in seconds: [spanS]
/// centred on [nowS], held inside both ends. A null [spanS] shows all of it.
(double, double) laneWindow(double totalS, double nowS, double? spanS) {
  if (spanS == null || spanS >= totalS) return (0, totalS);
  final double start = (nowS - spanS / 2).clamp(0, totalS - spanS);
  return (start, start + spanS);
}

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
    super.key,
  });

  /// A second lap, drawn under each channel's line, with the gap to it in a
  /// lane of its own above them. Null draws the one recording.
  final LapComparison? comparison;

  /// How many seconds fit across the lanes, around the playhead. Null fits
  /// the whole recording.
  final double? windowS;

  /// In the driver's order, each with an entry in [values].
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
    final (double startS, double endS) = laneWindow(
      totalS,
      progress * totalS,
      widget.windowS,
    );
    final double shownS = endS - startS;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        void scrubTo(double dx) =>
            onScrub((startS + dx / width * shownS) / totalS);
        // Each lane gives up plot height before the stack has to scroll, so
        // a few channels fit on a short screen without moving anything.
        final double chrome = _LaneBody.chromeHeight(
          MediaQuery.textScalerOf(context),
        );
        final double fitted = constraints.hasBoundedHeight
            ? constraints.maxHeight / channels.length - chrome
            : _LaneBody.maxPlotHeight;
        final double plotHeight = fitted.clamp(
          _LaneBody.minPlotHeight,
          _LaneBody.maxPlotHeight,
        );
        final bool overflows = fitted < _LaneBody.minPlotHeight;
        void dragStart(double dx) {
          _panFromDx = dx;
          _panFromProgress = progress;
          if (shownS >= totalS) scrubTo(dx);
        }

        // Zoomed in, the window recentres as the playhead moves, so a drag
        // pulls the trace along instead of chasing it.
        void dragUpdate(double dx) => shownS >= totalS
            ? scrubTo(dx)
            : onScrub(
                _panFromProgress - (dx - _panFromDx) / width * shownS / totalS,
              );

        final LapComparison? comparison = widget.comparison;
        final (int, double)? otherAt = comparison == null
            ? null
            : LapAnalysis.bracketFor(comparison.atS, progress * totalS);
        return Stack(
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (comparison != null)
                  _LaneBody(
                    label: context.strings.lapPlaybackGap,
                    plotHeight: plotHeight,
                    onTap: scrubTo,
                    onDragStart: dragStart,
                    onDragUpdate: dragUpdate,
                    painter: _GapPainter(
                      gapMs: comparison.gapMs,
                      elapsedS: elapsedS,
                      startS: startS,
                      endS: endS,
                      zero: palette.inkFaint,
                      ahead: palette.success,
                      behind: palette.danger,
                    ),
                  ),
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
                        _Lane(
                          key: ValueKey<String>(channels[i].id),
                          position: i,
                          channel: channels[i],
                          values: values[channels[i].id]!,
                          elapsedS: elapsedS,
                          gapS: gapS,
                          units: units,
                          plotHeight: plotHeight,
                          now: _valueAt(
                            values[channels[i].id]!,
                            index,
                            fraction,
                          ),
                          startS: startS,
                          endS: endS,
                          onTap: scrubTo,
                          comparison: comparison,
                          otherNow: switch ((
                            otherAt,
                            comparison?.ghost.values[channels[i].id],
                          )) {
                            (
                              (final int at, final double t),
                              final List<double?> v,
                            ) =>
                              _valueAt(v, at, t),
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
double? _valueAt(List<double?> values, int index, double fraction) {
  final int next = index + 1 < values.length ? index + 1 : index;
  final double? a = values[index];
  final double? b = values[next];
  if (a == null || b == null) return fraction < 0.5 ? a ?? b : b ?? a;
  return a + (b - a) * fraction;
}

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
    this.comparison,
    this.otherNow,
    super.key,
  });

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
    final Color color = playbackChannelColor(palette, channel.id);
    String shown(double value) => channel
        .displayValue(value, units)
        .toStringAsFixed(playbackDecimals(channel));
    final TextStyle figure = AppTypography.numeric(
      size: _LaneBody.labelSize,
      color: palette.ink,
      weight: FontWeight.w400,
    ).copyWith(letterSpacing: 0, height: _LaneBody.labelLineHeight);
    // A hold anywhere lifts the lane. The delay is what lets a quick
    // horizontal drag on the plot claim the gesture first and scrub.
    return ReorderableDelayedDragStartListener(
      index: position,
      child: Semantics(
        hint: strings.playbackMoveChannel(channel.label),
        child: _LaneBody(
          label: channel.label,
          color: color,
          reading: TextSpan(
            text: now == null ? strings.gpsValueUnknown : shown(now!),
            style: figure,
            children: <InlineSpan>[
              if (otherNow case final double other)
                TextSpan(
                  text: ' / ${shown(other)}',
                  style: TextStyle(color: palette.inkMuted),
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
          painter: _LanePainter(
            channel: channel,
            startS: startS,
            endS: endS,
            values: values,
            elapsedS: elapsedS,
            gapS: gapS,
            color: color,
            comparison: comparison,
            otherColor: palette.inkMuted,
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
  });

  static const double minPlotHeight = 28;
  static const double maxPlotHeight = 44;
  static const double labelSize = 13;
  static const double labelLineHeight = 1.3;
  static const double _padding = AppSpacing.xs + AppSpacing.xxs;

  /// Everything in a lane but its plot: padding, label row, gap, divider.
  static double chromeHeight(TextScaler scaler) =>
      _padding * 2 +
      scaler.scale(labelSize) * labelLineHeight +
      AppSpacing.xxs +
      1;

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
    return Container(
      padding: const EdgeInsets.symmetric(vertical: _padding),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.surfaceRaised)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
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
                  style: labelStyle(context).copyWith(color: palette.inkMuted),
                ),
              ),
              if (reading case final InlineSpan reading) Text.rich(reading),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails d) => onTap(d.localPosition.dx),
            onHorizontalDragStart: (DragStartDetails d) =>
                onDragStart(d.localPosition.dx),
            onHorizontalDragUpdate: (DragUpdateDetails d) =>
                onDragUpdate(d.localPosition.dx),
            child: SizedBox(
              height: plotHeight,
              child: CustomPaint(painter: painter),
            ),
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

/// A channel against time on its own scale, broken at dropouts.
class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.channel,
    required this.startS,
    required this.endS,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.color,
    required this.otherColor,
    this.comparison,
  });

  /// The lap drawn underneath, on the same scale.
  final LapComparison? comparison;
  final Color otherColor;

  final PlaybackChannel channel;
  final double startS;
  final double endS;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final LapComparison? comparison = this.comparison;
    final List<double?>? other = comparison?.ghost.values[channel.id];
    // Scaled to the whole recording, not the window, so the line keeps its
    // height as the window moves.
    final (double, double)? scale = laneScale(channel, <double?>[
      ...values,
      ...?other,
    ]);
    if (scale == null) return;
    canvas.clipRect(Offset.zero & size);
    if (comparison != null && other != null) {
      canvas.drawPath(
        _line(
          size,
          scale,
          other,
          at: comparison.atS,
          clock: comparison.ghost.elapsedS,
          dropoutS: comparison.dropoutS,
        ),
        _stroke(otherColor, 1.2),
      );
    }
    canvas.drawPath(
      _line(size, scale, values, at: elapsedS, clock: elapsedS, dropoutS: gapS),
      _stroke(color, 1.8),
    );
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round;

  /// [values] drawn at the moments [at], broken where the recording's own
  /// [clock] skips more than [dropoutS] and wherever there is no reading.
  Path _line(
    Size size,
    (double, double) scale,
    List<double?> values, {
    required List<double> at,
    required List<double> clock,
    required double dropoutS,
  }) {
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
      old.comparison != comparison ||
      old.startS != startS ||
      old.endS != endS ||
      old.color != color;
}

/// The gap to the compared lap: above the zero line and red while behind,
/// below it and green while ahead.
class _GapPainter extends CustomPainter {
  const _GapPainter({
    required this.gapMs,
    required this.elapsedS,
    required this.startS,
    required this.endS,
    required this.zero,
    required this.ahead,
    required this.behind,
  });

  final List<double> gapMs;
  final List<double> elapsedS;
  final double startS;
  final double endS;
  final Color zero;
  final Color ahead;
  final Color behind;

  /// The least the lane spans either side of zero, so a dead heat draws flat.
  static const double _minExtentMs = 100;

  @override
  void paint(Canvas canvas, Size size) {
    final double extent = gapMs.fold(
      _minExtentMs,
      (double most, double ms) => math.max(most, ms.abs()),
    );
    final double middle = size.height / 2;
    final Path path = Path();
    for (int i = 0; i < gapMs.length; i++) {
      final double x = (elapsedS[i] - startS) / (endS - startS) * size.width;
      final double y = middle - gapMs[i] / extent * (middle - 2);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas
      ..clipRect(Offset.zero & size)
      ..drawLine(
        Offset(0, middle),
        Offset(size.width, middle),
        Paint()..color = zero,
      );
    for (final (Rect half, Color color) in <(Rect, Color)>[
      (Rect.fromLTRB(0, 0, size.width, middle), behind),
      (Rect.fromLTRB(0, middle, size.width, size.height), ahead),
    ]) {
      canvas
        ..save()
        ..clipRect(half)
        ..drawPath(path, _LanePainter._stroke(color, 1.8))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_GapPainter old) =>
      old.gapMs != gapMs ||
      old.startS != startS ||
      old.endS != endS ||
      old.ahead != ahead ||
      old.behind != behind;
}
