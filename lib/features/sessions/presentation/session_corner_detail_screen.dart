import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import '../../tracks/application/track_config_names.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'session_gg_screen.dart';
import 'widgets/apex_ruler.dart';

/// One corner, lap by lap, and the two coaching pairs that explain it.
///
/// * **Apex speed, best against typical** — the most predictive single input
///   to lap time and the only number here a driver can act on mid-corner.
/// * **Brake point, best against typical** — which explains the first. An
///   early brake point with a low apex is a different mistake from a late one
///   with a low apex, and only the second is fixed by braking later.
///
/// And the driver's own apex is drawn against the layout's, because reaching
/// minimum speed forty metres early *is* turning in early — a fact neither
/// number states on its own.
class SessionCornerDetailScreen extends ConsumerWidget {
  const SessionCornerDetailScreen({
    required this.sessionId,
    required this.cornerIndex,
    super.key,
  });

  static Route<void> route({
    required String sessionId,
    required int cornerIndex,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionCornerDetailScreen(
        sessionId: sessionId,
        cornerIndex: cornerIndex,
      ),
    );
  }

  final String sessionId;
  final int cornerIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionCorners> corners = ref.watch(
      sessionCornersProvider(sessionId),
    );

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.cornerLabel(cornerIndex + 1),
        showBackButton: true,
      ),
      body: corners.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (ApiSessionCorners value) {
          final ApiCornerSummary? summary = _summaryOf(value);
          if (summary == null) {
            return RlEmptyState(
              icon: Icons.turn_sharp_right_rounded,
              title: strings.cornersEmptyTitle,
              message: strings.cornersEmptyBody,
            );
          }
          return _Body(
            sessionId: sessionId,
            summary: summary,
            laps: value.lapsThrough(cornerIndex),
          );
        },
      ),
    );
  }

  ApiCornerSummary? _summaryOf(ApiSessionCorners corners) {
    for (final ApiCornerSummary summary in corners.summaries) {
      if (summary.cornerIndex == cornerIndex) return summary;
    }
    return null;
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.sessionId,
    required this.summary,
    required this.laps,
  });

  final String sessionId;
  final ApiCornerSummary summary;
  final List<ApiLapCorner> laps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        _PairCard(
          title: strings.cornerMinSpeed,
          bestLabel: strings.cornerApexBest,
          bestValue: Speed.fromMph(
            summary.bestMinSpeedMph,
          ).label(units, strings),
          medianLabel: strings.cornerApexMedian,
          medianValue: Speed.fromMph(
            summary.medianMinSpeedMph,
          ).label(units, strings),
          footnote: summary.deficitMph < 0.5
              ? strings.cornerOnPace
              : strings.cornerDeficit(
                  Speed.fromMph(summary.deficitMph).label(units, strings),
                ),
          footnoteTone: summary.deficitMph < 0.5
              ? palette.success
              : palette.danger,
        ),
        const SizedBox(height: AppSpacing.md),
        _PairCard(
          title: strings.cornerBrakePoint,
          bestLabel: strings.cornerBrakePointBest,
          bestValue: _metres(summary.bestBrakePointM, units, strings),
          medianLabel: strings.cornerBrakePointMedian,
          medianValue: _metres(summary.medianBrakePointM, units, strings),
          footnote: _brakePointCopy(strings, units),
          footnoteTone: palette.inkMuted,
        ),

        // Where the driver actually slowed most, against where the layout says
        // the corner is. Only drawn when the layout carries an apex to compare
        // against — most seeded ones do not, and an unanchored marker would be
        // a comparison against nothing.
        const SizedBox(height: AppSpacing.md),
        _ApexComparison(sessionId: sessionId, laps: laps, units: units),

        RlSectionHeader(label: strings.cornersSection),
        for (final ApiLapCorner lap in laps)
          _LapRow(corner: lap, units: units, summary: summary),

        const SizedBox(height: AppSpacing.lg),
        Text(
          strings.cornerExitAccelInferred,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        RlListRow(
          label: strings.ggAction,
          icon: Icons.bubble_chart_outlined,
          subtitle: strings.ggRoundnessExplainer,
          onTap: () =>
              Navigator.of(context).push(SessionGgScreen.route(sessionId)),
        ),
      ],
    );
  }

  static String _metres(double? value, UnitSystem units, AppStrings strings) =>
      value == null
      ? '—'
      : Distance.fromMetres(value).lengthLabel(units, strings);

  String _brakePointCopy(AppStrings strings, UnitSystem units) {
    final double? shift = summary.brakePointShiftM;
    if (shift == null) return strings.cornerBrakePointUnknown;
    if (shift.abs() < 1) return strings.cornerBrakePointSame;
    final String distance = Distance.fromMetres(
      shift.abs(),
    ).lengthLabel(units, strings);
    // Positive shift means the best lap braked with fewer metres to the apex,
    // i.e. later.
    return shift > 0
        ? strings.cornerBrakePointLater(distance)
        : strings.cornerBrakePointEarlier(distance);
  }
}

