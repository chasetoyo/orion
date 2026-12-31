import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../services/database/stored_track.dart';
import '../../../settings/application/units_controller.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_geometry.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/session_insights_providers.dart';
import '../../application/sessions_providers.dart';
import '../../application/summary_providers.dart';
import '../widgets/grip_petals.dart';
import 'summary_loading.dart';

/// "Overall", and the session's plain figures under it, one to a tile.
class OverallTiles extends ConsumerWidget {
  const OverallTiles({required this.session, required this.summary, super.key});

  final StoredSession session;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const OverallHeading(),
        StatTileRow(
          first: StatTile(
            label: strings.sessionSummaryTotalTime,
            value: summary.totalTime?.clockLabel,
          ),
          second: SpeedTile(
            label: strings.summaryAvgSpeed,
            mph: summary.avgSpeedMph,
          ),
        ),
        const SizedBox(height: StatTile.gap),
        StatTileRow(
          first: _TopSpeedTile(session: session, mph: summary.topSpeedMph),
          second: MaxGTile(sessionId: session.id, summary: summary),
        ),
      ],
    );
  }
}

class OverallHeading extends StatelessWidget {
  const OverallHeading({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        AppSpacing.section,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Semantics(
        header: true,
        child: Text(
          context.strings.summaryOverall,
          style: context.typography.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
      ),
    );
  }
}

/// Two tiles as tall as each other.
class StatTileRow extends StatelessWidget {
  const StatTileRow({required this.first, required this.second, super.key});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: first),
          const SizedBox(width: StatTile.gap),
          Expanded(child: second),
        ],
      ),
    );
  }
}

/// One figure on a tile, with [detail] underneath when there is more to show.
class StatTile extends StatelessWidget {
  const StatTile({
    required this.label,
    required this.value,
    this.unit,
    this.detail,
    this.aside,
    super.key,
  });

  /// Between two tiles, and between two cards.
  static const double gap = AppSpacing.sm + AppSpacing.xxs;

  final String label;

  /// Null shows a dash.
  final String? value;
  final String? unit;
  final Widget? detail;

  /// At the far end of a tile as wide as the page.
  final Widget? aside;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? value = this.value;
    return StatTileSurface(
      label: label,
      aside: aside,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Shrinks rather than cutting off: a figure with its end missing is
          // a different figure.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: value ?? '—',
                    style: AppTypography.numericIn(
                      context,
                      size: 32,
                      color: palette.ink,
                    ).copyWith(height: 1.1, letterSpacing: -1.1),
                  ),
                  if ((value, unit) case (_?, final String unit))
                    TextSpan(
                      text: ' $unit',
                      style: context.typography.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: palette.inkMuted,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
          ?detail,
        ],
      ),
    );
  }
}

class StatTileSurface extends StatelessWidget {
  const StatTileSurface({
    required this.label,
    required this.child,
    this.aside,
    super.key,
  });

  final String label;
  final Widget child;

  /// Beside both the label and [child].
  final Widget? aside;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          label,
          style: context.typography.bodyMedium?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
        child,
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: aside == null
            ? content
            : Row(
                children: <Widget>[
                  Expanded(child: content),
                  const SizedBox(width: AppSpacing.lg),
                  aside!,
                ],
              ),
      ),
    );
  }
}

/// A [StatTile] for a speed, in the driver's units.
class SpeedTile extends ConsumerWidget {
  const SpeedTile({
    required this.label,
    required this.mph,
    this.detail,
    this.aside,
    super.key,
  });

  final String label;
  final double? mph;
  final Widget? detail;

  /// See [StatTile.aside].
  final Widget? aside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final Speed? speed = mph == null ? null : Speed.fromMph(mph!);
    return StatTile(
      label: label,
      value: switch (units) {
        UnitSystem.imperial => speed?.wholeMph,
        UnitSystem.metric => speed?.wholeKph,
      }?.toString(),
      unit: switch (units) {
        UnitSystem.imperial => strings.unitMphShort,
        UnitSystem.metric => strings.unitKphShort,
      },
      detail: detail,
      aside: aside,
    );
  }
}

