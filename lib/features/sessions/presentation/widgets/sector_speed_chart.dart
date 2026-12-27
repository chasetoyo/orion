import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/sector_analysis.dart';

/// Speed through one sector: this lap over the quicker pass, shaded where it
/// was slower. Dragging reads both speeds at one place on the track.
///
/// No side gutter, so each third of the chart sits over its phase's figures.
class SectorSpeedChart extends ConsumerStatefulWidget {
  const SectorSpeedChart({
    required this.sector,
    required this.lapNumber,
    required this.referenceName,
    super.key,
  });

  final SectorVerdict sector;
  final int lapNumber;

  /// The lap the quicker pass came from, as a driver would name it.
  final String referenceName;

  @override
  ConsumerState<SectorSpeedChart> createState() => _SectorSpeedChartState();
}

class _SectorSpeedChartState extends ConsumerState<SectorSpeedChart> {
  static const double _height = 132;

  /// Null until the driver drags, which leaves the widest gap marked.
  double? _picked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final SectorVerdict sector = widget.sector;
    final double at = _picked ?? sector.widestGapAt;
    String speed(List<SectorPoint> trace) =>
        Speed.fromMph(SectorAnalysis.speedAt(trace, at)).label(units, strings);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            _Key(
              label: strings.sessionSummaryLapNumber(widget.lapNumber),
              value: speed(sector.trace),
              color: palette.accent,
            ),
            _Key(
              label: widget.referenceName,
              value: speed(sector.referenceTrace),
              color: palette.inkMuted,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            void pick(Offset local) => setState(
              () => _picked = (local.dx / box.maxWidth).clamp(0.0, 1.0),
            );
            return Semantics(
              image: true,
              label: strings.analysisSpeedChart(
                widget.lapNumber,
                widget.referenceName,
              ),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: (TapDownDetails d) => pick(d.localPosition),
                onHorizontalDragStart: (DragStartDetails d) =>
                    pick(d.localPosition),
                onHorizontalDragUpdate: (DragUpdateDetails d) =>
                    pick(d.localPosition),
                child: CustomPaint(
                  size: Size(box.maxWidth, _height),
                  painter: _SpeedPainter(
                    sector: sector,
                    focus: sector.focus?.phase,
                    marker: at,
                    palette: palette,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: AppSpacing.md,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          value,
          style: AppTypography.numeric(
            size: 14,
            color: palette.ink,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SpeedPainter extends CustomPainter {
  const _SpeedPainter({
    required this.sector,
    required this.focus,
    required this.marker,
    required this.palette,
  });

  final SectorVerdict sector;
  final SectorPhase? focus;
  final double marker;
  final AppPalette palette;

  static const double _inset = AppSpacing.sm;

  /// The least speed range the chart covers, so a flat-out sector's wobble is
  /// not drawn as a corner.
  static const double _minSpanMph = 15;

  /// Points across the shading between the two lines.
  static const int _steps = 90;

  @override
  void paint(Canvas canvas, Size size) {
    final List<SectorPoint> mine = sector.trace;
    final List<SectorPoint> theirs = sector.referenceTrace;
    if (mine.length < 2 || theirs.length < 2 || size.width <= 0) return;

    final Iterable<double> speeds = <SectorPoint>[
      ...mine,
      ...theirs,
    ].map((SectorPoint p) => p.speedMph);
    final double top = speeds.reduce(math.max);
    final double low = speeds.reduce(math.min);
    final double span = math.max(top - low, _minSpanMph);
    final double middle = (top + low) / 2;
    final double height = size.height - _inset * 2;
    Offset at(double progress, double mph) => Offset(
      progress * size.width,
      _inset + (0.5 - (mph - middle) / span) * height,
    );

    if (focus case final SectorPhase phase) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width / 3 * phase.index,
            0,
            size.width / 3,
            size.height,
          ),
          const Radius.circular(AppRadii.sm),
        ),
        Paint()..color = palette.hairline.withValues(alpha: 0.6),
      );
    }
    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;
    for (int i = 1; i < 3; i++) {
      final double x = size.width / 3 * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), rule);
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      rule,
    );

    // Only where this lap was the slower one. Red is the app's "slower".
    final Path deficit = Path();
    for (int i = 0; i <= _steps; i++) {
      final double p = i / _steps;
      final Offset point = at(p, SectorAnalysis.speedAt(theirs, p));
      i == 0
          ? deficit.moveTo(point.dx, point.dy)
          : deficit.lineTo(point.dx, point.dy);
    }
    for (int i = _steps; i >= 0; i--) {
      final double p = i / _steps;
      final Offset point = at(
        p,
        math.min(
          SectorAnalysis.speedAt(mine, p),
          SectorAnalysis.speedAt(theirs, p),
        ),
      );
      deficit.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      deficit..close(),
      Paint()..color = palette.danger.withValues(alpha: 0.22),
    );

    void line(List<SectorPoint> trace, Color color, double width) {
      final Path path = Path();
      for (final (int i, SectorPoint p) in trace.indexed) {
        final Offset point = at(p.progress, p.speedMph);
        i == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }

    line(theirs, palette.inkMuted, 1.6);
    line(mine, palette.accent, 2.6);

    final double x = marker * size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = palette.ink.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );
    for (final (List<SectorPoint> trace, Color color)
        in <(List<SectorPoint>, Color)>[
          (theirs, palette.inkMuted),
          (mine, palette.accent),
        ]) {
      canvas
        ..drawCircle(
          at(marker, SectorAnalysis.speedAt(trace, marker)),
          5.5,
          Paint()..color = palette.surface,
        )
        ..drawCircle(
          at(marker, SectorAnalysis.speedAt(trace, marker)),
          4,
          Paint()..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_SpeedPainter old) =>
      old.sector != sector || old.marker != marker || old.palette != palette;
}
