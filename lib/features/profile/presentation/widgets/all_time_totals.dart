import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_driver_stats.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../sessions/presentation/session_summary_screen.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/driver_history.dart';
import '../where_you_drove_screen.dart';
import 'driver_totals_labels.dart';
import 'large_figure.dart';
import 'profile_fact_row.dart';

/// Distance, driving time, laps and top speed over every session.
class AllTimeTotals extends ConsumerWidget {
  const AllTimeTotals({required this.stats, required this.history, super.key});

  final ApiDriverStats stats;
  final DriverHistory? history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final StoredSession? fastest = history?.fastest;
    final Speed? topSpeed = history?.topSpeed;

    // Nothing to open for a driver with no sessions, or on a server that
    // doesn't split the totals yet.
    final bool hasSplit = stats.tracks?.isNotEmpty ?? false;
    VoidCallback? open(DriveMetric metric) => hasSplit
        ? () => Navigator.of(context).push(WhereYouDroveScreen.route(metric))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _DistanceDriven(
          metres: stats.distanceM,
          units: units,
          onTap: open(DriveMetric.distance),
        ),
        const SizedBox(height: AppSpacing.md),
        RlGroup(
          children: <Widget>[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _Tile(
                      glyph: RlGlyphs.stopwatch,
                      value: DriverTotalsLabels.time(
                        stats.drivingTimeMs,
                        strings,
                      ),
                      label: strings.profileDrivingTime,
                      onTap: open(DriveMetric.time),
                    ),
                  ),
                  VerticalDivider(width: 1, color: context.palette.hairline),
                  Expanded(
                    child: _Tile(
                      glyph: RlGlyphs.laps,
                      value: DriverTotalsLabels.count(stats.lapCount, strings),
                      label: strings.profileLaps,
                      onTap: open(DriveMetric.laps),
                    ),
                  ),
                ],
              ),
            ),
            if (fastest != null && topSpeed != null)
              ProfileFactRow(
                glyph: RlGlyphs.gauge,
                label: strings.sessionSummaryTopSpeed,
                detail: fastest.trackName ?? strings.sessionsUnknownTrack,
                value: topSpeed.label(units, strings),
                onTap: () => Navigator.of(
                  context,
                ).push(SessionSummaryScreen.route(fastest.id)),
              ),
          ],
        ),
      ],
    );
  }
}

class _DistanceDriven extends StatelessWidget {
  const _DistanceDriven({
    required this.metres,
    required this.units,
    required this.onTap,
  });

  final double metres;
  final UnitSystem units;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _MaybePressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: LargeFigure(
                value: DriverTotalsLabels.distance(metres, units, strings),
                unit: DriverTotalsLabels.distanceUnit(units, strings),
                suffix: strings.freeDriveDriven,
              ),
            ),
            if (onTap != null) const ProfileChevron(),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.glyph,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final RlGlyphs glyph;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return _MaybePressable(
      onTap: onTap,
      radius: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                RlGlyph(glyph, size: 20, color: palette.accent),
                if (onTap != null) const ProfileChevron(),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppTypography.numeric(size: 24, color: palette.ink),
              ),
            ),
            const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
            Text(label, style: context.typography.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Pressable only with something to open. A disabled [RlPressable] dims its
/// child, and a total with no split behind it is still a figure to read.
class _MaybePressable extends StatelessWidget {
  const _MaybePressable({
    required this.onTap,
    required this.child,
    this.radius = AppRadii.xl,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : RlPressable(
          onPressed: onTap,
          scale: 0.99,
          highlightRadius: radius,
          child: child,
        );
}
