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
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';
import 'playback_channel_sheet.dart';

/// Speed in whole units, as everywhere else in the app: a tenth of a mph is
/// noise at road speed.
int playbackDecimals(PlaybackChannel channel) =>
    channel.id == PlaybackChannel.speedId ? 0 : channel.decimals;

/// One lane per channel, stacked, under a playhead that runs through all of
/// them. Shared by lap playback and drive replay.
///
/// Separate lanes rather than one shared chart: each channel keeps its own
/// scale, and three lines in one box tangle into one. The stack is reordered
/// here, by holding a lane until it lifts, because this is where the order is
/// seen.
class PlaybackLanes extends ConsumerWidget {
  const PlaybackLanes({
    required this.channels,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.progress,
    required this.index,
    required this.fraction,
    required this.onScrub,
    super.key,
  });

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
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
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
        return Stack(
          children: <Widget>[
            ReorderableListView(
              shrinkWrap: true,
              physics: overflows ? null : const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              padding: EdgeInsets.zero,
              onReorderStart: (_) => AppHaptics.action(),
              proxyDecorator:
                  (Widget child, int index, Animation<double> animation) =>
                      _LiftedLane(animation: animation, child: child),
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
                    now: _valueAt(values[channels[i].id]!, index, fraction),
                    onScrub: (double dx) => onScrub(dx / width),
                  ),
              ],
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: (progress.clamp(0.0, 1.0) * width).clamp(0, width - 1),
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
    required this.onScrub,
    super.key,
  });

  final int position;
  final double plotHeight;
  final PlaybackChannel channel;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final UnitSystem units;
  final double? now;

  /// Called with the touch's x in the lane. Only the plot scrubs, and only on
  /// a tap's release or a horizontal drag, so holding a lane to lift it never
  /// moves the playhead.
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    // A hold anywhere lifts the lane. The delay is what lets a quick
    // horizontal drag on the plot claim the gesture first and scrub.
    return ReorderableDelayedDragStartListener(
      index: position,
      child: Semantics(
        hint: strings.playbackMoveChannel(channel.label),
        child: _LaneBody(
          channel: channel,
          values: values,
          elapsedS: elapsedS,
          gapS: gapS,
          units: units,
          plotHeight: plotHeight,
          now: now,
          onScrub: onScrub,
        ),
      ),
    );
  }
}

class _LaneBody extends StatelessWidget {
  const _LaneBody({
    required this.channel,
    required this.values,
    required this.elapsedS,
    required this.gapS,
    required this.units,
    required this.plotHeight,
    required this.now,
    required this.onScrub,
  });

  static const double minPlotHeight = 28;
  static const double maxPlotHeight = 44;
  static const double _labelSize = 13;
  static const double _labelLineHeight = 1.3;
  static const double _padding = AppSpacing.xs + AppSpacing.xxs;

  /// Everything in a lane but its plot: padding, label row, gap, divider.
  static double chromeHeight(TextScaler scaler) =>
      _padding * 2 +
      scaler.scale(_labelSize) * _labelLineHeight +
      AppSpacing.xxs +
      1;

  final double plotHeight;
  final PlaybackChannel channel;
  final List<double?> values;
  final List<double> elapsedS;
  final double gapS;
  final UnitSystem units;
  final double? now;
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Color color = playbackChannelColor(palette, channel.id);
    final TextStyle small = context.typography.bodySmall!.copyWith(
      fontSize: _labelSize,
      height: _labelLineHeight,
    );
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
                  text: now == null
                      ? strings.gpsValueUnknown
                      : channel
                            .displayValue(now!, units)
                            .toStringAsFixed(playbackDecimals(channel)),
                  style: AppTypography.numeric(
                    size: _labelSize,
                    color: palette.ink,
                    weight: FontWeight.w400,
                  ).copyWith(letterSpacing: 0, height: _labelLineHeight),
                  children: <InlineSpan>[
                    if (channel.unitFor(units).isNotEmpty)
                      TextSpan(
                        text: ' ${channel.unitFor(units)}',
                        style: small.copyWith(color: palette.inkMuted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails d) => onScrub(d.localPosition.dx),
            onHorizontalDragStart: (DragStartDetails d) =>
                onScrub(d.localPosition.dx),
            onHorizontalDragUpdate: (DragUpdateDetails d) =>
                onScrub(d.localPosition.dx),
            child: SizedBox(
              height: plotHeight,
              child: CustomPaint(
                painter: _LanePainter(
                  values: values,
                  elapsedS: elapsedS,
                  gapS: gapS,
                  color: color,
                ),
              ),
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
      if (v == null || !v.isFinite) continue;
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
      if (v == null || !v.isFinite) {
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