class _TopSpeedTile extends ConsumerWidget {
  const _TopSpeedTile({required this.session, required this.mph});

  /// Tall enough that a narrow circuit is still a shape and not a squiggle.
  static const double _mapHeight = 84;

  final StoredSession session;
  final double? mph;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TopSpeedSpot? spot = ref.watch(topSpeedSpotProvider(session.id));
    final bool loading =
        mph != null &&
        ref.watch(
          sessionTelemetryProvider(
            session.id,
          ).select((AsyncValue<List<StoredSample>> s) => s.isFirstLoad),
        );
    final StoredTrackConfig? config = ref.watch(
      trackConfigsByIdProvider,
    )[session.trackConfigId];
    final bool drawn = config != null && TrackOutline.resolve(config) != null;

    return SpeedTile(
      label: strings.sessionSummaryTopSpeed,
      mph: mph,
      detail: spot == null && !loading
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (drawn) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    label: strings.summaryTopSpeedMapLabel,
                    image: true,
                    // Not a LayoutBuilder: the row measures its tiles to make
                    // them equal, which one of those can't answer.
                    child: LoadingGraph(
                      height: _mapHeight,
                      child: spot == null
                          ? null
                          : FittedBox(
                              child: TrackLayoutMark(
                                config: config,
                                size: 133,
                                height: _mapHeight,
                                strokeWidth: 2.6,
                                // Room for the dot at the edge, and no more.
                                padding: AppSpacing.xs + AppSpacing.xxs,
                                color: palette.inkMuted,
                                dotRing: palette.surface,
                                marker: spot.position,
                              ),
                            ),
                    ),
                  ),
                ],
                if (loading || spot?.lapNumber != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    switch (spot?.lapNumber) {
                      null => '',
                      0 => strings.summaryOnOutLap,
                      final int lap => strings.summaryOnLap(lap),
                    },
                    style: context.typography.bodySmall?.copyWith(
                      fontSize: 13,
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class MaxGTile extends ConsumerWidget {
  const MaxGTile({required this.sessionId, required this.summary, super.key});

  static const double _petals = 70;

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    // Never `topAccelG` as a stand-in: it includes gravity, so it is not a
    // lesser version of these figures but a different one.
    final double? lat = summary.maxLatG;
    final double? long = summary.maxLongG;
    if (lat == null && long == null) {
      return StatTile(label: strings.summaryMaxG, value: null);
    }
    // The petals only illustrate: the figures are the summary's, so they are
    // there at once and don't change when this arrives.
    final AsyncValue<ApiSessionGg> answer = ref.watch(
      sessionGgProvider(sessionId),
    );
    final ApiSessionGg? gg = answer.valueOrNull;
    final bool drawn = gg != null && gg.aligned && !gg.isEmpty;
    return StatTileSurface(
      label: strings.summaryMaxG,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Axis(label: strings.summaryLateral, g: lat),
                const SizedBox(height: AppSpacing.md),
                _Axis(label: strings.summaryLongitudinal, g: long),
              ],
            ),
          ),
          if (drawn || answer.isFirstLoad) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            LoadingGraph(
              width: _petals,
              height: _petals,
              child: drawn
                  ? GripPetals(gg: gg, peakG: summary.peakG, size: _petals)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _Axis extends StatelessWidget {
  const _Axis({required this.label, required this.g});

  final String label;
  final double? g;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: context.typography.bodySmall?.copyWith(
            fontSize: 13,
            color: palette.inkMuted,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            g == null
                ? '—'
                : context.strings.summaryGForce(g!.toStringAsFixed(2)),
            style: AppTypography.numeric(
              size: 19,
              color: palette.ink,
            ).copyWith(height: 1.1, letterSpacing: -0.3),
          ),
        ),
      ],
    );
  }
}
