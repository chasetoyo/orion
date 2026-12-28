import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/grip_directions.dart';

/// How much grip the car used in each of eight directions, as wedges against
/// the session's peak. Tapping one reads out its numbers underneath.
///
/// The wedges come from the envelope the Control score is computed from, so a
/// short one is the reason the score is low.
class GgPlot extends StatefulWidget {
  const GgPlot({required this.gg, this.peakG, super.key});

  final ApiSessionGg gg;

  /// Overrides the response's own peak, for a screen already showing the
  /// summary's figure.
  final double? peakG;

  @override
  State<GgPlot> createState() => _GgPlotState();
}

class _GgPlotState extends State<GgPlot> {
  static const double _maxSize = 320;

  /// Null until the driver taps, which leaves the default direction showing.
  GripDirection? _picked;

  void _pick(GripDirection direction) => setState(() => _picked = direction);

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ApiSessionGg gg = widget.gg;
    final double? peak = widget.peakG ?? gg.measuredPeakG;
    final String? peakText = peak?.toStringAsFixed(2);
    final List<double> reached = gripByDirection(gg.sectors);
    final GripDirection? weakest = weakestGrip(gg);
    final GripDirection selected =
        _picked ??
        weakest ??
        GripDirection.values.reduce(
          (GripDirection a, GripDirection b) =>
              reached[b.index] > reached[a.index] ? b : a,
        );

    final Widget diagram = CustomPaint(
      size: Size.infinite,
      painter: _GripPainter(
        reached: reached,
        peakG: peak,
        selected: selected,
        aligned: gg.aligned,
        palette: palette,
        labelStyle: context.typography.labelSmall!.copyWith(
          fontSize: 12,
          color: palette.inkMuted,
        ),
        strings: strings,
        textDirection: Directionality.of(context),
      ),
    );
    final String diagramLabel = peakText == null
        ? strings.scoreGgDiagramLabelNoPeak
        : strings.scoreGgDiagramLabel(peakText);

    return Column(
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxSize),
          child: AspectRatio(
            aspectRatio: 1,
            child: _Selectable(
              label: diagramLabel,
              selected: selected,
              describe: (GripDirection direction) => gg.aligned
                  ? strings.ggDirection(direction.name)
                  : strings.cornerGForce(
                      reached[direction.index].toStringAsFixed(2),
                    ),
              onSelected: _pick,
              child: diagram,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _Key(peakText: peakText),
        const SizedBox(height: AppSpacing.lg),
        _Readout(
          direction: selected,
          aligned: gg.aligned,
          g: reached[selected.index],
          peakG: peak,
          isWeakest: selected == weakest,
        ),
      ],
    );
  }
}

/// Picks the direction under a tap. A screen reader steps round the circle
/// instead, because eight wedges in one painting are not eight targets to it.
class _Selectable extends StatelessWidget {
  const _Selectable({
    required this.label,
    required this.selected,
    required this.describe,
    required this.onSelected,
    required this.child,
  });

  final String label;
  final GripDirection selected;

  /// What a screen reader says for a wedge.
  final String Function(GripDirection) describe;
  final ValueChanged<GripDirection> onSelected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const List<GripDirection> all = GripDirection.values;
    final GripDirection next = all[(selected.index + 1) % all.length];
    final GripDirection previous = all[(selected.index - 1) % all.length];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Semantics(
        label: label,
        value: describe(selected),
        increasedValue: describe(next),
        decreasedValue: describe(previous),
        onIncrease: () => onSelected(next),
        onDecrease: () => onSelected(previous),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (TapUpDetails tap) {
            final Offset from =
                tap.localPosition - box.biggest.center(Offset.zero);
            onSelected(directionAtOffset(from.dx, from.dy));
          },
          child: child,
        ),
      ),
    );
  }
}

/// How to read the diagram: what a wedge's length means, and the ring.
class _Key extends StatelessWidget {
  const _Key({required this.peakText});

  /// Null when no peak was measured, and so no ring is drawn for one.
  final String? peakText;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final Color accent = context.palette.accent;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        _KeyEntry(
          swatch: BoxDecoration(
            color: accent.withValues(alpha: _GripPainter.restingAlpha),
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
          ),
          label: strings.ggHowToRead,
        ),
        if (peakText case final String peak)
          _KeyEntry(
            swatch: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 2),
            ),
            label: strings.scoreLegendPeak(peak),
          ),
      ],
    );
  }
}

class _KeyEntry extends StatelessWidget {
  const _KeyEntry({required this.swatch, required this.label});

  static const double _swatchSize = 10;

