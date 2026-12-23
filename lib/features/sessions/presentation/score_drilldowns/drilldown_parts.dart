import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../widgets/rl_score_chip.dart';

/// The score as a large figure, and the sentence that explains it.
class DrilldownHeadline extends StatelessWidget {
  const DrilldownHeadline({
    required this.value,
    required this.caption,
    this.lowConfidence = false,
    super.key,
  });

  final double? value;
  final String? caption;

  /// Dims the figure and its bar and says why. See
  /// `StoredSessionSummary.isLowConfidence`.
  final bool lowConfidence;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    final bool dimmed = v != null && lowConfidence;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              v == null ? '—' : '${ScoreScale.shown(v)}',
              style: AppTypography.numeric(
                size: 56,
                color: dimmed ? palette.inkMuted : palette.ink,
                weight: FontWeight.w600,
              ).copyWith(letterSpacing: -1.5, height: 1),
            ),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              context.strings.scoreOutOfHundred,
              style: AppTypography.numeric(
                size: 20,
                color: palette.inkMuted,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: DrilldownText.headlineGap),
        DrilldownBar(
          value: v,
          thickness: DrilldownText.headlineBar,
          radius: DrilldownText.headlineBar / 2,
          dimmed: dimmed,
        ),
        if (dimmed) ...<Widget>[
          const SizedBox(height: DrilldownText.headlineGap),
          Text(
            context.strings.scoreLowConfidence,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
        if (caption case final String caption) ...<Widget>[
          const SizedBox(height: DrilldownText.headlineGap),
          Text(caption, style: context.typography.bodyLarge),
        ],
      ],
    );
  }
}

/// A 0–10 figure as a filled bar, toned the way the score chip tones it.
class DrilldownBar extends StatelessWidget {
  const DrilldownBar({
    required this.value,
    this.thickness = 3,
    this.radius = AppRadii.xs,
    this.dimmed = false,
    super.key,
  });

  final double? value;
  final double thickness;

  /// Rounds both the track and the fill's leading edge, so a thick bar ends
  /// in a cap rather than a cut.
  final double radius;

  /// Fills in grey instead of the score's tone.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    final BorderRadius corners = BorderRadius.all(Radius.circular(radius));
    return ClipRRect(
      borderRadius: corners,
      child: SizedBox(
        height: thickness,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: palette.hairline)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: v == null
                        ? palette.hairline
                        : dimmed
                        ? palette.inkMuted
                        : RlScoreChip.tone(palette, v),
                    borderRadius: corners,
                  ),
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
            child: Text(
              title,
              style: context.typography.titleLarge?.copyWith(
                letterSpacing: -0.3,
              ),
            ),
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
      padding: const EdgeInsets.symmetric(vertical: DrilldownText.rowPad),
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
              style: AppTypography.numeric(
                size: 14,
                color: palette.inkMuted,
                weight: FontWeight.w400,
              ),
            ),
            const SizedBox(width: DrilldownText.rowPad),
          ],
          Text(
            value,
            style: AppTypography.numeric(
              size: 18,
              color: palette.ink,
              weight: FontWeight.w600,
            ),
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
          vertical: DrilldownText.rowPad,
        ),
        child: Text(
          message,
          style: context.typography.bodyMedium?.copyWith(color: palette.ink),
        ),
      ),
    );
  }
}

/// The measurements the drilldowns share, named once so the four screens
/// keep one rhythm.
abstract final class DrilldownText {
  /// Between the score, its bar and its caption.
  static const double headlineGap = AppSpacing.sm + AppSpacing.xxs;

  /// The headline's bar: heavy enough to read as the score's own gauge
  /// rather than a rule under it.
  static const double headlineBar = 8;

  /// Above and below a figure row, and inside a note.
  static const double rowPad = AppSpacing.md + AppSpacing.xxs;

  /// A score or component name in a list: a touch larger than a figure row's
  /// label, because it heads a bar and a sentence rather than a single number.
  static TextStyle? rowLabel(BuildContext context) =>
      context.typography.titleMedium?.copyWith(fontSize: 17);
}
