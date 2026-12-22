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
import '../../../widgets/rl_best_mark.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/history_providers.dart';
import 'widgets/progress_chart.dart';

/// Am I getting faster here?
///
/// One point per session, and **only sessions with at least one clean lap
/// appear** — a session spent entirely in traffic isn't evidence about pace,
/// and plotting it would draw a regression the driver never had.
///
/// *"1.2s faster at Laguna than in May"* is the line this screen exists to
/// say, so the improvement figure leads and the chart supports it.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({
    required this.trackConfigId,
    required this.vehicleId,
    this.trackName,
    this.configName,
    this.vehicleName,
    super.key,
  });

  static Route<void> route({
    required String trackConfigId,
    required String? vehicleId,
    String? trackName,
    String? configName,
    String? vehicleName,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => ProgressScreen(
        trackConfigId: trackConfigId,
        vehicleId: vehicleId,
        trackName: trackName,
        configName: configName,
        vehicleName: vehicleName,
      ),
    );
  }

  final String trackConfigId;

  /// Null narrows nothing — see [ProgressKey]. It is not the same as an empty
  /// string, which asks for the sessions recorded without a vehicle.
  final String? vehicleId;

  final String? trackName;
  final String? configName;
  final String? vehicleName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProgress> progress = ref.watch(
      progressProvider((trackConfigId: trackConfigId, vehicleId: vehicleId)),
    );

    return RlScaffold(
      appBar: RlAppBar(
        title: trackName ?? strings.progressTitle,
        eyebrow: <String>[
          if (configName case final String name) name,
          if (vehicleName case final String name) name,
        ].join(' · '),
        showBackButton: true,
      ),
      body: progress.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (ApiProgress value) => value.isEmpty
            ? RlEmptyState(
                icon: Icons.show_chart_rounded,
                title: strings.progressEmptyTitle,
                message: strings.progressEmptyBody,
              )
            : _Body(progress: value),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.progress});

  final ApiProgress progress;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? improvement = progress.improvementMs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.lg,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        if (progress.personalBestMs case final int best) ...<Widget>[
          Text(
            LapTime.fromMilliseconds(best).label,
            style: AppTypography.numeric(size: 32, color: palette.best),
          ),
          Text(
            strings.progressPersonalBest,
            style: context.typography.labelMedium?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // The retention line — and its absence is a state of its own. One
        // session is a data point, not a direction, and `improvement_ms` is
        // null there rather than zero; rendering a null as "0.0s faster" would
        // claim a plateau nobody has demonstrated.
        Text(
          switch (improvement) {
            null => strings.progressSingleSession,
            final int gain when gain > 0 => strings.progressImprovedBy(
              (gain / 1000).toStringAsFixed(2),
            ),
            final int loss when loss < 0 => strings.progressSlowerBy(
              (loss.abs() / 1000).toStringAsFixed(2),
            ),
            _ => strings.progressSessionCount(progress.points.length),
          },
          style: context.typography.bodyMedium?.copyWith(
            color: switch (improvement) {
              null => palette.inkMuted,
              final int gain when gain > 0 => palette.success,
              final int loss when loss < 0 => palette.danger,
              _ => palette.inkMuted,
            },
          ),
        ),

        const SizedBox(height: AppSpacing.xl),
        SizedBox(height: 180, child: ProgressChart(progress: progress)),
        const SizedBox(height: AppSpacing.xl),

        for (final ApiProgressPoint point in progress.points.reversed)
          _PointRow(
            point: point,
            isBest: point.bestLapMs == progress.personalBestMs,
          ),
      ],
    );
  }
}

class _PointRow extends StatelessWidget {
  const _PointRow({required this.point, required this.isBest});

  final ApiProgressPoint point;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              switch (point.sessionDate) {
                final DateTime date => DateFormatting.mediumDate(
                  date.toLocal(),
                  strings.localeName,
                ),
                null => '—',
              },
              style: context.typography.bodyMedium?.copyWith(
                color: palette.ink,
              ),
            ),
          ),
          Text(
            strings.opportunitiesBacking(point.cleanLapCount),
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          if (isBest) const RlBestMark(),
          Text(
            LapTime.fromMilliseconds(point.bestLapMs).label,
            style: AppTypography.numeric(
              size: 15,
              color: isBest ? palette.best : palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
