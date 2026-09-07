import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_score_bar.dart';
import '../../application/score_display.dart';

/// The four sub-scores, the headline they feed, and the confidence behind all
/// five.
///
/// Three rules hold this together, and each of them is the reason a field
/// exists on the wire at all:
///
/// * **A null score renders its reason, never a number.** Not `0`, not `5.0`,
///   not a dash. *"Not enough clean laps"* is a true and useful thing to tell
///   a driver; a blank is not.
/// * **A null overall with sub-scores present is not an error.** It is a
///   confidence floor. The sub-scores are drawn as usual and the explanation
///   goes where the headline would be.
/// * **The overall is never recomputed here.** A null sub-score's weight is
///   redistributed server-side, so the figure that arrives is already right
///   and a local weighted average of what happens to be non-null would not be.
class SessionScores extends StatelessWidget {
  const SessionScores({required this.summary, this.vehicleName, super.key});

  final StoredSessionSummary summary;

  /// Names the car in the Pace caption when the benchmark came from this one.
  /// Absent leaves the caption vehicle-less rather than guessing.
  final String? vehicleName;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlSectionHeader(label: strings.scoresSection),
        _Headline(summary: summary),
        const SizedBox(height: AppSpacing.md),
        for (final SessionScore score in SessionScore.subScores)
          _ScoreRow(score: score, summary: summary, vehicleName: vehicleName),
        if (summary.paceReferenceSource?.isEstimated ?? false) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          RlNotice(
            message: strings.paceReferenceScaledCaveat,
            tone: RlNoticeTone.info,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(
          strings.scoreControlRangeNote,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
        // Scores from an older scorer are not comparable with current ones —
        // rows were never backfilled — so a session that predates v2 says so
        // rather than inviting a comparison that doesn't hold.
        if ((summary.scoreVersion ?? 0) > 0 &&
            (summary.scoreVersion ?? 0) < 3) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          RlNotice(
            message: strings.scoreVersionLegacy,
            tone: RlNoticeTone.info,
          ),
        ],
      ],
    );
  }
}

/// The overall figure — or, when the recording can't carry one, the sentence
/// that replaces it.
class _Headline extends StatelessWidget {
  const _Headline({required this.summary});

  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;
    final String? confidence = ScoreDisplay.confidence(
      summary.scoreConfidence,
      strings,
    );

    return Center(
      child: Column(
        children: <Widget>[
          if (overall != null)
            Text(
              overall.toStringAsFixed(1),
              style: AppTypography.numeric(size: 36, color: palette.ink),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                ScoreDisplay.explainOrDefault(
                  SessionScore.overall,
                  summary.scoreReasons,
                  strings,
                ),
                textAlign: TextAlign.center,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            strings.scoreOverall,
            style: context.typography.labelMedium?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          if (confidence != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              confidence,
              style: context.typography.labelSmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.score,
    required this.summary,
    required this.vehicleName,
  });

  final SessionScore score;
  final StoredSessionSummary summary;
  final String? vehicleName;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final double? value = summary.score(score);
    final String label = ScoreDisplay.label(score, strings);
    final String? caption = score == SessionScore.pace
        ? _paceCaption(strings)
        : null;

    if (value == null) {
      return RlScoreBar.unavailable(
        label: label,
        reason: ScoreDisplay.explainOrDefault(
          score,
          summary.scoreReasons,
          strings,
        ),
        caption: caption,
      );
    }

    return RlScoreBar(
      label: label,
      value: value,
      // The score's own range, not `value / 10` — see [SessionScore.floor].
      fraction: score.fractionOf(value),
      caption: caption,
    );
  }

  /// What Pace was measured against, in words.
  ///
  /// A bare "6.4" says nothing a driver can act on; "2.1s off your best here"
  /// is the same number with its meaning attached. Null when the benchmark is
  /// missing entirely, which is the [ScoreReason.noReference] case the bar
  /// already explains.
  String? _paceCaption(AppStrings strings) {
    final LapTime? reference = summary.paceReference;
    final LapTime? best = summary.bestLap;
    if (reference == null || best == null) return null;

    final String delta = best.deltaLabel(reference);
    final int gap = best.milliseconds - reference.milliseconds;
    // The benchmark deliberately excludes the session being scored, so
    // beating it is a new record here rather than a rounding artefact — and
    // "matching your best" would be the one reading that undersells it.
    if (gap < 0) {
      return strings.paceReferenceAhead((-gap / 1000).toStringAsFixed(2));
    }
    if (gap == 0) return strings.paceReferenceOnPace;

    return switch (summary.paceReferenceSource) {
      PaceReferenceSource.personalBestScaled => strings.paceReferenceScaled(
        delta,
      ),
      PaceReferenceSource.personalBestVehicle => switch (vehicleName) {
        final String vehicle => strings.paceReferenceVehicle(delta, vehicle),
        null => strings.paceReferenceOwnBest(delta),
      },
      null => strings.paceReferenceOwnBest(delta),
    };
  }
}
