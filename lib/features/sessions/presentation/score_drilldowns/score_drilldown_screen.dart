import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_app_bar.dart';
import '../../../../widgets/rl_empty_state.dart';
import '../../../../widgets/rl_scaffold.dart';
import '../../application/score_drilldown.dart';
import '../../application/sessions_providers.dart';
import 'confidence_drilldown.dart';
import 'consistency_drilldown.dart';
import 'control_drilldown.dart';
import 'improvement_drilldown.dart';
import 'pace_drilldown.dart';

/// One score, opened up: the chart it was measured from, the places to work
/// on, and what it was measured against.
///
/// **One screen for all five**, chosen by [drilldown]. The five bodies differ
/// in what they draw, not in how they are laid out — see [ScoreDrilldownView] —
/// and they share this shell so the loading, not-found and still-analysing
/// paths are written once instead of five times.
class ScoreDrilldownScreen extends ConsumerWidget {
  const ScoreDrilldownScreen({
    required this.sessionId,
    required this.drilldown,
    super.key,
  });

  static Route<void> route(String sessionId, ScoreDrilldown drilldown) {
    return MaterialPageRoute<void>(
      builder: (_) =>
          ScoreDrilldownScreen(sessionId: sessionId, drilldown: drilldown),
    );
  }

  final String sessionId;
  final ScoreDrilldown drilldown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    // Watched for its side effect, exactly as the summary screen does: it
    // fills in an analysis the background sync hasn't reached. A drilldown is
    // usually reached *from* that screen, so this is normally a cache hit —
    // but it is also a valid deep link, and a screen that assumed a warm cache
    // would render blank when opened cold.
    final AsyncValue<SessionSummaryFetch> fetch = ref.watch(
      sessionSummaryFetchProvider(sessionId),
    );
    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(sessionId),
    );
    final StoredSession? value = session.valueOrNull;
    final StoredSessionSummary? summary = value?.summary;

    // The list's card projection carries a headline score and nothing behind
    // it. Drawing from that would flash a chart with no components in it
    // before the real analysis lands a moment later.
    final bool awaitingDetail =
        fetch.isLoading && !(summary?.isDetailed ?? false);
    final AppFailure? failure = fetch.valueOrNull?.failure;

    return RlScaffold(
      appBar: RlAppBar(
        title: drilldown.title(strings),
        eyebrow: value?.trackName,
        showBackButton: true,
      ),
      body: switch (summary) {
        _ when session.isLoading || awaitingDetail => const SizedBox.shrink(),
        _ when failure != null => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: failure.describe(strings),
        ),
        // No analysis at all: nothing to open up yet. The summary screen says
        // whether that is a session still being scored or one that never will
        // be, and it says it beside the whole scorecard rather than behind one
        // of its five figures.
        null => RlEmptyState(
          icon: Icons.hourglass_top_rounded,
          title: strings.sessionSummaryScoringTitle,
          message: strings.sessionSummaryScoringBody,
        ),
        final StoredSessionSummary summary => switch (drilldown) {
          ScoreDrilldown.pace => PaceDrilldown(
            sessionId: sessionId,
            summary: summary,
          ),
          ScoreDrilldown.consistency => ConsistencyDrilldown(
            sessionId: sessionId,
            summary: summary,
          ),
          ScoreDrilldown.control => ControlDrilldown(
            sessionId: sessionId,
            summary: summary,
          ),
          ScoreDrilldown.improvement => ImprovementDrilldown(
            sessionId: sessionId,
            summary: summary,
            trackConfigId: value?.trackConfigId,
          ),
          ScoreDrilldown.confidence => ConfidenceDrilldown(
            sessionId: sessionId,
            summary: summary,
          ),
        },
      },
    );
  }
}
