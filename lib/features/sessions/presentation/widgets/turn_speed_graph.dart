import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/turn_pass.dart';

/// Speed through a turn, a usual pass under the quickest, with what was lost
/// in each part of it. The part that lost the most is washed in red.
class TurnSpeedGraph extends StatelessWidget {
  const TurnSpeedGraph({required this.passes, super.key});

  final TurnPasses passes;

  static const double _height = 170;

  /// The least of the width a part's figure gets, however short the part is.
  static const double _leastShare = 0.26;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TurnPart? worst = passes.worst;
    final double startM = passes.stretch.startM;
    final double length = passes.stretch.endM - startM;
    final Map<TurnPart, double> shares = <TurnPart, double>{
      TurnPart.entry: (passes.middleFromM - startM) / length,
      TurnPart.middle: (passes.middleToM - passes.middleFromM) / length,
      TurnPart.exit: (passes.stretch.endM - passes.middleToM) / length,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.lg,
          children: <Widget>[
            _Key(color: palette.ink, label: strings.turnsUsual),
            _Key(color: palette.success, label: strings.turnsQuickest),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          label: strings.turnsSpeedGraph,
          image: true,
          child: CustomPaint(
            size: const Size(double.infinity, _height),
            painter: _SpeedPainter(
              passes: passes,
              worst: worst,
              palette: palette,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final TurnPart part in TurnPart.values)
              Expanded(
                flex: (math.max(shares[part]!, _leastShare) * 1000).round(),
                child: _Lost(
                  label: switch (part) {
                    TurnPart.entry => strings.turnsGoingIn,
                    TurnPart.middle => strings.turnsMiddle,
                    TurnPart.exit => strings.turnsComingOut,
                  },
                  hundredths: passes.lost[part]!,
                  isWorst: part == worst,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: 14,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Flexible(child: Text(label, style: context.typography.bodySmall)),
    ],
  );
}

class _Lost extends StatelessWidget {
  const _Lost({
    required this.label,
    required this.hundredths,
    required this.isWorst,
  });

  final String label;
  final int hundredths;
  final bool isWorst;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String sign = switch (hundredths) {
      0 => '',
      < 0 => '−',
      _ => '+',
    };
    return Semantics(
      container: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: <Widget>[
            Text(label, style: context.typography.bodySmall),
            Text(
              context.strings.timeLostSeconds(
                '$sign${(hundredths.abs() / 100).toStringAsFixed(2)}',
              ),
              style: AppTypography.numeric(
                size: 17,
                color: isWorst ? palette.danger : palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeedPainter extends CustomPainter {
  const _SpeedPainter({
    required this.passes,
    required this.worst,
    required this.palette,
  });

  final TurnPasses passes;
  final TurnPart? worst;
  final AppPalette palette;

  static const double _inset = 10;

  /// A turn taken nearly flat is drawn nearly level, not blown up to fill the
  /// graph with GPS noise.
  static const double _leastSpanMph = 15;

  @override
  void paint(Canvas canvas, Size size) {
    final List<(double, double)> usual = passes.speedsOf(passes.usual);
    final List<(double, double)> quickest = passes.speedsOf(passes.quickest);
    double most = double.negativeInfinity;
    double least = double.infinity;
    for (final (_, double mph) in usual.followedBy(quickest)) {
      most = math.max(most, mph);
      least = math.min(least, mph);
    }
    final double span = math.max(most - least, _leastSpanMph);
    final double top = (most + least + span) / 2;
    final double startM = passes.stretch.startM;
    final double length = passes.stretch.endM - startM;
    double x(double atM) => (atM - startM) / length * size.width;
    double y(double mph) =>
        _inset + (top - mph) / span * (size.height - _inset * 2);

    final (double, double)? washed = switch (worst) {
      null => null,
      TurnPart.entry => (startM, passes.middleFromM),
      TurnPart.middle => (passes.middleFromM, passes.middleToM),
      TurnPart.exit => (passes.middleToM, passes.stretch.endM),
    };
    if (washed != null) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          x(washed.$1),
          0,
          x(washed.$2),
          size.height,
          const Radius.circular(AppRadii.sm),
        ),
        Paint()..color = palette.danger.withValues(alpha: 0.12),
      );
    }
    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;
    for (final double atM in <double>[passes.middleFromM, passes.middleToM]) {
      canvas.drawLine(Offset(x(atM), 0), Offset(x(atM), size.height), rule);
    }
    for (final (List<(double, double)> path, Color color)
        in <(List<(double, double)>, Color)>[
          (usual, palette.ink),
          (quickest, palette.success),
        ]) {
      canvas.drawPath(
        Path()..addPolygon(<Offset>[
          for (final (double atM, double mph) in path) Offset(x(atM), y(mph)),
        ], false),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SpeedPainter old) =>
      !identical(old.passes, passes) || old.palette != palette;
}