  final Decoration swatch;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: swatch,
          child: const SizedBox.square(dimension: _swatchSize),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            label,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// The selected direction in numbers, and one line on what they mean.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.direction,
    required this.aligned,
    required this.g,
    required this.peakG,
    required this.isWeakest,
  });

  final GripDirection direction;

  /// False when the axes are the phone's, so naming [direction] or judging it
  /// would be a guess.
  final bool aligned;

  /// Zero when the server had too few samples this way to set a limit.
  final double g;
  final double? peakG;
  final bool isWeakest;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? peak = peakG;
    // Both are 95th percentiles, of different samples, so one direction can
    // pass the overall figure. "104% of your peak" would only read as a bug.
    final double? ofPeak = peak == null ? null : math.min(g / peak, 1);
    final String? note = switch (ofPeak) {
      _ when g <= 0 => strings.ggNoteNoData,
      _ when !aligned => strings.ggNoteUnaligned,
      _ when isWeakest => strings.ggNoteWeakest,
      _ when !direction.isDriverLimited => strings.ggNoteEngine,
      null => null,
      final double of =>
        of >= 0.8 ? strings.ggNoteNearPeak : strings.ggNoteRoom,
    };

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: Text(
                    aligned
                        ? strings.ggDirection(direction.name)
                        : strings.scoreControlGrip,
                    style: context.typography.titleMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  g <= 0 ? '—' : strings.cornerGForce(g.toStringAsFixed(2)),
                  style: AppTypography.numeric(
                    size: 20,
                    color: palette.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (note != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                note,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GripPainter extends CustomPainter {
  const _GripPainter({
    required this.reached,
    required this.peakG,
    required this.selected,
    required this.aligned,
    required this.palette,
    required this.labelStyle,
    required this.strings,
    required this.textDirection,
  });

  /// Indexed by [GripDirection].
  final List<double> reached;
  final double? peakG;
  final GripDirection selected;

  /// Whether the axes are the car's, and so can be labelled.
  final bool aligned;
  final AppPalette palette;
  final TextStyle labelStyle;
  final AppStrings strings;
  final TextDirection textDirection;

  /// A wedge that isn't the selected one.
  static const double restingAlpha = 0.35;

  /// Room outside the circle for the side labels.
  static const double _inset = AppSpacing.xxxl;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.shortestSide / 2 - _inset;
    final double reach = math.max(peakG ?? 0, reached.reduce(math.max));
    if (radius <= 0 || reach <= 0) return;
    final Offset centre = size.center(Offset.zero);
    final double perG = radius / reach;

    // Behind the wedge, so a direction with no wedge still shows as chosen.
    canvas.drawPath(
      _wedge(centre, radius, selected),
      Paint()..color = palette.hairline,
    );

    final Paint grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = palette.hairline;
    // Half of the peak and the peak: enough to judge a wedge by eye. The
    // figures are in the readout.
    final double ring = (peakG ?? reach) * perG;
    canvas
      ..drawCircle(centre, ring / 2, grid)
      ..drawCircle(
        centre,
        ring,
        peakG == null
            ? grid
            : (Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = palette.accent),
      );

    // Stroked in the canvas colour so neighbouring wedges stay apart.
    final Paint gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = palette.canvas;
    for (final GripDirection direction in GripDirection.values) {
      final double length = reached[direction.index] * perG;
      if (length <= 0) continue;
      final Path wedge = _wedge(centre, length, direction);
      canvas
        ..drawPath(
          wedge,
          Paint()
            ..color = palette.accent.withValues(
              alpha: direction == selected ? 1 : restingAlpha,
            ),
        )
        ..drawPath(wedge, gap);
    }

    if (!aligned) return;
    final double edge = radius + AppSpacing.sm;
    _text(canvas, strings.scoreGgAccel, centre, Offset(0, -edge));
    _text(canvas, strings.scoreGgBrake, centre, Offset(0, edge));
    _text(canvas, strings.scoreGgLeft, centre, Offset(-edge, 0));
    _text(canvas, strings.scoreGgRight, centre, Offset(edge, 0));
  }

  static Path _wedge(Offset centre, double length, GripDirection direction) =>
      Path()
        ..moveTo(centre.dx, centre.dy)
        // Canvas angles run clockwise from the right; ours from straight up.
        ..arcTo(
          Rect.fromCircle(center: centre, radius: length),
          direction.angleRad - math.pi / 2 - math.pi / 8,
          math.pi / 4,
          false,
        )
        ..close();

  /// Sets [text] just outside the point [out] from [centre], growing away
  /// from the circle.
  void _text(Canvas canvas, String text, Offset centre, Offset out) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: textDirection,
    )..layout();
    final Size size = painter.size;
    final Offset middle =
        centre +
        out +
        Offset(out.dx.sign * size.width / 2, out.dy.sign * size.height / 2);
    painter
      ..paint(canvas, middle - size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(_GripPainter old) =>
      !listEquals(old.reached, reached) ||
      old.peakG != peakG ||
      old.selected != selected ||
      old.aligned != aligned ||
      old.palette != palette ||
      old.labelStyle != labelStyle;
}
