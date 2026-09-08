import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// How well one measured input is doing, and **what it actually reads**.
///
/// Distinct from [RlScoreBar], which draws a 0–10 score. This draws a
/// measurement against a pair of thresholds and then prints the measurement
/// itself underneath: *"±14 m"* tells a driver to remount their phone, where
/// the normalised *"0.31"* behind it tells them nothing at all. The fill is
/// there to rank the three inputs against each other at a glance; the reading
/// is what gets acted on.
///
/// [fraction] is supplied rather than derived. The thresholds belong to
/// whatever computed the score — they are not this widget's to invent — and
/// several of them run backwards, where a smaller number is the better one.
class RlMeterBar extends StatelessWidget {
  const RlMeterBar({
    required this.label,
    required this.fraction,
    required this.reading,
    this.advice,
    this.tone,
    super.key,
  });

  /// The input's name — "GPS accuracy".
  final String label;

  /// How full the bar is, 0–1.
  final double fraction;

  /// The measurement in its own units — "±14 m", "9 laps", "6 Hz".
  final String reading;

  /// What to do about it, when there is something to do. Sits after [reading]
  /// on the same line, because the number and the instruction are one thought.
  final String? advice;

  /// Overrides the fill colour. Left null, the bar takes the same three bands
  /// a score does, so the weakest of a stack of these reads as the culprit.
  final Color? tone;

  static const double _height = 8;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double filled = fraction.clamp(0.0, 1.0);
    final Color fill = tone ?? _tone(palette, filled);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(_height / 2)),
            child: Stack(
              children: <Widget>[
                Container(height: _height, color: palette.hairline),
                // A zero-width fill still paints two rounded caps and reads as
                // a small positive value, so an input at the floor draws
                // nothing rather than a sliver.
                if (filled > 0)
                  FractionallySizedBox(
                    widthFactor: filled,
                    child: Container(height: _height, color: fill),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Two texts rather than one rich span: the reading is the thing a
          // driver reads off and quotes back, and keeping it a plain string
          // means it stays findable as one.
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                reading,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.ink,
                ),
              ),
              if (advice case final String advice) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    advice,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// The same three bands `RlScoreChip` uses, on a 0–1 fill rather than a
  /// 0–10 score, so a weak input reads red here exactly as a weak score does
  /// elsewhere.
  static Color _tone(AppPalette palette, double fraction) {
    if (fraction >= 0.8) return palette.scoreHigh;
    if (fraction >= 0.5) return palette.scoreMid;
    return palette.scoreLow;
  }
}
