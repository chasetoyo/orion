import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/driver_history.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/history_providers.dart';
import 'progress_screen.dart';

/// The driver's shelf: their quickest clean lap at every layout they have
/// driven.
///
/// Clean laps only, and that is the point rather than a limitation — a best set
/// on a lap that cut a corner becomes, through the Pace ladder, a benchmark
/// every future session is scored against and which the driver can never
/// legitimately beat.
///
/// Reached from the drawer. It is a destination a driver visits between track
/// days rather than during one, so it doesn't earn a tab beside the timer.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) => const HistoryScreen(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<List<ApiPersonalBest>> bests = ref.watch(
      personalBestsProvider,
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.historyTitle, showBackButton: true),
      body: bests.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (List<ApiPersonalBest> value) => value.isEmpty
            ? RlEmptyState(
                icon: Icons.emoji_events_outlined,
                title: strings.historyEmptyTitle,
                message: strings.historyEmptyBody,
              )
            : _Shelf(bests: value),
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.bests});

  final List<ApiPersonalBest> bests;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
      itemCount: bests.length,
      separatorBuilder: (BuildContext context, int _) => Divider(
        height: 1,
        indent: AppSpacing.gutter,
        endIndent: AppSpacing.gutter,
        color: context.palette.hairline,
      ),
      itemBuilder: (BuildContext context, int index) =>
          PersonalBestRow(best: bests[index]),
    );
  }
}

/// One record: where, in what, and how long ago.
class PersonalBestRow extends StatelessWidget {
  const PersonalBestRow({required this.best, super.key});

  final ApiPersonalBest best;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // A best set without a car is still its own row (the server keeps one per
    // layout and vehicle), but it is not labelled as missing one.
    final String detail = <String>[
      if (best.configName case final String name) name,
      if (best.vehicleName case final String vehicle) vehicle,
    ].join(' · ');

    return RlPressable(
      onPressed: () => Navigator.of(context).push(
        ProgressScreen.route(
          trackConfigId: best.trackConfigId,
          vehicleId: best.vehicleId,
          trackName: best.trackName,
          configName: best.configName,
          vehicleName: best.vehicleName,
        ),
      ),
      scale: 0.99,
      semanticLabel: best.trackName ?? strings.sessionsUnknownTrack,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    best.trackName ?? strings.sessionsUnknownTrack,
                    style: context.typography.bodyLarge?.copyWith(
                      color: palette.ink,
                    ),
                  ),
                  if (detail.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      detail,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  LapTime.fromMilliseconds(best.durationMs).label,
                  style: AppTypography.numeric(
                    size: 16,
                    color: palette.success,
                  ),
                ),
                if (best.achievedAt case final DateTime achieved) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    strings.historyAchieved(
                      DateFormatting.mediumDate(
                        achieved.toLocal(),
                        strings.localeName,
                      ),
                    ),
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
