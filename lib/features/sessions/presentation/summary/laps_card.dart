import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/lap_analysis.dart';
import '../../application/lap_scale.dart';
import '../../application/sessions_providers.dart';
import 'summary_card.dart';
import 'summary_loading.dart';
import 'summary_routes.dart';

/// Every lap raced, quicker higher, with the best one named.
class LapsCard extends ConsumerWidget {
  const LapsCard({
    required this.sessionId,
    required this.hasLaps,
    this.awaitingSummary = false,
    super.key,
  });

  final String sessionId;

  /// Whether the summary has a best lap, so there will be laps to draw. Keeps
  /// the card's place while they load.
  final bool hasLaps;

  /// The laps are asked for once the summary is in: an answer saved before it
  /// would be asked for again.
  final bool awaitingSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<StoredLap>> answer = awaitingSummary
        ? const AsyncLoading<List<StoredLap>>()
        : ref.watch(sessionLapsProvider(sessionId));
    final List<StoredLap> laps = answer.valueOrNull ?? const <StoredLap>[];
    final List<StoredLap> raced = <StoredLap>[
      for (final StoredLap lap in laps)
        if (lap.isRaced) lap,
    ];
    if (raced.isEmpty && !(hasLaps && answer.isFirstLoad)) {
      return const SizedBox.shrink();
    }

