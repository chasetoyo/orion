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
import '../../../../widgets/rl_glyph.dart';
import '../../../settings/application/units_controller.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_geometry.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/session_insights_providers.dart';
import '../../application/sessions_providers.dart';
import '../../application/summary_providers.dart';
import '../widgets/grip_petals.dart';
import 'summary_loading.dart';

/// "Summary", and the session's plain figures under it, one to a tile.
class SummaryTiles extends ConsumerWidget {
  const SummaryTiles({
    required this.session,
    required this.summary,
    this.awaitingSummary = false,
    super.key,
  });

  final StoredSession session;
  final StoredSessionSummary summary;

  /// Only the list's figures are here. The rest keep their places, blank
  /// rather than dashed, so what is below doesn't move when they arrive.
  final bool awaitingSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SummaryHeading(),
        StatTileRow(
          first: StatTile(
            glyph: RlGlyphs.stopwatch,
            label: strings.sessionSummaryTotalTime,
            awaiting: awaitingSummary,
            value: summary.totalTime?.clockLabel,
          ),
          second: SpeedTile(
            glyph: RlGlyphs.gauge,
            label: strings.summaryAvgSpeed,
            awaiting: awaitingSummary,
            mph: summary.avgSpeedMph,
          ),
        ),
        const SizedBox(height: StatTile.gap),
        StatTileRow(
          first: _TopSpeedTile(
            session: session,
            mph: summary.topSpeedMph,
            awaiting: awaitingSummary,
          ),
          second: MaxGTile(
            sessionId: session.id,
            summary: summary,
            awaiting: awaitingSummary,
          ),
        ),
      ],
    );
  }
}

/// The name over a session's tiles.
class SummaryHeading extends StatelessWidget {
  const SummaryHeading({super.key});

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
          context.strings.summaryHeading,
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
    required this.glyph,
    required this.label,
    required this.value,
    this.unit,
    this.leading,
    this.detail,
    this.awaiting = false,
    super.key,
  });

  /// Between two tiles, and between two cards.
  static const double gap = AppSpacing.sm + AppSpacing.xxs;

  final RlGlyphs glyph;
  final String label;

  /// Null shows a dash, or nothing while [awaiting] it.
  final String? value;
  final bool awaiting;
  final String? unit;

  /// A larger unit in front of [value]: the hours of "1 hr 4 min".
  final ({String value, String unit})? leading;
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String? value = this.value;
    final TextStyle figureStyle = AppTypography.numericIn(
      context,
      size: 32,
      color: palette.ink,
    ).copyWith(height: 1.1, letterSpacing: -1.1);
    final TextStyle? unitStyle = context.typography.bodyMedium?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: palette.inkMuted,
    );
    return StatTileSurface(
      glyph: glyph,
      label: label,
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
                  if (leading case (
                    :final String value,
                    :final String unit,
                  )) ...<InlineSpan>[
                    TextSpan(text: value, style: figureStyle),
                    TextSpan(text: ' $unit ', style: unitStyle),
                  ],
                  TextSpan(
                    text: value ?? (awaiting ? ' ' : '—'),
                    style: figureStyle,
                  ),
                  if ((value, unit) case (_?, final String unit))
                    TextSpan(text: ' $unit', style: unitStyle),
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
    required this.glyph,
    required this.label,
    required this.child,
    super.key,
  });

  static const double _glyphSize = 16;

  final RlGlyphs glyph;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                RlGlyph(glyph, size: _glyphSize, color: palette.inkMuted),
                const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
                Expanded(
                  child: Text(
                    label,
                    style: context.typography.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: palette.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
            child,
          ],
        ),
      ),
    );
  }
}

/// A [StatTile] for a speed, in the driver's units.
class SpeedTile extends ConsumerWidget {
  const SpeedTile({
    required this.glyph,
    required this.label,
    required this.mph,
    this.detail,
    this.awaiting = false,
    super.key,
  });

  final RlGlyphs glyph;
  final String label;
  final double? mph;
  final Widget? detail;
  final bool awaiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final Speed? speed = mph == null ? null : Speed.fromMph(mph!);
    return StatTile(
      glyph: glyph,
      label: label,
      awaiting: awaiting,
      value: switch (units) {
        UnitSystem.imperial => speed?.wholeMph,
        UnitSystem.metric => speed?.wholeKph,
      }?.toString(),
      unit: switch (units) {
        UnitSystem.imperial => strings.unitMphShort,
        UnitSystem.metric => strings.unitKphShort,
      },
      detail: detail,
    );
  }
}

class _TopSpeedTile extends ConsumerWidget {
  const _TopSpeedTile({
    required this.session,
    required this.mph,
    required this.awaiting,
  });

  /// Tall enough that a narrow circuit is still a shape and not a squiggle.
  static const double _mapHeight = 84;

  final StoredSession session;
  final double? mph;
  final bool awaiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TopSpeedSpot? spot = awaiting
        ? null
        : ref.watch(topSpeedSpotProvider(session.id));
    final bool loading =
        awaiting ||
        (mph != null &&
            ref.watch(
              sessionTelemetryProvider(
                session.id,
              ).select((AsyncValue<List<StoredSample>> s) => s.isFirstLoad),
            ));
    final StoredTrackConfig? config = ref.watch(
      trackConfigsByIdProvider,
    )[session.trackConfigId];
    final bool drawn = config != null && TrackOutline.resolve(config) != null;

    return SpeedTile(
      glyph: RlGlyphs.peak,
      label: strings.sessionSummaryTopSpeed,
      awaiting: awaiting,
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
  const MaxGTile({
    required this.sessionId,
    required this.summary,
    this.awaiting = false,
    super.key,
  });

  static const double _petals = 70;

  final String sessionId;
  final StoredSessionSummary summary;
  final bool awaiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    // Never `topAccelG` as a stand-in: it includes gravity, so it is not a
    // lesser version of these figures but a different one.
    final double? lat = summary.maxLatG;
    final double? long = summary.maxLongG;
    if (lat == null && long == null && !awaiting) {
      return StatTile(
        glyph: RlGlyphs.gMeter,
        label: strings.summaryMaxG,
        value: null,
      );
    }
    // The petals only illustrate: the figures are the summary's, so they are
    // there at once and don't change when this arrives.
    final AsyncValue<ApiSessionGg> answer = awaiting
        ? const AsyncLoading<ApiSessionGg>()
        : ref.watch(sessionGgProvider(sessionId));
    final ApiSessionGg? gg = answer.valueOrNull;
    final bool drawn = gg != null && gg.aligned && !gg.isEmpty;
    return StatTileSurface(
      glyph: RlGlyphs.gMeter,
      label: strings.summaryMaxG,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Axis(
                  label: strings.summaryLateral,
                  g: lat,
                  awaiting: awaiting,
                ),
                const SizedBox(height: AppSpacing.md),
                _Axis(
                  label: strings.summaryLongitudinal,
                  g: long,
                  awaiting: awaiting,
                ),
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
  const _Axis({required this.label, required this.g, required this.awaiting});

  final String label;
  final double? g;
  final bool awaiting;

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
                ? (awaiting ? ' ' : '—')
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
