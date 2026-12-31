import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver_stats.dart';
import '../../../services/database/stored_track.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_segmented.dart';
import '../../settings/application/units_controller.dart';
import '../../tracks/application/tracks_providers.dart';
import '../application/driver_stats_controller.dart';
import 'widgets/driver_totals_labels.dart';
import 'widgets/large_figure.dart';

/// Which total the screen is splitting up.
enum DriveMetric {
  distance,
  time,
  laps;

  String label(AppStrings strings) => switch (this) {
    distance => strings.whereYouDroveDistance,
    time => strings.whereYouDroveTime,
    laps => strings.profileLaps,
  };

  num of(ApiTrackTotals track) => switch (this) {
    distance => track.distanceM,
    time => track.drivingTimeMs,
    laps => track.lapCount,
  };

  num totalOf(ApiDriverStats stats) => switch (this) {
    distance => stats.distanceM,
    time => stats.drivingTimeMs,
    laps => stats.lapCount,
  };

  String format(num value, UnitSystem units, AppStrings strings) =>
      switch (this) {
        distance => DriverTotalsLabels.distance(
          value.toDouble(),
          units,
          strings,
        ),
        time => DriverTotalsLabels.time(value.toInt(), strings),
        laps => DriverTotalsLabels.count(value.toInt(), strings),
      };
}

/// The all-time totals split by track, most first.
class WhereYouDroveScreen extends ConsumerStatefulWidget {
  const WhereYouDroveScreen({required this.initialMetric, super.key});

  final DriveMetric initialMetric;

  static Route<void> route(DriveMetric metric) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'where_you_drove'),
    builder: (BuildContext context) =>
        WhereYouDroveScreen(initialMetric: metric),
  );

  @override
  ConsumerState<WhereYouDroveScreen> createState() =>
      _WhereYouDroveScreenState();
}

class _WhereYouDroveScreenState extends ConsumerState<WhereYouDroveScreen> {
  late DriveMetric _metric = widget.initialMetric;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ApiDriverStats? stats = ref.watch(driverStatsProvider).valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(title: strings.whereYouDroveTitle, showBackButton: true),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.lg,
          AppSpacing.gutter,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: <Widget>[
          RlSegmented(
            segments: <RlSegment>[
              for (final DriveMetric metric in DriveMetric.values)
                RlSegment(label: metric.label(strings)),
            ],
            selectedIndex: _metric.index,
            onSelected: (int index) =>
                setState(() => _metric = DriveMetric.values[index]),
          ),
          if (stats != null) _Breakdown(stats: stats, metric: _metric),
        ],
      ),
    );
  }
}

class _Breakdown extends ConsumerWidget {
  const _Breakdown({required this.stats, required this.metric});

  final ApiDriverStats stats;
  final DriveMetric metric;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final Map<String, String> names = <String, String>{
      for (final StoredTrack track
          in ref.watch(storedTracksProvider).valueOrNull ??
              const <StoredTrack>[])
        track.id: track.name,
    };
    final List<ApiTrackTotals> rows =
        <ApiTrackTotals>[
          for (final ApiTrackTotals track
              in stats.tracks ?? const <ApiTrackTotals>[])
            if (metric.of(track) > 0) track,
        ]..sort(
          (ApiTrackTotals a, ApiTrackTotals b) =>
              metric.of(b).compareTo(metric.of(a)),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: AppSpacing.xl),
          LargeFigure(
            value: metric.format(metric.totalOf(stats), units, strings),
            unit: metric == DriveMetric.distance
                ? DriverTotalsLabels.distanceUnit(units, strings)
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
          for (final ApiTrackTotals track in rows)
            _TrackShare(
              name: track.trackId == null
                  ? strings.whereYouDroveFreeDrives
                  : names[track.trackId] ?? strings.sessionsUnknownTrack,
              value: metric.format(metric.of(track), units, strings),
              // Against the longest row, so the bars use the whole width.
              share: metric.of(track) / metric.of(rows.first),
            ),
        ],
      ),
    );
  }
}

class _TrackShare extends StatelessWidget {
  const _TrackShare({
    required this.name,
    required this.value,
    required this.share,
  });

  static const double _thickness = 6;

  final String name;
  final String value;
  final double share;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    const BorderRadius corners = BorderRadius.all(
      Radius.circular(AppRadii.pill),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  name,
                  style: context.typography.titleMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                value,
                style: AppTypography.numeric(
                  size: 16,
                  color: palette.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + AppSpacing.xxs),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.hairline,
              borderRadius: corners,
            ),
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: share,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: corners,
                ),
                child: const SizedBox(height: _thickness),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
