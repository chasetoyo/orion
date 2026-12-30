import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/score_display.dart';

/// What a screen's figures are, in words: one [line] for the page and the rest
/// for the sheet its info button opens.
///
/// A score never says how it is worked out. No weights, bands, example scores
/// or lap minimums: that is internal. Timings may, in [measured].
class ScreenExplanation {
  const ScreenExplanation({
    required this.title,
    required this.line,
    required this.measures,
    required this.means,
    this.measured,
    this.term,
    this.termMeans,
  });

  factory ScreenExplanation.score(SessionScore score, AppStrings strings) {
    final String title = score == SessionScore.overall
        ? strings.driverScoreTitle
        : ScoreDisplay.label(score, strings);
    return switch (score) {
      SessionScore.overall => ScreenExplanation(
        title: title,
        line: strings.explainOverallLine,
        measures: strings.explainOverallMeasures,
        means: strings.explainOverallMeans,
      ),
      SessionScore.pace => ScreenExplanation(
        title: title,
        line: strings.explainPaceLine,
        measures: strings.explainPaceMeasures,
        means: strings.explainPaceMeans,
      ),
      SessionScore.consistency => ScreenExplanation(
        title: title,
        line: strings.explainConsistencyLine,
        measures: strings.explainConsistencyMeasures,
        means: strings.explainConsistencyMeans,
      ),
      SessionScore.control => ScreenExplanation(
        title: title,
        line: strings.explainControlLine,
        measures: strings.explainControlMeasures,
        means: strings.explainControlMeans,
        term: strings.explainControlPeak,
        termMeans: strings.explainControlPeakMeans,
      ),
      SessionScore.execution => ScreenExplanation(
        title: title,
        line: strings.explainExecutionLine,
        measures: strings.explainExecutionMeasures,
        means: strings.explainExecutionMeans,
      ),
      SessionScore.improvement => ScreenExplanation(
        title: title,
        line: strings.explainImprovementLine,
        measures: strings.explainImprovementMeasures,
        means: strings.explainImprovementMeans,
      ),
    };
  }

  factory ScreenExplanation.timeLost(AppStrings strings) => ScreenExplanation(
    title: strings.timeLostTitle,
    line: strings.explainTimeLostLine,
    measures: strings.explainTimeLostMeasures,
    measured: strings.explainTimeLostMeasured,
    means: strings.explainTimeLostMeans,
  );

  factory ScreenExplanation.turns(AppStrings strings) => ScreenExplanation(
    title: strings.turnsTitle,
    line: strings.explainTurnsLine,
    measures: strings.explainTurnsMeasures,
    measured: strings.explainTurnsMeasured,
    means: strings.explainTurnsMeans,
  );

  /// The Turns page on phone GPS, which shows sectors instead.
  factory ScreenExplanation.sectors(AppStrings strings) => ScreenExplanation(
    title: strings.turnsTitle,
    line: strings.explainSectorsLine,
    measures: strings.explainSectorsMeasures,
    measured: strings.explainSectorsMeasured,
    means: strings.explainSectorsMeans,
  );

  final String title;
  final String line;
  final String measures;
  final String? measured;
  final String means;

  /// A figure on the page that needs its own sentence, and that sentence.
  final String? term;
  final String? termMeans;
}

/// [ScreenExplanation.line], as the page shows it.
class ExplanationLine extends StatelessWidget {
  const ExplanationLine(this.explanation, {this.textAlign, super.key});

  final ScreenExplanation explanation;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    explanation.line,
    textAlign: textAlign,
    style: context.typography.bodyMedium,
  );
}

/// The title bar's info button, which opens the whole explanation.
class ExplanationButton extends StatelessWidget {
  const ExplanationButton(this.explanation, {super.key});

  final ScreenExplanation explanation;

  @override
  Widget build(BuildContext context) => RlIconButton(
    icon: const RlGlyph(RlGlyphs.infoAbout),
    semanticLabel: context.strings.explainOpen(explanation.title),
    onPressed: () => showRlSheet<void>(
      context: context,
      builder: (BuildContext _) => _ExplanationSheet(explanation),
    ),
  );
}

class _ExplanationSheet extends StatelessWidget {
  const _ExplanationSheet(this.explanation);

  final ScreenExplanation explanation;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlSheet(
      title: explanation.title,
      children: <Widget>[
        _Section(
          heading: strings.explainMeasuresHeading,
          body: explanation.measures,
        ),
        if (explanation.measured case final String measured) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          _Section(heading: strings.explainMeasuredHeading, body: measured),
        ],
        const SizedBox(height: AppSpacing.xl),
        _Section(heading: strings.explainMeansHeading, body: explanation.means),
        if (explanation.termMeans case final String body) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: explanation.term,
                  style: TextStyle(
                    color: context.palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(text: ' $body'),
              ],
            ),
            style: context.typography.bodyMedium,
          ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.heading, required this.body});

  final String heading;
  final String body;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(
          heading,
          style: context.typography.bodyMedium?.copyWith(
            color: context.palette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.xxs),
      Text(body, style: context.typography.bodyMedium),
    ],
  );
}
