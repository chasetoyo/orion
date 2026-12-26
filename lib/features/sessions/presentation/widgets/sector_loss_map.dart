import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/track_projection.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/sector_analysis.dart';

/// The analysed lap as driven, marked where it lost time and where it gained.
///
/// A loss is drawn thicker the more it cost, so the map still reads without
/// colour. The numbers are the sectors on the cards below; tapping one opens
/// its card.
class SectorLossMap extends StatelessWidget {
  const SectorLossMap({
    required this.sectors,
    required this.onSectorTap,
    super.key,
  });

  /// In any order.
  final List<SectorVerdict> sectors;
  final ValueChanged<SectorVerdict> onSectorTap;

  static const double _height = 240;

  /// How far from a number a tap still counts as on it.
  static const double _reach = 32;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TrackProjection? projection = TrackProjection.forPoints(<GeoPoint>[
      for (final SectorVerdict sector in sectors)
        for (final SectorPoint point in sector.trace) point.position,
    ]);
    if (projection == null) return const SizedBox.shrink();
    final bool gained = sectors.any(
      (SectorVerdict s) => s.phases.any(
        (PhaseVerdict p) => p.deltaMs <= -SectorVerdict.onPaceMs,
      ),
    );

    return Column(
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final Size size = Size(box.maxWidth, _height);
            final List<_Stretch> stretches = _place(projection, size);
            return Semantics(
              image: true,
              label: strings.analysisMapLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: (TapUpDetails tap) {
                  final _Stretch nearest = stretches.reduce(
                    (_Stretch a, _Stretch b) =>
                        (b.badge - tap.localPosition).distance <
                            (a.badge - tap.localPosition).distance
                        ? b
                        : a,
                  );
                  if ((nearest.badge - tap.localPosition).distance <= _reach) {
                    onSectorTap(nearest.sector);
                  }
                },
                child: CustomPaint(
                  size: size,
                  painter: _LossPainter(
                    stretches: stretches,
                    palette: palette,
                    numberStyle: context.typography.labelMedium!.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    textDirection: Directionality.of(context),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          children: <Widget>[
            _Legend(color: palette.danger, label: strings.analysisMapLost),
            if (gained)
              _Legend(color: palette.success, label: strings.analysisMapGained),
          ],
        ),
      ],
    );
  }

  /// Every sector's line fitted to the box, in track order.
  List<_Stretch> _place(TrackProjection projection, Size size) {
    final List<SectorVerdict> ordered = <SectorVerdict>[...sectors]
      ..sort((SectorVerdict a, SectorVerdict b) => a.index.compareTo(b.index));
    final List<List<Offset>> raw = <List<Offset>>[
      for (final SectorVerdict sector in ordered)
        <Offset>[
          for (final SectorPoint p in sector.trace)
            projection.project(p.position),
        ],
    ];
    Rect bounds = Rect.fromPoints(raw.first.first, raw.first.first);
    for (final Offset p in raw.expand((List<Offset> line) => line)) {
      bounds = bounds.expandToInclude(Rect.fromPoints(p, p));
    }
    // Room for a number sitting on the outermost point of the line.
    const double pad = _LossPainter.badgeRadius + AppSpacing.xs;
    final double scale = math.min(
      (size.width - pad * 2) / math.max(bounds.width, 1e-9),
      (size.height - pad * 2) / math.max(bounds.height, 1e-9),
    );
    final Offset middle = size.center(Offset.zero);

    return <_Stretch>[
      for (final (int i, List<Offset> line) in raw.indexed)
        _Stretch(ordered[i], <Offset>[
          for (final Offset p in line) middle + (p - bounds.center) * scale,
        ]),
    ];
  }
}

/// One sector and its line on screen.
class _Stretch {
  const _Stretch(this.sector, this.line);

  final SectorVerdict sector;
  final List<Offset> line;

  Offset get badge {
    final int middle = sector.trace.indexWhere(
      (SectorPoint p) => p.progress >= 0.5,
    );
    return line[math.max(middle, 0)];
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: AppSpacing.lg,
        height: 5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text(
        label,
        style: context.typography.bodySmall?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    ],
  );
}

class _LossPainter extends CustomPainter {
  const _LossPainter({
    required this.stretches,
    required this.palette,
    required this.numberStyle,
    required this.textDirection,
  });

  final List<_Stretch> stretches;
  final AppPalette palette;
  final TextStyle numberStyle;
  final TextDirection textDirection;

  static const double badgeRadius = 11;
  static const double _line = 3;
  static const double _widest = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final Path lap = Path();
    for (final (int i, _Stretch stretch) in stretches.indexed) {
      for (final (int j, Offset p) in stretch.line.indexed) {
        i == 0 && j == 0 ? lap.moveTo(p.dx, p.dy) : lap.lineTo(p.dx, p.dy);
      }
    }
    // Only closed laps are analysed, so the line always comes back round.
    canvas.drawPath(lap..close(), _stroke(palette.inkFaint, _line));

    int most = SectorVerdict.onPaceMs;
    for (final _Stretch stretch in stretches) {
      for (final PhaseVerdict phase in stretch.sector.phases) {
        most = math.max(most, phase.deltaMs);
      }
    }
    for (final _Stretch stretch in stretches) {
      for (final PhaseVerdict phase in stretch.sector.phases) {
        if (phase.deltaMs.abs() < SectorVerdict.onPaceMs) continue;
        final bool lost = phase.deltaMs > 0;
        canvas.drawPath(
          _phasePath(stretch, phase.phase),
          _stroke(
            lost ? palette.danger : palette.success,
            lost
                ? _line + 1 + (_widest - _line - 1) * phase.deltaMs / most
                : _line + 1,
          ),
        );
      }
    }

    for (final _Stretch stretch in stretches) {
      final bool losing = stretch.sector.focus != null;
      canvas
        ..drawCircle(
          stretch.badge,
          badgeRadius + 2,
          Paint()..color = palette.canvas,
        )
        ..drawCircle(
          stretch.badge,
          badgeRadius,
          Paint()..color = losing ? palette.ink : palette.surfaceRaised,
        );
      final TextPainter number = TextPainter(
        text: TextSpan(
          text: '${stretch.sector.index + 1}',
          style: numberStyle.copyWith(
            color: losing ? palette.canvas : palette.inkMuted,
          ),
        ),
        textDirection: textDirection,
      )..layout();
      number
        ..paint(canvas, stretch.badge - number.size.center(Offset.zero))
        ..dispose();
    }
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  static Path _phasePath(_Stretch stretch, SectorPhase phase) {
    final Path path = Path();
    bool started = false;
    for (final (int i, SectorPoint p) in stretch.sector.trace.indexed) {
      if (p.progress < phase.index / 3) continue;
      if (p.progress > (phase.index + 1) / 3) break;
      final Offset at = stretch.line[i];
      started ? path.lineTo(at.dx, at.dy) : path.moveTo(at.dx, at.dy);
      started = true;
    }
    return path;
  }

  @override
  bool shouldRepaint(_LossPainter old) =>
      old.stretches != stretches || old.palette != palette;
}
