import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import 'rl_score_chip.dart';

/// One score in a stack of them: its name, its value, and how far along its
/// own range that value sits.
///
/// A bar rather than a spoke on a radar, for two reasons the radar could not
/// serve. A radar has one shared axis, and Control's usable range is roughly
/// 4.6–9.7 rather than 0–10, so plotting it beside the others put it on a
/// shorter ruler and made a mediocre Control look comfortable. And a radar has
/// nowhere to put a sentence: a score that could not be computed is null with
/// a stated reason, and the reason is the whole product — a spoke collapsed to
/// the origin says "zero", which is the one thing the number does not mean.
class RlScoreBar extends StatelessWidget {
  const RlScoreBar({
    required this.label,
    required this.value,
    required this.fraction,
    this.unavailableReason,
    this.caption,
    super.key,
  });

  /// The unscored variant: no number, no fill, and the reason where the value
  /// would be. Reached whenever a score is null, which is a first-class
  /// outcome rather than an error.
  const RlScoreBar.unavailable({
    required this.label,
    required String reason,
    this.caption,
    super.key,
  }) : value = null,
       fraction = 0,
       unavailableReason = reason;

  final String label;

  /// Null renders the unscored state. **Never pass zero for "unknown"** — a
  /// zero is a score a driver can earn.
  final double? value;

  /// Where [value] sits in this score's own range, 0–1. Supplied by the
  /// caller rather than derived from `value / 10`, because two of these
  /// scores do not share a range.
  final double fraction;

  final String? unavailableReason;

  /// A line beneath the bar — what Pace was measured against, say. Shown in
  /// both states, since a caveat about the benchmark is still worth reading
  /// when the score itself is missing.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? score = value;
    final bool isUnavailable = score == null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.ink,
                  ),
                ),
              ),
              if (score != null)
                Text(
                  score.toStringAsFixed(1),
                  style: AppTypography.numeric(
                    size: 16,
                    color: RlScoreChip.toneFor(palette, score),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _Track(
            fraction: isUnavailable ? 0 : fraction.clamp(0.0, 1.0),
            // The band colour rides the number, not the bar. A bar is a length
            // and already says how good the score is; painting it green or red
            // as well says it twice and leaves the row shouting a verdict from
            // across the card. The one chart ink keeps these reading as
            // measurements, beside every other bar in the app.
            tone: isUnavailable ? palette.hairline : palette.chartBar,
            trackColor: palette.hairline,
          ),
          if (isUnavailable && unavailableReason != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              unavailableReason!,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ],
          if (caption case final String captionText) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              captionText,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({
    required this.fraction,
    required this.tone,
    required this.trackColor,
  });

  final double fraction;
  final Color tone;
  final Color trackColor;

  static const double _height = 6;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(_height / 2)),
      child: Stack(
        children: <Widget>[
          Container(height: _height, color: trackColor),
          // A zero-width fill would still paint a rounded cap and read as a
          // small positive score, which is exactly the lie the unscored state
          // exists to avoid.
          if (fraction > 0)
            FractionallySizedBox(
              widthFactor: fraction,
              child: Container(height: _height, color: tone),
            ),
        ],
      ),
    );
  }
}
