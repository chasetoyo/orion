import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';

/// Where the driver actually reached minimum speed, against where the layout
/// says the apex is.
///
/// A distance axis with two kinds of mark: the layout's apex as a fixed line,
/// and one tick per lap for where the driver actually slowed most. Drawn
/// rather than tabulated because the shape of the answer is the answer — a
/// tight cluster forty metres early is a consistent habit, and a scatter
/// across sixty metres is a different problem with the same average.
///
/// Told apart by **form**, not hue: the layout's apex is a solid full-height
/// line, the driver's are short ticks. Green, red and purple are lap deltas
/// everywhere else in this app, and reusing one here would say something about
/// pace that this picture does not know.
class ApexRuler extends StatelessWidget {
  const ApexRuler({
    required this.configApexM,
    required this.driverApexesM,
    required this.configLabel,
    required this.driverLabel,
    super.key,
  });

  final double configApexM;
  final List<double> driverApexesM;
  final String configLabel;
  final String driverLabel;

  static const double _height = 56;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: _height,
          child: CustomPaint(
            size: Size.infinite,
            painter: _ApexRulerPainter(
              configApexM: configApexM,
              driverApexesM: driverApexesM,
              axisColor: palette.hairline,
              configColor: palette.ink,
              driverColor: palette.accent,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            _Key(label: configLabel, color: palette.ink, isFullHeight: true),
            const SizedBox(width: AppSpacing.lg),
            _Key(
              label: driverLabel,
              color: palette.accent,
              isFullHeight: false,
            ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.color,
    required this.isFullHeight,
  });

  final String label;
  final Color color;
  final bool isFullHeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 2, height: isFullHeight ? 14 : 7, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _ApexRulerPainter extends CustomPainter {
  const _ApexRulerPainter({
    required this.configApexM,
    required this.driverApexesM,
    required this.axisColor,
    required this.configColor,
    required this.driverColor,
  });

  final double configApexM;
  final List<double> driverApexesM;
  final Color axisColor;
  final Color configColor;
  final Color driverColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (driverApexesM.isEmpty || size.width <= 0) return;

    double low = configApexM;
    double high = configApexM;
    for (final double at in driverApexesM) {
      if (at < low) low = at;
      if (at > high) high = at;
    }

    // A margin either side, and a floor on the span so a set of apexes that
    // land within a metre of each other doesn't blow up into a full-width
    // scatter that reads as inconsistency.
    const double minimumSpanM = 40;
    final double span = (high - low) < minimumSpanM
        ? minimumSpanM
        : (high - low) * 1.2;
    final double centre = (low + high) / 2;
    final double start = centre - span / 2;

    double xAt(double metres) => (metres - start) / span * size.width;

    final double midY = size.height / 2;
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = axisColor
        ..strokeWidth = 1,
    );

    for (final double at in driverApexesM) {
      final double x = xAt(at);
      canvas.drawLine(
        Offset(x, midY - 6),
        Offset(x, midY + 6),
        Paint()
          ..color = driverColor.withValues(alpha: 0.75)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    final double configX = xAt(configApexM);
    canvas.drawLine(
      Offset(configX, 4),
      Offset(configX, size.height - 4),
      Paint()
        ..color = configColor
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ApexRulerPainter old) =>
      old.configApexM != configApexM ||
      old.driverApexesM != driverApexesM ||
      old.driverColor != driverColor;
}
