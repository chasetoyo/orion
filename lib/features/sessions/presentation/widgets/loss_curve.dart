import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/session_time_lost.dart';
import 'graph_scale.dart';

/// How a lap fell behind the best sectors on its way round. Level is as quick
/// as the best, and down is time lost.
///
/// Draws nothing when the lap has no curve: see [SessionTimeLost.curveOf].
class LossCurve extends StatelessWidget {
  const LossCurve({
    required this.lost,
    required this.lapNumber,
    this.height = 152,
    super.key,
  });

  final SessionTimeLost lost;
  final int lapNumber;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<LossPoint>? curve = lost.curveOf(lapNumber);
    if (curve == null) return const SizedBox.shrink();
    return Semantics(
      label: strings.timeLostChart(lapNumber),
      image: true,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _LossCurvePainter(
          lost: lost,
          lapNumber: lapNumber,
          curve: curve,
          palette: context.palette,
          labels: <(String, String)>[
            for (final BestSector s in lost.sectors)
              (
                strings.analysisSector(s.number),
                strings.lapsSplitsSegment(s.number),
              ),
          ],
          tickLabel: (int ms) => lossTickLabel(strings, ms),
          labelStyle: graphScaleStyle(context),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

class _LossCurvePainter extends CustomPainter {
  const _LossCurvePainter({
    required this.lost,
    required this.lapNumber,
    required this.curve,
    required this.palette,
    required this.labels,
    required this.tickLabel,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final SessionTimeLost lost;
  final int lapNumber;
  final List<LossPoint> curve;
  final AppPalette palette;

  /// Each sector's name, and a shorter one for when that does not fit.
  final List<(String, String)> labels;
  final String Function(int ms) tickLabel;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  static const double _inset = 6;

  /// A lap that lost next to nothing is drawn nearly level, not blown up to
  /// fill the card with GPS noise.
  static const double _leastSpanMs = 200;

  @override
  void paint(Canvas canvas, Size size) {
    final double foot = textScaler.scale(labelStyle.fontSize!) * 1.5;
    final double bottom = size.height - foot - AppSpacing.xs;
    final double length = curve.last.atM;
    double most = 0;
    double least = 0;
    for (final LossPoint p in curve) {
      most = math.max(most, p.lostMs);
      least = math.min(least, p.lostMs);
    }
    final double span = math.max(most - least, _leastSpanMs);
    final double scale = (bottom - _inset * 2) / span;
    final List<(int, TextPainter)> ticks = <(int, TextPainter)>[
      for (final int ms in lossTicks(least, least + span))
        (ms, _layout(tickLabel(ms))),
    ];
    final double right =
        size.width -
        AppSpacing.sm -
        <double>[
          for (final (_, TextPainter label) in ticks) label.width,
        ].fold(0, math.max);
    double x(double atM) => atM / length * right;
    double y(double ms) => _inset + (ms - least) * scale;

    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;
    for (final (int ms, TextPainter label) in ticks) {
      final double at = y(ms.toDouble());
      if (ms != 0) canvas.drawLine(Offset(0, at), Offset(right, at), rule);
      label
        ..paint(
          canvas,
          Offset(size.width - label.width, math.max(0, at - label.height / 2)),
        )
        ..dispose();
    }
    for (final (int i, BestSector s) in lost.sectors.indexed) {
      final double from = x(s.startM!);
      final double to = x(s.endM!);
      if (i > 0) canvas.drawLine(Offset(from, 0), Offset(from, bottom), rule);
      _label(canvas, labels[i], from, to, size.height - foot);
    }

    final Path line = Path()
      ..addPolygon(<Offset>[
        for (final LossPoint p in curve) Offset(x(p.atM), y(p.lostMs)),
      ], false);
    canvas.drawPath(
      Path.from(line)
        ..lineTo(right, y(0))
        ..lineTo(0, y(0))
        ..close(),
      Paint()..color = palette.danger.withValues(alpha: 0.18),
    );
    final Paint level = Paint()
      ..color = palette.inkMuted
      ..strokeWidth = 1;
    for (double at = 0; at < right; at += 6) {
      canvas.drawLine(
        Offset(at, y(0)),
        Offset(math.min(at + 3, right), y(0)),
        level,
      );
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = palette.danger
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Centred under its sector, or left out when even the short name is wider.
  void _label(
    Canvas canvas,
    (String, String) names,
    double from,
    double to,
    double top,
  ) {
    for (final String name in <String>[names.$1, names.$2]) {
      final TextPainter text = _layout(name);
      final bool fits = text.width <= to - from;
      if (fits) text.paint(canvas, Offset((from + to - text.width) / 2, top));
      text.dispose();
      if (fits) return;
    }
  }

  TextPainter _layout(String text) => TextPainter(
    text: TextSpan(text: text, style: labelStyle),
    textDirection: textDirection,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_LossCurvePainter old) =>
      !identical(old.lost, lost) ||
      old.lapNumber != lapNumber ||
      old.palette != palette ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}
