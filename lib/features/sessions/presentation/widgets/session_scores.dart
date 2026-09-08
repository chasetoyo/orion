import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_ring_gauge.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_drilldown.dart';
import '../score_drilldowns/score_drilldown_screen.dart';

/// The overall figure as a dome gauge, then the four sub-scores that feed it
/// below it, each a chip in its own "Breakdown" grid.
///
/// **Every figure here is a door.** Each chip opens that score's drilldown —
/// the chart it was measured from, the places to work on, what it was measured
/// against — and the gauge opens Confidence, which is where a withheld
/// headline is explained. A chip used to carry a small info button onto a
/// sheet of copy instead; the drilldown shows that same paragraph *and* the
/// measurement, so the sheet was a second, worse door into one room.
///
/// **Every score is shown out of 10.0** — the wire value, to one decimal
/// place — and **a null score draws its gauge at zero and its chip's value
/// slot as the reason it's missing**, rather than a bare dash. A null overall
/// is not an error — a confidence floor withheld the headline, and the
/// sub-scores below it are real — so it gets the same zero-plus-sentence
/// treatment rather than a special case.
///
/// **Colour carries the same three bands `RlScoreChip` uses** — a low score
/// reads red, not just numerically small — because the point of putting this
/// on the summary at all is to tell a driver what to work on, and a wall of
/// identically-tinted fills doesn't do that.
class SessionScores extends StatelessWidget {
  const SessionScores({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          strings.scoresSection.toUpperCase(),
          style: context.typography.labelSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: _OverallGauge(
            value: summary.scoreOverall,
            caption: summary.scoreOverall != null
                ? strings.scoreOverall
                : ScoreDisplay.explainOrDefault(
                    SessionScore.overall,
                    summary.scoreReasons,
                    strings,
                  ),
            // The headline opens Confidence, not an overall drilldown: there
            // is no chart behind a weighted average of four other numbers,
            // and the one question a missing headline raises — why is it
            // missing — is answered by the recording's own three inputs.
            onTap: () => _open(context, ScoreDrilldown.confidence),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          strings.scoresBreakdownSection.toUpperCase(),
          style: context.typography.labelSmall,
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: 1.7,
          children: <Widget>[
            for (final SessionScore score in SessionScore.subScores)
              _ScoreChip(
                score: score,
                value: summary.score(score),
                reason: ScoreDisplay.explainOrDefault(
                  score,
                  summary.scoreReasons,
                  strings,
                ),
                onTap: () => _open(context, _drilldownFor(score)),
              ),
          ],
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

  void _open(BuildContext context, ScoreDrilldown drilldown) {
    Navigator.of(
      context,
    ).push(ScoreDrilldownScreen.route(sessionId, drilldown));
  }

  static ScoreDrilldown _drilldownFor(SessionScore score) => switch (score) {
    SessionScore.pace => ScoreDrilldown.pace,
    SessionScore.consistency => ScoreDrilldown.consistency,
    SessionScore.control => ScoreDrilldown.control,
    SessionScore.improvement => ScoreDrilldown.improvement,
    // Not in `subScores`, so unreachable from the grid — and Confidence is
    // where a driver asking about the headline actually needs to land.
    SessionScore.overall => ScoreDrilldown.confidence,
  };
}

/// One sub-score as a stat-style chip: its name, its value, and the way into
/// the screen that explains it.
///
/// **The whole chip is the target.** It used to carry a small info button that
/// opened a sheet of copy; the drilldown behind it now shows the chart the
/// score was measured from *and* that same paragraph, so a 16pt secondary
/// affordance nested inside a tappable card would be two doors into one room
/// with the smaller one leading somewhere worse.
class _ScoreChip extends StatelessWidget {
  const _ScoreChip({
    required this.score,
    required this.value,
    required this.reason,
    required this.onTap,
  });

  final SessionScore score;
  final double? value;

  /// Why [value] is null. Unused when it isn't.
  final String reason;

  /// Opens this score's drilldown. Offered **whether or not the score is
  /// there**: a null score's screen is the one that says what would make it
  /// appear, which is more use than the number would have been.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? scoreValue = value;

    final Widget chip = Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  ScoreDisplay.label(score, strings),
                  style: context.typography.labelMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: palette.inkFaint,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xxs),
            child: scoreValue != null
                ? RlScoreChip(score: scoreValue)
                : Text(
                    reason,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
          ),
        ],
      ),
    );

    return RlPressable(
      onPressed: onTap,
      scale: 0.98,
      semanticLabel: ScoreDisplay.label(score, strings),
      child: chip,
    );
  }
}

/// A wire score, 0–10, formatted to one decimal place. Null draws as "--" —
/// the ring still sits at zero, but the number says there's nothing to
/// report rather than claiming a real 0.0.
String _formatted(double? value) =>
    value == null ? '--' : value.clamp(0.0, 10.0).toStringAsFixed(1);

double _fraction(double? value) => (value ?? 0).clamp(0.0, 10.0) / 10;

/// The headline figure: a dome gauge with the score's own number under the
/// arch, and the scale it reads against — 0 and 10 — beside the arc's two
/// feet, which are the points those numbers actually stand for.
class _OverallGauge extends StatelessWidget {
  const _OverallGauge({
    required this.value,
    required this.caption,
    required this.onTap,
  });

  final double? value;

  /// "Overall" when [value] is real; the reason it's missing otherwise.
  final String caption;

  /// Opens the Confidence drilldown. Offered on every session, and load-
  /// bearing on the one case a driver actually asks about: a withheld overall
  /// beside four real sub-scores is a confidence floor, not an error, and this
  /// is the way to the three readings that explain it.
  final VoidCallback onTap;

  static const double _size = 208;
  static const double _strokeWidth = 14;
  static const double _boxHeight = _size / 2 + _strokeWidth / 2;

  /// Clearance between a foot of the arc and the number that labels it.
  static const double _scaleGap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextStyle? scaleStyle = context.typography.labelSmall?.copyWith(
      color: palette.inkFaint,
    );

    return RlPressable(
      onPressed: onTap,
      scale: 0.98,
      semanticLabel: caption,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: _size,
            height: _boxHeight,
            child: Stack(
              // The scale hangs outside the gauge's own box on both sides. A
              // row of three would centre the row instead of the arc, so the
              // dome — and the figure inside it — would sit off the axis its
              // caption is centred on.
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: <Widget>[
                RlRingGauge.half(
                  value: _fraction(value),
                  size: _size,
                  strokeWidth: _strokeWidth,
                  flipped: true,
                  color: value != null
                      ? RlScoreChip.toneFor(palette, value!)
                      : null,
                ),
                // Inside the arch rather than resting on its feet: the dome is
                // there to enclose the figure, and a number sat on the line
                // between the two ends reads as sitting on the scale instead.
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxxl),
                  child: Text(
                    _formatted(value),
                    style: AppTypography.numeric(
                      size: 40,
                      color: value != null ? palette.ink : palette.inkFaint,
                    ),
                  ),
                ),
                // `bottom: 0` puts each label's middle on the foot it names:
                // an end cap's centre is half a stroke up from the flat edge,
                // which is where a line of `labelSmall` centres itself too.
                Positioned(
                  right: _size + _scaleGap,
                  bottom: 0,
                  child: Text('0', style: scaleStyle),
                ),
                Positioned(
                  left: _size + _scaleGap,
                  bottom: 0,
                  child: Text('10', style: scaleStyle),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: context.typography.labelMedium?.copyWith(
              color: palette.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}
