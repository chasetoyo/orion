import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_empty_state.dart';
import '../../../../widgets/rl_notice.dart';
import '../../application/score_drilldown.dart';

/// The screen a driver gets instead of a chart when the score is null.
///
/// **This is content, not a failure.** "Pace unavailable, this is your first
/// visit here" is a better screen than a grey dash, because it says what would
/// make the number appear. Nothing on this path substitutes a neutral 5.0, a
/// track record, another driver's lap or a target time for the missing figure.
class DrilldownEmptyState extends StatelessWidget {
  const DrilldownEmptyState({
    required this.drilldown,
    required this.summary,
    super.key,
  });

  final ScoreDrilldown drilldown;
  final StoredSessionSummary summary;

  /// Whether [drilldown]'s figure is missing on [summary], and so whether this
  /// screen is what the driver should be shown.
  ///
  /// Confidence is the exception the `switch` makes explicit: it carries no
  /// entry in `score_reasons` because it is never withheld for a reason — it
  /// is either measured or the session predates the field.
  static bool covers(ScoreDrilldown drilldown, StoredSessionSummary summary) =>
      switch (drilldown.score) {
        final SessionScore score => summary.score(score) == null,
        null => summary.scoreConfidence == null,
      };

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    if (drilldown == ScoreDrilldown.confidence) {
      return RlEmptyState(
        icon: Icons.speed_outlined,
        title: strings.confidenceUnavailableTitle,
        message: strings.confidenceUnavailableBody,
      );
    }

    final ScoreDrilldownEmpty empty = ScoreDrilldownCopy.emptyState(
      drilldown: drilldown,
      reasons: summary.scoreReasons,
      strings: strings,
      cleanLapCount: summary.cleanLapCount,
    );

    return RlEmptyState(
      icon: _icon(summary.scoreReasons.reasonFor(drilldown.score!)),
      title: empty.title,
      message: empty.body,
    );
  }

  static IconData _icon(ScoreReason? reason) => switch (reason) {
    ScoreReason.noLaps => Icons.explore_outlined,
    ScoreReason.noReference => Icons.flag_outlined,
    ScoreReason.noGripEnvelope => Icons.phone_iphone_rounded,
    ScoreReason.insufficientSamples => Icons.satellite_alt_outlined,
    _ => Icons.timeline_rounded,
  };
}

/// A quiet line saying a component this session was analysed before is simply
/// not there.
///
/// **Deliberately not an error and not a retry prompt.** The analysis pipeline
/// fills these in and the sweeper only visits sessions with no summary at all,
/// so a session scored before the components shipped will carry nulls until
/// something re-scores it. Nothing the driver can do changes that, and nothing
/// here approximates the missing figure from what did arrive.
class DrilldownComponentMissing extends StatelessWidget {
  const DrilldownComponentMissing({required this.message, super.key});

  /// What specifically is absent, in the screen's own words — "lap times are
  /// here, but the spread isn't". Falls back to the generic sentence when a
  /// screen has nothing more specific to say.
  final String message;

  @override
  Widget build(BuildContext context) =>
      RlNotice(message: message, tone: RlNoticeTone.info);
}

/// A tappable row that leaves the drilldown for a fuller screen — the trace
/// map, the cross-session chart.
///
/// Small on purpose: these are the third block of a screen whose first two
/// blocks are the answer, and a full-width button here would compete with the
/// ranked list for the one decision a driver is meant to leave with.
class DrilldownLink extends StatelessWidget {
  const DrilldownLink({
    required this.label,
    required this.onTap,
    this.icon = Icons.chevron_right_rounded,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.accent,
                ),
              ),
            ),
            Icon(icon, size: 18, color: palette.accent),
          ],
        ),
      ),
    );
  }
}

/// Formatting shared by the five bodies.
abstract final class DrilldownFormat {
  /// A sub-score, 0–10, to one decimal.
  ///
  /// **Never a percentage, never stars, never a grade.** 5.0 is the neutral
  /// midpoint for Pace and Improvement — matching your benchmark, or a flat
  /// session — and a "50%" would read as a fail for a driver who did neither
  /// well nor badly.
  static String score(double value) => value.toStringAsFixed(1);

  /// The confidence figure, 0–1, to two decimals. A different scale from
  /// [score] and formatted separately so the two can never be confused.
  static String confidence(double value) => value.toStringAsFixed(2);

  /// Milliseconds as unsigned seconds — "0.42", "1.83".
  static String seconds(int milliseconds, {int decimals = 2}) =>
      (milliseconds.abs() / 1000).toStringAsFixed(decimals);

  /// Milliseconds as signed seconds, with a true minus sign rather than a
  /// hyphen: "+1.80", "−1.30". The sign is never dropped, including for a
  /// dead-even zero, so a tie doesn't read as a missing value.
  static String signedSeconds(int milliseconds, {int decimals = 2}) {
    final String sign = milliseconds < 0 ? '−' : '+';
    return '$sign${seconds(milliseconds, decimals: decimals)}';
  }
}
