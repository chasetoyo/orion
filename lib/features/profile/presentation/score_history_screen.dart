import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/scoring/score_band.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../sessions/application/session_listing.dart';
import '../../sessions/presentation/session_summary_screen.dart';
import '../../sessions/presentation/widgets/session_row.dart';
import '../application/driver_history.dart';
import 'widgets/large_figure.dart';
import 'widgets/score_history_chart.dart';

/// Every scored session: the average and the best, the run of them over time,
/// and the sessions themselves with the highest first.
class ScoreHistoryScreen extends ConsumerWidget {
  const ScoreHistoryScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'score_history'),
    builder: (BuildContext context) => const ScoreHistoryScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final DriverHistory? history = ref.watch(driverHistoryProvider);
    final List<StoredSession> sessions =
        history?.highestFirst ?? const <StoredSession>[];

    return RlScaffold(
      appBar: RlAppBar(title: strings.scoreHistoryTitle, showBackButton: true),
      body: ListView.builder(
        padding: EdgeInsets.only(
          top: AppSpacing.lg,
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: sessions.isEmpty ? 0 : sessions.length + 1,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) return _Overview(history: history!);
          final StoredSession session = sessions[index - 1];
          return SessionRow(
            listing: SyncedSessionListing(session: session),
            onTap: () => Navigator.of(
              context,
            ).push(SessionSummaryScreen.route(session.id)),
          );
        },
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.history});

  final DriverHistory history;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final double average = history.averageScore!;
    final int shownAverage = ScoreScale.shown(average);
    final int highest = ScoreScale.shown(history.best!.summary!.scoreOverall!);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _Headline(
                value: '$shownAverage',
                label: strings.scoreHistoryAverage,
              ),
              const SizedBox(width: AppSpacing.xxl + AppSpacing.sm),
              _Headline(value: '$highest', label: strings.scoreHistoryHighest),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ScoreHistoryChart(
            scores: <double>[
              for (final StoredSession session in history.scored)
                session.summary!.scoreOverall!,
            ],
            average: average,
            semanticLabel: strings.scoreHistoryChart(
              history.scored.length,
              shownAverage,
              highest,
            ),
          ),
          _Months(history: history),
          const SizedBox(height: AppSpacing.md),
          const _Legend(),
          RlSectionHeader(
            label: strings.scoreHistoryOrder,
            padding: const EdgeInsets.only(
              top: AppSpacing.section,
              bottom: AppSpacing.sm + AppSpacing.xxs,
            ),
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      LargeFigure(value: value),
      const SizedBox(height: AppSpacing.xs),
      Text(label, style: context.typography.bodySmall),
    ],
  );
}

/// When the first and last dots were driven.
class _Months extends StatelessWidget {
  const _Months({required this.history});

  final DriverHistory history;

  @override
  Widget build(BuildContext context) {
    final String locale = context.strings.localeName;
    final DateTime? first = history.scored.first.startedAt;
    final DateTime? last = history.scored.last.startedAt;
    if (first == null || last == null) return const SizedBox.shrink();
    final String from = DateFormatting.monthYear(first.toLocal(), locale);
    final String to = DateFormatting.monthYear(last.toLocal(), locale);
    return Row(
      mainAxisAlignment: from == to
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(from, style: context.typography.bodySmall),
        if (from != to) Text(to, style: context.typography.bodySmall),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Row(
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.accent.withValues(alpha: 0.6),
            shape: BoxShape.circle,
          ),
          child: const SizedBox.square(dimension: 8),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(strings.scoreHistorySession, style: context.typography.bodySmall),
        const SizedBox(width: AppSpacing.lg),
        for (int i = 0; i < 2; i++) ...<Widget>[
          ColoredBox(
            color: palette.ink,
            child: const SizedBox(width: 5, height: 1.5),
          ),
          SizedBox(width: i == 0 ? AppSpacing.xs : AppSpacing.sm),
        ],
        Text(strings.scoreHistoryAverage, style: context.typography.bodySmall),
      ],
    );
  }
}
