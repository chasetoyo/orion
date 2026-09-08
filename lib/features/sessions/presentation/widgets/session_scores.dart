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
import '../../../../widgets/rl_sheet.dart';
import '../../application/score_display.dart';

/// The overall figure as a dome gauge, then the four sub-scores that feed it
/// below it, each a chip in its own "Breakdown" grid — title and value, with
/// its own info button rather than one sheet explaining all four at once.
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
}

/// One sub-score as a stat-style chip: its name, its value, and an info
/// button that explains that score alone — the breakdown used to spend one
/// sheet explaining all four at once, but a driver tapping in from a single
/// chip wants the one answer, not a scroll past three others.
class _ScoreChip extends StatelessWidget {
  const _ScoreChip({
    required this.score,
    required this.value,
    required this.reason,
  });

  final SessionScore score;
  final double? value;

  /// Why [value] is null. Unused when it isn't.
  final String reason;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? scoreValue = value;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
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
              // A 44pt target would eat most of the chip's own height, so
              // this trades the title-bar minimum for a smaller one — an
              // in-card secondary affordance, not the primary way anything
              // here is reached.
              RlPressable(
                onPressed: () => _showInfoSheet(context, strings),
                scale: 0.85,
                semanticLabel: strings.scoresInfoLabel,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: palette.inkFaint,
                  ),
                ),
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
  }

  void _showInfoSheet(BuildContext context, AppStrings strings) {
    showRlSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: ScoreDisplay.label(score, strings),
        children: <Widget>[_InfoBody(ScoreDisplay.infoBody(score, strings))],
      ),
    );
  }
}

/// A wire score, 0–10, formatted to one decimal place. Null draws as "--" —
/// the ring still sits at zero, but the number says there's nothing to
/// report rather than claiming a real 0.0.
String _formatted(double? value) =>
    value == null ? '--' : value.clamp(0.0, 10.0).toStringAsFixed(1);

double _fraction(double? value) => (value ?? 0).clamp(0.0, 10.0) / 10;

/// The same three bands `RlScoreChip._tone` uses, so a score reads the same
/// colour everywhere it appears. A null score plots at zero, which draws no
/// arc regardless of colour, so this is never reached for one.
Color _tone(AppPalette palette, double value) {
  if (value >= 8) return palette.scoreHigh;
  if (value >= 5) return palette.scoreMid;
  return palette.scoreLow;
}

/// The headline figure: a dome gauge with the score's own number under the
/// arch, and the scale it reads against — 0 and 10 — beside the arc's two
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
                color: value != null ? _tone(palette, value!) : null,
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
