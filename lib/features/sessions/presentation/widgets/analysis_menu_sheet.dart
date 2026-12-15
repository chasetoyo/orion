import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/session_insights_providers.dart';
import '../session_analysis_screen.dart';
import '../session_corners_screen.dart';
import '../session_delta_screen.dart';
import '../session_gg_screen.dart';
import '../session_segments_screen.dart';
import '../session_trace_screen.dart';

/// Where a session's analysis lives, in one place.
///
/// A sheet rather than six icons in the app bar: these are destinations, not
/// controls, and a bar of unlabelled glyphs would make a driver learn six
/// symbols to find the one screen they wanted.
///
/// **Lap comparison is offered even where it will fail.** The layout may have
/// no racing line, and the screen behind this row says so in a sentence about
/// the track — which is a better answer than a row that quietly isn't there
/// and leaves a driver wondering whether the feature exists at all. The one
/// thing it must not do is look like a network error, and it does not.
Future<void> showAnalysisMenuSheet({
  required BuildContext context,
  required String sessionId,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        _AnalysisMenuSheet(sessionId: sessionId),
  );
}

class _AnalysisMenuSheet extends ConsumerWidget {
  const _AnalysisMenuSheet({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    // Warmed here so the comparison screen opens onto an answer rather than a
    // spinner: it is the only destination whose availability the app can
    // decide locally, and the lookup is a map read against the cached catalog.
    ref.watch(sessionHasRacingLineProvider(sessionId));

    void go(Route<void> route) {
      navigator
        ..pop()
        ..push(route);
    }

    return RlSheet(
      title: strings.analysisMenuTitle,
      children: <Widget>[
        RlListRow(
          label: strings.deltaAction,
          icon: Icons.compare_arrows_rounded,
          subtitle: strings.deltaReferenceSessionBestDetail,
          onTap: () => go(SessionDeltaScreen.route(sessionId)),
        ),
        RlListRow(
          label: strings.segmentsTitle,
          icon: Icons.timeline_rounded,
          subtitle: strings.opportunitiesSection,
          onTap: () => go(SessionSegmentsScreen.route(sessionId)),
        ),
        RlListRow(
          label: strings.cornersAction,
          icon: Icons.turn_sharp_right_rounded,
          onTap: () => go(SessionCornersScreen.route(sessionId)),
        ),
        RlListRow(
          label: strings.ggAction,
          icon: Icons.bubble_chart_outlined,
          onTap: () => go(SessionGgScreen.route(sessionId)),
        ),
        RlListRow(
          label: strings.traceAction,
          icon: Icons.map_outlined,
          onTap: () => go(SessionTraceScreen.route(sessionId)),
        ),
        RlListRow(
          label: strings.analysisAction,
          icon: Icons.insights_outlined,
          onTap: () => go(SessionAnalysisScreen.route(sessionId)),
        ),
      ],
    );
  }
}
