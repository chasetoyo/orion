import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/sessions_providers.dart';
import 'widgets/score_detail.dart';

/// The overall score and the four sub-scores behind it. Each row opens its
/// own drilldown; the time-loss ranking and theoretical best live on the
/// coaching screen.
class SessionScoresScreen extends ConsumerWidget {
  const SessionScoresScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionScoresScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final StoredSession? session = ref
        .watch(sessionByIdProvider(sessionId))
        .valueOrNull;
    final StoredSessionSummary? summary = session?.summary;
    final String? eyebrow = session == null
        ? null
        : <String>[
            ?session.trackName,
            if (session.startedAt case final DateTime started)
              DateFormatting.dayOfWeekDate(started, context.strings.localeName),
          ].join(' · ');

    return RlScaffold(
      appBar: RlAppBar(
        title: context.strings.scoreDetailTitle,
        eyebrow: eyebrow,
        showBackButton: true,
      ),
      body: summary == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.page,
                AppSpacing.page,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                ScoreDetail(sessionId: sessionId, summary: summary),
                if ((summary.scoreVersion ?? 0) > 0 &&
                    (summary.scoreVersion ?? 0) < 3) ...<Widget>[
                  // Scores from an older scorer are not comparable with
                  // current ones, and were never backfilled.
                  const SizedBox(height: AppSpacing.lg),
                  RlNotice(
                    message: context.strings.scoreVersionLegacy,
                    tone: RlNoticeTone.info,
                  ),
                ],
              ],
            ),
    );
  }
}
