import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_ring_gauge.dart';
import '../../../../widgets/rl_score_bar.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/score_display.dart';

/// The overall figure as a dome gauge, then the four sub-scores that feed it
/// below it, each a bar in its own "Breakdown" subsection.
///
/// **Every score is shown out of 100, not 10** — the wire value multiplied
/// by ten — and **a null score draws its gauge or bar at zero**, with the
/// reason it's missing carried alongside rather than a bare dash. A null
/// overall is not an error — a confidence floor withheld the headline, and
/// the sub-scores below it are real — so it gets the same
/// zero-plus-sentence treatment rather than a special case.
///
/// **Colour carries the same three bands `RlScoreBar` and `RlScoreChip`
/// use** — a low score reads red, not just numerically small — because the
/// point of putting this on the summary at all is to tell a driver what to
/// work on, and a wall of identically-tinted fills doesn't do that.
class SessionScores extends StatelessWidget {
  const SessionScores({required this.summary, super.key});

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
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                strings.scoresBreakdownSection.toUpperCase(),
                style: context.typography.labelSmall,
              ),
            ),
            RlIconButton.plain(
              icon: Icon(
                Icons.info_outline_rounded,
                size: 20,
                color: context.palette.inkMuted,
              ),
              semanticLabel: strings.scoresInfoLabel,
              onPressed: () => _showScoreInfoSheet(context, strings),
            ),
          ],
        ),
        for (final SessionScore score in SessionScore.subScores)
          switch (summary.score(score)) {
            final double value => RlScoreBar(
              label: ScoreDisplay.label(score, strings),
              value: value,
              fraction: score.fractionOf(value),
            ),
            null => RlScoreBar.unavailable(
              label: ScoreDisplay.label(score, strings),
              reason: ScoreDisplay.explainOrDefault(
                score,
                summary.scoreReasons,
                strings,
              ),
            ),
          },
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

  void _showScoreInfoSheet(BuildContext context, AppStrings strings) {
    showRlSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.scoresInfoTitle,
        message: strings.scoresInfoBody,
        children: <Widget>[
          RlSheetSection(
            label: strings.scorePace,
            children: <Widget>[_InfoBody(strings.scoresInfoPaceBody)],
          ),
          RlSheetSection(
            label: strings.scoreConsistency,
            children: <Widget>[_InfoBody(strings.scoresInfoConsistencyBody)],
          ),
          RlSheetSection(
            label: strings.scoreControl,
            children: <Widget>[_InfoBody(strings.scoresInfoControlBody)],
          ),
          RlSheetSection(
            label: strings.scoreImprovement,
            children: <Widget>[_InfoBody(strings.scoresInfoImprovementBody)],
          ),
        ],
      ),
    );
  }
}

/// A wire score, 0–10, read out of 100 with the wire's own rounding — never
/// this widget's invention. Null becomes zero on the ring and in the number
/// alike, and the number is dimmed to say so without a second widget.
int _hundred(double? value) => ((value ?? 0) * 10).round();

double _fraction(double? value) => (value ?? 0).clamp(0.0, 10.0) / 10;

/// The same three bands `RlScoreBar._tone` uses, so a score reads the same
/// colour everywhere it appears. A null score plots at zero, which draws no
/// arc regardless of colour, so this is never reached for one.
Color _tone(AppPalette palette, double value) {
  if (value >= 8) return palette.scoreHigh;
  if (value >= 5) return palette.scoreMid;
  return palette.scoreLow;
}

/// The headline figure: a dome gauge with the score's own number under the
/// arch, and the scale it reads against — 0 and 100 — beside the arc's two
/// feet, which are the points those numbers actually stand for.
class _OverallGauge extends StatelessWidget {
  const _OverallGauge({required this.value, required this.caption});

  final double? value;

  /// "Overall" when [value] is real; the reason it's missing otherwise.
  final String caption;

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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: _size,
          height: _boxHeight,
          child: Stack(
            // The scale hangs outside the gauge's own box on both sides. A
            // row of three would centre the row instead of the arc, and
            // "100" is three digits against one, so the dome — and the
            // figure inside it — would sit off the axis its caption is
            // centred on.
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: <Widget>[
              RlRingGauge.half(
                value: _fraction(value),
                size: _size,
                strokeWidth: _strokeWidth,
                flipped: true,
                color: value != null ? _tone(palette, value!) : null,
              ),
              // Inside the arch rather than resting on its feet: the dome is
              // there to enclose the figure, and a number sat on the line
              // between the two ends reads as sitting on the scale instead.
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                child: Text(
                  '${_hundred(value)}',
                  style: AppTypography.numeric(
                    size: 48,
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
                child: Text('100', style: scaleStyle),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: context.typography.labelMedium?.copyWith(
            color: palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

/// One paragraph of copy inside a sheet section.
class _InfoBody extends StatelessWidget {
  const _InfoBody(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: context.typography.bodyMedium?.copyWith(
        color: context.palette.inkMuted,
      ),
    );
  }
}