/// The driver's apex against the layout's.
///
/// `apex_distance_m` is measured along the racing line from the start line,
/// and the configuration's corners are latitude/longitude points — so the
/// comparison needs the racing line to place the authored apex on the same
/// axis. Without one there is nothing to compare against, and the section
/// removes itself rather than drawing a ruler with one mark on it.
class _ApexComparison extends ConsumerWidget {
  const _ApexComparison({
    required this.sessionId,
    required this.laps,
    required this.units,
  });

  final String sessionId;
  final List<ApiLapCorner> laps;
  final UnitSystem units;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<double> driverApexes = <double>[
      for (final ApiLapCorner lap in laps)
        if (lap.apexDistanceM case final double at) at,
    ];
    if (driverApexes.isEmpty) return const SizedBox.shrink();

    final double? configApex = _configApexDistance(ref);
    if (configApex == null) return const SizedBox.shrink();

    final double median = _median(driverApexes);
    final double offset = median - configApex;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: RlCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ApexRuler(
              configApexM: configApex,
              driverApexesM: driverApexes,
              configLabel: strings.cornerApexConfig,
              driverLabel: strings.cornerApexYours,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              offset.abs() < 5
                  ? strings.cornerApexOnPoint
                  : offset < 0
                  ? strings.cornerApexEarly(
                      Distance.fromMetres(
                        offset.abs(),
                      ).lengthLabel(units, strings),
                    )
                  : strings.cornerApexLate(
                      Distance.fromMetres(
                        offset.abs(),
                      ).lengthLabel(units, strings),
                    ),
              style: context.typography.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Where the layout's apex for this corner sits along its racing line, in
  /// metres from the start of the line.
  ///
  /// Computed the same way the server measures a sample's distance: walk the
  /// sampled driving line, and take the cumulative length at the vertex
  /// closest to the authored apex point. Close enough for a marker — the two
  /// are compared at the scale of tens of metres, and the vertex spacing on a
  /// backfilled line is far finer than that.
  double? _configApexDistance(WidgetRef ref) {
    final int? cornerIndex = laps.isEmpty ? null : laps.first.cornerIndex;
    if (cornerIndex == null) return null;

    final StoredSession? session = ref
        .watch(sessionByIdProvider(sessionId))
        .valueOrNull;
    final String? configId = session?.trackConfigId;
    if (configId == null) return null;

    final StoredTrackConfig? config = ref.watch(
      trackConfigsByIdProvider,
    )[configId];
    if (config == null) return null;

    final List<GeoPoint> corners = TrackGeometry.parsePoints(config.corners);
    if (cornerIndex < 0 || cornerIndex >= corners.length) return null;

    final TrackPath? line = TrackGeometry.parsePath(config.sampleDrivingLine);
    if (line == null) return null;

    final GeoPoint apex = corners[cornerIndex];
    double travelled = 0;
    double bestDistance = double.infinity;
    double bestTravelled = 0;

    for (int i = 0; i < line.points.length; i++) {
      if (i > 0) {
        travelled += haversineBetween(
          line.points[i - 1].point,
          line.points[i].point,
        ).metres;
      }
      final double toApex = haversineBetween(line.points[i].point, apex).metres;
      if (toApex < bestDistance) {
        bestDistance = toApex;
        bestTravelled = travelled;
      }
    }

    return bestTravelled;
  }

  static double _median(List<double> values) {
    final List<double> sorted = <double>[...values]..sort();
    final int middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({
    required this.title,
    required this.bestLabel,
    required this.bestValue,
    required this.medianLabel,
    required this.medianValue,
    required this.footnote,
    required this.footnoteTone,
  });

  final String title;
  final String bestLabel;
  final String bestValue;
  final String medianLabel;
  final String medianValue;
  final String footnote;
  final Color footnoteTone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.typography.labelMedium?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      bestValue,
                      style: AppTypography.numeric(
                        size: 22,
                        color: palette.best,
                      ),
                    ),
                    Text(
                      bestLabel,
                      style: context.typography.labelMedium?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      medianValue,
                      style: AppTypography.numeric(
                        size: 22,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      medianLabel,
                      style: context.typography.labelMedium?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            footnote,
            style: context.typography.bodySmall?.copyWith(color: footnoteTone),
          ),
        ],
      ),
    );
  }
}

class _LapRow extends StatelessWidget {
  const _LapRow({
    required this.corner,
    required this.units,
    required this.summary,
  });

  final ApiLapCorner corner;
  final UnitSystem units;
  final ApiCornerSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool isBest = corner.lapNumber == summary.bestLapNumber;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 64,
            child: Text(
              strings.sessionSummaryLapNumber(corner.lapNumber),
              style: context.typography.bodyMedium?.copyWith(
                color: isBest ? palette.best : palette.inkMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              <String>[
                if (corner.entrySpeedMph case final double mph)
                  '${strings.cornerEntrySpeed} ${Speed.fromMph(mph).label(units, strings)}',
                if (corner.exitSpeedMph case final double mph)
                  '${strings.cornerExitSpeed} ${Speed.fromMph(mph).label(units, strings)}',
              ].join(' · '),
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ),
          Text(
            switch (corner.minSpeedMph) {
              final double mph => Speed.fromMph(mph).label(units, strings),
              null => '—',
            },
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
