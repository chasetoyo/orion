import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_meter_bar.dart';
import '../../application/score_drilldown.dart';
import '../widgets/score_drilldown_view.dart';
import 'drilldown_common.dart';

/// How much the rest of the scores should be trusted, and which of the three
/// inputs is the reason.
///
/// **The only screen in the set that is not about driving.** Every other one
/// says "drive differently"; this one says the recording is thin — remount the
/// phone, get a clearer sky, raise the sample rate — which is a completely
/// different action, and the one thing that explains a session whose headline
/// score is missing.
///
/// The figure is a geometric mean, so one bad input drags the whole thing down.
/// That is deliberate: twenty laps at 3 Hz and 40 m accuracy should not read as
/// trustworthy just because the lap count is high, and three bars are what make
/// that visible.
class ConfidenceDrilldown extends ConsumerWidget {
  const ConfidenceDrilldown({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    if (DrilldownEmptyState.covers(ScoreDrilldown.confidence, summary)) {
      return DrilldownEmptyState(
        drilldown: ScoreDrilldown.confidence,
        summary: summary,
      );
    }

    final double confidence = summary.scoreConfidence!;
    final bool withheld = confidence < kConfidenceFloor;
    final String floor = kConfidenceFloor.toStringAsFixed(2);

    // A reading this session never recorded gets no bar at all. An empty one
    // would be a claim that the GPS was bad, where the truth is that nothing
    // measured it.
    final List<ConfidenceInput> measured = <ConfidenceInput>[
      for (final ConfidenceInput input in ConfidenceInput.values)
        if (input.readingOn(summary) != null) input,
    ];

    return ScoreDrilldownView(
      drilldown: ScoreDrilldown.confidence,
      headline: DrilldownFormat.confidence(confidence),
      // Not the score bands: this figure is 0–1 and its only threshold is the
      // floor the overall is withheld below, so it reads red under it and
      // green over it rather than being sorted into three arbitrary tiers.
      headlineTone: withheld ? palette.scoreLow : palette.scoreHigh,
      subtitle: withheld
          ? strings.confidenceBelowFloor(floor)
          : strings.confidenceAboveFloor(floor),
      blocks: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final ConfidenceInput input in measured)
              _InputBar(input: input, value: input.readingOn(summary)!),
          ],
        ),
        if (measured.length < ConfidenceInput.values.length)
          DrilldownComponentMissing(message: strings.confidenceInputsMissing),
      ],
      contextChip: strings.confidenceChip,
    );
  }
}

/// One input as a bar, with the measurement itself printed under it.
///
/// **Raw, never normalised.** "GPS ±14 m" tells a driver to remount their
/// phone; "0.31" tells them nothing at all, and it is the phone they can go
/// and move.
class _InputBar extends StatelessWidget {
  const _InputBar({required this.input, required this.value});

  final ConfidenceInput input;
  final double value;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final double fraction = input.fractionOf(value);

    return RlMeterBar(
      label: input.label(strings),
      fraction: fraction,
      reading: input.reading(value, strings),
      advice: input.advice(fraction, strings),
    );
  }
}