    final AppStrings strings = context.strings;
    return SummaryCard.next(
      title: strings.summaryLaps,
      route: () => SummaryRoutes.laps(sessionId),
      child: LoadingGraph(
        height: MediaQuery.textScalerOf(
          context,
        ).scale(LapTimeChartPainter.height),
        child: raced.isEmpty
            ? null
            : Semantics(
                label: strings.summaryLapsChartLabel,
                image: true,
                child: CustomPaint(
                  painter: LapTimeChartPainter(
                    laps: <(int, int)>[
                      for (final StoredLap lap in raced)
                        (lap.lapNumber, lap.durationMs!),
                    ],
                    bestLap: LapAnalysis.bestAndWorstLap(laps).best?.lapNumber,
                    axisTitle: strings.summaryLapAxis,
                    palette: context.palette,
                    text: AppTypography.numericIn(
                      context,
                      size: 13,
                      color: context.palette.ink,
                    ).copyWith(letterSpacing: 0),
                    scaler: MediaQuery.textScalerOf(context),
                    direction: Directionality.of(context),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Lap times over a time axis and a row of lap numbers.
class LapTimeChartPainter extends CustomPainter {
  const LapTimeChartPainter({
    required this.laps,
    required this.bestLap,
    required this.axisTitle,
    required this.palette,
    required this.text,
    required this.scaler,
    required this.direction,
  });

  static const double height = 196;

  /// Lap number and milliseconds, in lap order.
  final List<(int number, int ms)> laps;
  final int? bestLap;
  final String axisTitle;
  final AppPalette palette;

  /// The figures' style, which each label resizes and tints.
  final TextStyle text;
  final TextScaler scaler;
  final TextDirection direction;

  static const double _dot = 5;
  static const double _bestDot = 7;

  /// Between two gridlines, in milliseconds. The first that needs no more than
  /// [_maxLines] is used.
  static const List<int> _steps = <int>[
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    15000,
    30000,
    60000,
  ];
  static const int _maxLines = 4;

  /// How much time the plot covers, and whether a lap falls outside it.
  ///
  /// A slow lap is drawn where it belongs while the rest stay readable. One
  /// spent in the pits would flatten them all, so that one is pinned.
  @visibleForTesting
  static (int span, bool pinned) scaleOf(List<int> times) {
    final int fastest = times.reduce(math.min);
    final int whole = times.reduce(math.max) - fastest;
    // Laps to the same millisecond still need a height to sit in.
    final int usual = math.max(slowestInScale(times) - fastest, 100);
    return whole <= usual * _stretch
        ? (math.max(whole, usual), false)
        : (usual, true);
  }

  static const double _stretch = 2.5;

  /// Whole gridline times from [fastest] to [slowest].
  @visibleForTesting
  static List<int> gridTimes(int fastest, int slowest) {
    List<int> between(int step) => <int>[
      for (int t = (fastest / step).ceil() * step; t <= slowest; t += step) t,
    ];
    for (final int step in _steps) {
      if ((slowest - fastest) / step < _maxLines) {
        final List<int> times = between(step);
        if (times.length <= _maxLines) return times;
      }
    }
    return between(((slowest - fastest) / _maxLines / 60000).ceil() * 60000);
  }

  /// "2:08", or "2:08.5" when the gridlines are closer than a second.
  static String _gridLabel(int ms) {
    final LapTime time = LapTime.fromMilliseconds(ms);
    if (ms % 1000 != 0) return time.tenthsLabel;
    return time.isUnderMinute ? '${time.seconds}' : time.clockLabel;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final List<int> times = <int>[for (final (int, int) lap in laps) lap.$2];
    final int fastest = times.reduce(math.min);
    final (int span, bool pinned) = scaleOf(times);
    final List<int> grid = gridTimes(fastest, fastest + span);

    final TextStyle quiet = text.copyWith(
      fontSize: 12,
      color: palette.inkMuted,
      fontWeight: FontWeight.w400,
    );
    final TextPainter axis = _layout(axisTitle, quiet);
    final List<TextPainter> gridLabels = <TextPainter>[
      for (final int t in grid) _layout(_gridLabel(t), quiet),
    ];
    final double labels = <double>[
      axis.width,
      for (final TextPainter p in gridLabels) p.width,
    ].reduce(math.max);

    final double left = labels + 12;
    final double top = scaler.scale(14) + _bestDot + 8;
    final double foot = size.height - axis.height;
    final double bottom = foot - scaler.scale(13) - _dot - 12;
    // Laps off the scale rest under everything on it, not level with the
    // slowest lap that is.
    final double scaled = pinned ? (bottom - top) * inScaleShare : bottom - top;
    bool off(int ms) => ms - fastest > span;
    double y(int ms) => off(ms) ? bottom : top + (ms - fastest) / span * scaled;

    final Paint hairline = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;
    for (int i = 0; i < grid.length; i++) {
      final double at = y(grid[i]);
      canvas.drawLine(Offset(left, at), Offset(size.width, at), hairline);
      gridLabels[i].paint(canvas, Offset(0, at - gridLabels[i].height / 2));
    }
    axis.paint(canvas, Offset(0, foot));

    final double from = left + _dot + 1;
    final double to = size.width - _bestDot - 1;
    final double gap = laps.length < 2 ? 0 : (to - from) / (laps.length - 1);
    double x(int i) => laps.length < 2 ? (from + to) / 2 : from + i * gap;
    final List<Offset> dots = <Offset>[
      for (int i = 0; i < laps.length; i++) Offset(x(i), y(laps[i].$2)),
    ];
    canvas.drawPath(
      // Past a pinned lap rather than down to it.
      Path()..addPolygon(<Offset>[
        for (final (int i, Offset at) in dots.indexed)
          if (!off(laps[i].$2)) at,
      ], false),
      Paint()
        ..color = palette.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Shrinks with the laps, so a long session stays separate dots.
    final double radius = laps.length < 2 ? _dot : (gap * 0.3).clamp(1.5, _dot);
    final int best = laps.indexWhere(((int, int) l) => l.$1 == bestLap);
    for (int i = 0; i < dots.length; i++) {
      if (i != best) {
        canvas.drawCircle(
          dots[i],
          radius,
          Paint()..color = off(laps[i].$2) ? palette.inkMuted : palette.ink,
        );
      }
    }
    _numbers(canvas, quiet, x, gap, best, foot);

    Rect? bestLabel;
    if (best >= 0) {
      canvas.drawCircle(dots[best], _bestDot, Paint()..color = palette.success);
      bestLabel = _time(
        canvas,
        best,
        text.copyWith(fontSize: 14, color: palette.success),
        dots[best],
        above: true,
        left: left,
        width: size.width,
      );
    }
    final Rect? firstLabel;
    if (best != 0) {
      firstLabel = _time(
        canvas,
        0,
        text.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
        dots.first,
        above: false,
        left: left,
        width: size.width,
        avoid: <Rect>[?bestLabel],
      );
    } else {
      firstLabel = null;
    }
    // The dot doesn't say how slow it was, so its time does.
    final int slowest = times.indexOf(times.reduce(math.max));
    if (off(times[slowest]) && slowest != 0) {
      _time(
        canvas,
        slowest,
        quiet.copyWith(fontSize: 13),
        dots[slowest],
        above: true,
        left: left,
        width: size.width,
        avoid: <Rect>[?bestLabel, ?firstLabel],
      );
    }
  }

  /// The lap numbers that fit, always with the best among them.
  void _numbers(
    Canvas canvas,
    TextStyle quiet,
    double Function(int) x,
    double gap,
    int best,
    double foot,
  ) {
    final double widest = _layout('${laps.last.$1}', quiet).width + 8;
    final int every = gap <= 0 ? 1 : math.max(1, (widest / gap).ceil());
    for (int i = 0; i < laps.length; i++) {
      final bool isBest = i == best;
      if (!isBest) {
        if (i % every != 0) continue;
        if (best >= 0 && (i - best).abs() < every) continue;
      }
      final TextPainter number = _layout(
        '${laps[i].$1}',
        isBest
            ? quiet.copyWith(color: palette.ink, fontWeight: FontWeight.w700)
            : quiet,
      );
      number.paint(canvas, Offset(x(i) - number.width / 2, foot));
    }
  }

  Rect? _time(
    Canvas canvas,
    int lap,
    TextStyle style,
    Offset dot, {
    required bool above,
    required double left,
    required double width,
    List<Rect> avoid = const <Rect>[],
  }) {
    final TextPainter label = _layout(
      LapTime.fromMilliseconds(laps[lap].$2).shortLabel,
      style.copyWith(letterSpacing: -0.2),
    );
    final Offset at = Offset(
      (dot.dx - label.width / 2).clamp(
        left,
        math.max(left, width - label.width),
      ),
      above ? dot.dy - _bestDot - 4 - label.height : dot.dy + _dot + 5,
    );
    final Rect box = at & label.size;
    if (avoid.any(box.overlaps)) return null;
    label.paint(canvas, at);
    return box;
  }

  TextPainter _layout(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
  )..layout();

  @override
  bool shouldRepaint(LapTimeChartPainter old) =>
      !listEquals(old.laps, laps) ||
      old.bestLap != bestLap ||
      old.axisTitle != axisTitle ||
      old.palette != palette ||
      old.text != text ||
      old.scaler != scaler;
}
