import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import '../application/session_insights_providers.dart';
import 'session_corner_detail_screen.dart';

/// Every corner, ranked by the speed the driver is leaving in it.
///
/// **Ranked in mph, not seconds, and deliberately so.** *"You're 4 mph down in
/// T3"* changes the next lap; *"you're 0.2s down in T3"* is a diagnosis with
/// nothing attached to it. The backend ranks by apex speed for that reason and
/// the app does not convert it back into a time on the way to the screen.
class SessionCornersScreen extends ConsumerWidget {
  const SessionCornersScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionCornersScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionCorners> corners = ref.watch(
      sessionCornersProvider(sessionId),
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.cornersTitle, showBackButton: true),
      body: corners.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (ApiSessionCorners value) => value.summaries.isEmpty
            ? RlEmptyState(
                icon: Icons.turn_sharp_right_rounded,
                title: strings.cornersEmptyTitle,
                message: strings.cornersEmptyBody,
              )
            : _CornerList(sessionId: sessionId, corners: value),
      ),
    );
  }
}

class _CornerList extends ConsumerWidget {
  const _CornerList({required this.sessionId, required this.corners});

  final String sessionId;
  final ApiSessionCorners corners;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UnitSystem units = ref.watch(unitsProvider);

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      itemCount: corners.summaries.length,
      separatorBuilder: (BuildContext _, int _) =>
          const SizedBox(height: AppSpacing.md),
      itemBuilder: (BuildContext context, int index) => CornerSummaryCard(
        summary: corners.summaries[index],
        units: units,
        onTap: () => Navigator.of(context).push(
          SessionCornerDetailScreen.route(
            sessionId: sessionId,
            cornerIndex: corners.summaries[index].cornerIndex,
          ),
        ),
      ),
    );
  }
}

/// One corner: what the driver can carry through it, what they usually do, and
/// the gap between the two — in speed.
class CornerSummaryCard extends StatelessWidget {
  const CornerSummaryCard({
    required this.summary,
    required this.units,
    this.onTap,
    super.key,
  });

  final ApiCornerSummary summary;
  final UnitSystem units;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String deficit = Speed.fromMph(
      summary.deficitMph,
    ).label(units, strings);
    // Under half a mile an hour is inside the noise of a GPS speed reading,
    // so it reads as "at your best here" rather than as a deficit no driver
    // could act on.
    final bool isOnPace = summary.deficitMph < 0.5;

    final Widget card = RlCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  // Zero-based on the wire; drivers count corners from one.
                  strings.cornerLabel(summary.cornerIndex + 1),
                  style: context.typography.titleMedium?.copyWith(
                    color: palette.ink,
                  ),
                ),
              ),
              Text(
                isOnPace
                    ? strings.cornerOnPace
                    : strings.cornerDeficit(deficit),
                style: AppTypography.numeric(
                  size: 16,
                  color: isOnPace ? palette.success : palette.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: strings.cornerApexBest,
                  value: Speed.fromMph(
                    summary.bestMinSpeedMph,
                  ).label(units, strings),
                  tone: palette.best,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: strings.cornerApexMedian,
                  value: Speed.fromMph(
                    summary.medianMinSpeedMph,
                  ).label(units, strings),
                  tone: palette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_brakePointCopy(strings, units)} · '
            '${strings.cornerLapsMeasured(summary.lapCount)}',
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: strings.cornerLabel(summary.cornerIndex + 1),
      child: card,
    );
  }

  /// Which way the brake point moved on the best lap.
  ///
  /// `brake_point_m` counts metres **before** the apex, so fewer metres is a
  /// later brake point. Pairing it with the apex speed is what separates two
  /// different mistakes: an early brake point with a low apex is fixed by
  /// braking later, a late one with a low apex is not.
  String _brakePointCopy(AppStrings strings, UnitSystem units) {
    final double? shift = summary.brakePointShiftM;
    if (shift == null) return strings.cornerBrakePointUnknown;
    if (shift.abs() < 1) return strings.cornerBrakePointSame;

    final String distance = Distance.fromMetres(
      shift.abs(),
    ).lengthLabel(units, strings);
    return shift > 0
        ? strings.cornerBrakePointLater(distance)
        : strings.cornerBrakePointEarlier(distance);
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.tone});

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(value, style: AppTypography.numeric(size: 20, color: tone)),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          label,
          style: context.typography.labelMedium?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}
