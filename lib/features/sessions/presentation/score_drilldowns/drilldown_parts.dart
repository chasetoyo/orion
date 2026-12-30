import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../widgets/score_readout.dart';

/// The score as a large figure with its band beside it, or a dash over the
/// reason there isn't one.
class DrilldownHeadline extends StatelessWidget {
  const DrilldownHeadline({
    required this.value,
    required this.unavailable,
    required this.line,
    this.lowConfidence = false,
    super.key,
  });

  final double? value;

  /// Why there is no score. Only shown when there isn't.
  final String unavailable;

  /// What the score is, under it.
  final Widget line;

  /// Dims the figure and says why. See `StoredSessionSummary.isLowConfidence`.
  final bool lowConfidence;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    final String? note = v == null
        ? unavailable
        : lowConfidence
        ? context.strings.scoreLowConfidence
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.lg,
          children: <Widget>[
            Text(
              v == null ? '—' : '${ScoreScale.shown(v)}',
              style: AppTypography.numeric(
                size: 76,
                color: v == null || lowConfidence
                    ? palette.inkMuted
                    : palette.ink,
              ).copyWith(letterSpacing: -3.2),
            ),
            if (v != null)
              _BandChip(ScoreScale.bandOf(v).label(context.strings)),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        line,
        if (note != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(note, style: context.typography.bodyMedium),
        ],
      ],
    );
  }
}

class _BandChip extends StatelessWidget {
  const _BandChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.quietFill,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// The surface everything under a page's main chart sits on.
class DrilldownBox extends StatelessWidget {
  const DrilldownBox({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Boxes two to a row, each row as tall as its taller box. One left over
/// takes the full width, and so does every box in large text, where half the
/// width would break words.
class DrilldownGrid extends StatelessWidget {
  const DrilldownGrid({required this.children, super.key});

  final List<Widget> children;

  static const double gap = AppSpacing.sm + AppSpacing.xxs;

  /// The text size past which a row holds one box.
  static const double _largeText = 1.35;

  @override
  Widget build(BuildContext context) {
    final int columns = MediaQuery.textScalerOf(context).scale(1) > _largeText
        ? 1
        : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < children.length; i += columns) ...<Widget>[
          if (i > 0) const SizedBox(height: gap),
          if (columns == 1 || i + 1 == children.length)
            children[i]
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: children[i]),
                  const SizedBox(width: gap),
                  Expanded(child: children[i + 1]),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// One figure and what it is.
class DrilldownStat extends StatelessWidget {
  const DrilldownStat({
    required this.label,
    required this.value,
    this.unit,
    this.color,
    super.key,
  });

  final String label;
  final String value;
  final String? unit;

  /// Defaults to the ink.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DrilldownBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: scoreLabelStyle(context)),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  value,
                  style: AppTypography.numeric(
                    size: 28,
                    color: color ?? palette.ink,
                  ).copyWith(letterSpacing: -0.8),
                ),
                if (unit case final String unit) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  Text(unit, style: scoreLabelStyle(context)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled block of the page, with room for a few words at the far edge.
class DrilldownSection extends StatelessWidget {
  const DrilldownSection({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.typography.titleLarge?.copyWith(fontSize: 18),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// A few quiet words at the end of a section's title.
class DrilldownAside extends StatelessWidget {
  const DrilldownAside(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: scoreLabelStyle(context));
}

/// A plain sentence on a surface: what a section says when it has nothing to
/// draw.
class DrilldownNote extends StatelessWidget {
  const DrilldownNote({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DrilldownBox(
      child: SizedBox(
        width: double.infinity,
        child: Text(message, style: context.typography.bodyMedium),
      ),
    );
  }
}

/// A line's colour beside what it stands for.
class DrilldownKey extends StatelessWidget {
  const DrilldownKey({required this.color, required this.label, super.key});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 14,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.xs),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: Text(label, style: scoreLabelStyle(context))),
      ],
    );
  }
}
