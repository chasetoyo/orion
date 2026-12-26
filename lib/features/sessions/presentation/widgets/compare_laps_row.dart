import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../application/lap_analysis.dart';
import '../../application/session_delta_controller.dart';
import '../session_delta_screen.dart';
import 'lap_comparison_sheet.dart';

/// Picks two laps and opens them against each other.
///
/// Absent with fewer than two clean laps: the server compares no others, and a
/// row that ignores a tap reads as broken.
class CompareLapsRow extends ConsumerWidget {
  const CompareLapsRow({
    required this.sessionId,
    required this.laps,
    super.key,
  });

  final String sessionId;
  final List<StoredLap> laps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Held here so the pair survives until the screen it opens is listening.
    ref.watch(deltaSelectionProvider(sessionId));

    final List<int> comparable = <int>[
      for (final StoredLap lap in laps)
        if (lap.quality.isClean && lap.isClosed && !lap.isOutLap) lap.lapNumber,
    ]..sort();
    if (comparable.length < 2) return const SizedBox.shrink();

    final AppStrings strings = context.strings;
    return RlGroup(
      children: <Widget>[
        RlListRow(
          label: strings.lapsCompareAction,
          glyph: RlGlyphs.swap,
          onTap: () => _compare(context, ref, comparable),
        ),
      ],
    );
  }

  Future<void> _compare(
    BuildContext context,
    WidgetRef ref,
    List<int> comparable,
  ) async {
    // Opens on the lap just driven against the quickest other one.
    final int lap = comparable.last;
    final int best = LapAnalysis.bestAndWorstLap(<StoredLap>[
      for (final StoredLap other in laps)
        if (other.lapNumber != lap) other,
    ]).best!.lapNumber;

    final NavigatorState navigator = Navigator.of(context);
    final ({int lap, int reference})? pair = await showLapComparisonSheet(
      context: context,
      lapNumbers: comparable,
      initialLap: lap,
      initialReference: best,
    );
    if (pair == null || !context.mounted) return;

    ref.read(deltaSelectionProvider(sessionId).notifier)
      ..setLap(pair.lap)
      ..setReference(DeltaReferenceChoice.lap(pair.reference));
    await navigator.push(SessionDeltaScreen.route(sessionId));
  }
}
