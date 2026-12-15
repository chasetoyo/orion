import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../widgets/rl_score_chip.dart';

/// The score on its 0–10 ruler, and the sentence that explains it.
class DrilldownHeadline extends StatelessWidget {
  const DrilldownHeadline({
    required this.value,
    required this.caption,
    super.key,
  });

  final double? value;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              v == null ? '—' : v.toStringAsFixed(1),
              style: AppTypography.numeric(size: 30, color: palette.ink),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              context.strings.scoreOutOfTen,
              style: context.typography.bodyLarge?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        DrilldownBar(value: v, thickness: 4),
        if (caption case final String caption) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(caption, style: context.typography.bodyLarge),
        ],
      ],
    );
  }
}

/// A 0–10 figure as a filled bar, toned the way the score chip tones it.
class DrilldownBar extends StatelessWidget {
  const DrilldownBar({required this.value, this.thickness = 3, super.key});

  final double? value;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
      child: SizedBox(
        height: thickness,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: palette.hairline)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
                child: ColoredBox(
                  color: v == null
                      ? palette.hairline
                      : RlScoreChip.tone(palette, v),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A titled block of the drilldown.
class DrilldownSection extends StatelessWidget {
  const DrilldownSection({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(title, style: context.typography.titleLarge),
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// A label, an optional quiet figure, and a figure at the far edge, over a
/// hairline — one row of "Best laps" or "Least consistent".
class DrilldownFigureRow extends StatelessWidget {
  const DrilldownFigureRow({
    required this.label,
    required this.value,
    this.aside,
    super.key,
  });

  final String label;
  final String value;
  final String? aside;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Expanded(child: Text(label, style: context.typography.titleMedium)),
          if (aside case final String aside) ...<Widget>[
            Text(
              aside,
              style: AppTypography.numeric(size: 14, color: palette.inkMuted),
            ),
            const SizedBox(width: AppSpacing.lg),
          ],
          Text(
            value,
            style: AppTypography.numeric(size: 18, color: palette.ink),
          ),
        ],
      ),
    );
  }
}

/// A plain sentence on a surface — what a section says when it has nothing
/// to draw.
class DrilldownNote extends StatelessWidget {
  const DrilldownNote({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        child: Text(message, style: context.typography.bodyMedium),
      ),
    );
  }
}
