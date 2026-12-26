import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/links/link_providers.dart';
import '../../../services/maps/map_providers.dart';
import '../../../services/maps/map_tile_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_delta_chart.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import '../application/session_delta_controller.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'widgets/delta_map_overlay.dart';
import 'widgets/delta_reference_sheet.dart';
import 'widgets/summary_section_header.dart';

/// One lap against a reference: the delta trace, and both driving lines.
///
/// The hero is the trace, and the map is its second half — scrubbing the trace
/// moves a marker along the lap, so *"0.42s lost by here"* is answered with a
/// place on the track rather than a number on an axis.
///
/// **This is the one analysis screen that fails rather than degrades.** A
/// layout with no racing line gives the samples no distance, and two laps
/// cannot be aligned without one; a trace built on sample index would look
/// plausible and mean nothing. That case gets its own sentence — not a network
/// error, and not an empty state that suggests waiting.
class SessionDeltaScreen extends ConsumerWidget {
  const SessionDeltaScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionDeltaScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionDelta> delta = ref.watch(
      sessionDeltaProvider(sessionId),
    );
    final List<StoredLap> laps =
        ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
        const <StoredLap>[];

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.deltaTitle,
        eyebrow: switch (delta.valueOrNull) {
          final ApiSessionDelta value => strings.deltaLapLabel(value.lapNumber),
          null => null,
        },
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.swap),
            semanticLabel: strings.deltaReferenceSheetTitle,
            onPressed: () => showDeltaReferenceSheet(
              context: context,
              sessionId: sessionId,
              cleanLaps: <StoredLap>[
                for (final StoredLap lap in laps)
                  if (lap.quality.isClean && lap.isClosed) lap,
              ],
              examinedLapNumber: delta.valueOrNull?.lapNumber,
            ),
          ),
        ],
      ),
      body: delta.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => _DeltaUnavailable(error: error),
        data: (ApiSessionDelta value) =>
            _DeltaBody(sessionId: sessionId, delta: value),
      ),
    );
  }
}

/// Why there is no comparison, in the words the cause deserves.
///
/// [AnalysisFailure] describes itself, so nothing here switches on a reason to
/// choose copy — the distinction that matters, "this track can't do this" from
/// "the request failed", is already carried by the failure type.
class _DeltaUnavailable extends StatelessWidget {
  const _DeltaUnavailable({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppFailure? failure = error is AppFailure
        ? error as AppFailure
        : null;

    return RlEmptyState(
      icon: failure is AnalysisFailure
          ? Icons.route_outlined
          : Icons.cloud_off_rounded,
      title: failure is AnalysisFailure
          ? strings.analysisEmptyHere
          : strings.errorTitle,
      message: failure?.describe(strings) ?? strings.errorUnknown,
    );
  }
}

class _DeltaBody extends ConsumerStatefulWidget {
  const _DeltaBody({required this.sessionId, required this.delta});

  final String sessionId;
  final ApiSessionDelta delta;

  @override
  ConsumerState<_DeltaBody> createState() => _DeltaBodyState();
}

class _DeltaBodyState extends ConsumerState<_DeltaBody> {
  /// Where the scrub sits, 0..1 across the shared grid. Null until touched —
  /// an opening marker at zero would claim a reading nobody asked for.
  double? _progress;

  @override
  void didUpdateWidget(_DeltaBody old) {
    super.didUpdateWidget(old);
    // A new reference is a new grid; carrying the old scrub position across
    // would point at a different place on the track.
    if (old.delta.reference.lapId != widget.delta.reference.lapId) {
      _progress = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final ApiSessionDelta delta = widget.delta;

    if (delta.isEmpty) {
      return RlEmptyState(
        icon: Icons.route_outlined,
        title: strings.analysisEmptyHere,
        message: strings.analysisInvalidComparison,
      );
    }

    final int? markerIndex = switch (_progress) {
      final double at => (at * (delta.length - 1)).round(),
      null => null,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        _Headline(delta: delta),
        // A personal-best reference can live in another session entirely, and
        // that changes what the comparison means — it is no longer "against
        // today", it is "against my record".
        if (delta.reference.sessionId != delta.sessionId) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(
            message: strings.deltaReferenceFromOtherSession,
            tone: RlNoticeTone.info,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        RlCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: 160,
                child: RlDeltaChart(
                  distanceM: delta.distanceM,
                  deltaMs: delta.deltaMs,
                  progress: _progress,
                  onScrub: (double at) => setState(() => _progress = at),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // The reading takes the axis label's place, so scrubbing never
              // moves the page.
              if (markerIndex != null && markerIndex < delta.length)
                _Readout(delta: delta, index: markerIndex, units: units)
              else
                Text(
                  strings.deltaAxisDistance,
                  textAlign: TextAlign.end,
                  style: context.typography.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
            ],
          ),
        ),
        _SegmentSplits(delta: delta),
        const SizedBox(height: AppSpacing.xxl),
        SummarySectionHeader(title: strings.deltaMapTitle),
        const SizedBox(height: AppSpacing.sm),
        _Legend(
          lapLabel: strings.deltaLapLabel(delta.lapNumber),
          referenceLabel: strings.deltaLapLabel(delta.reference.lapNumber),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 280,
          child: _DeltaMap(delta: delta, markerIndex: markerIndex),
        ),
      ],
    );
  }
}

/// Whether the lap came out ahead, and against what.
class _Headline extends StatelessWidget {
  const _Headline({required this.delta});

  final ApiSessionDelta delta;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    // The lap times' own difference. The trace only spans the distance both
    // laps covered, so its last point can disagree with the times below.
    final int gapMs = delta.durationMs - delta.reference.durationMs;
    final String magnitude = (gapMs.abs() / 1000).toStringAsFixed(3);

    final String against = switch (delta.reference.source) {
      DeltaSource.sessionBest => strings.deltaAgainstSessionBest,
      DeltaSource.personalBest => strings.deltaAgainstPersonalBest,
      DeltaSource.explicit ||
      null => strings.deltaAgainstLap(delta.reference.lapNumber),
    };

    return RlCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The lap number is already the header's eyebrow.
          Text(
            against,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            gapMs == 0
                ? strings.deltaLevel
                : gapMs < 0
                ? strings.deltaAhead(magnitude)
                : strings.deltaBehind(magnitude),
            style: AppTypography.numeric(
              size: 28,
              weight: FontWeight.w800,
              color: gapMs == 0
                  ? palette.ink
                  : gapMs < 0
                  ? palette.success
                  : palette.danger,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _LapTimeRow(lapNumber: delta.lapNumber, durationMs: delta.durationMs),
          _LapTimeRow(
            lapNumber: delta.reference.lapNumber,
            durationMs: delta.reference.durationMs,
            last: true,
          ),
        ],
      ),
    );
  }
}

class _LapTimeRow extends StatelessWidget {
  const _LapTimeRow({
    required this.lapNumber,
    required this.durationMs,
    this.last = false,
  });

  final int lapNumber;
  final int durationMs;

  /// The last row sits on the card's own padding rather than adding more.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: EdgeInsets.only(
        top: AppSpacing.md,
        bottom: last ? 0 : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              context.strings.deltaLapLabel(lapNumber),
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          Text(
            LapTime.fromMilliseconds(durationMs).label,
            style: AppTypography.numeric(
              size: 17,
              color: palette.ink,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Both laps' time through each segment, and who won it.
///
/// Absent against a lap from another session, whose segments aren't here, and
/// on a layout with nothing to divide it.
class _SegmentSplits extends ConsumerWidget {
  const _SegmentSplits({required this.delta});

  final ApiSessionDelta delta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (delta.reference.sessionId != delta.sessionId) {
      return const SizedBox.shrink();
    }
    final Map<int, List<ApiLapSegment>> byLap =
        ref
            .watch(sessionSegmentsProvider(delta.sessionId))
            .valueOrNull
            ?.byLap ??
        const <int, List<ApiLapSegment>>{};
    final Map<int, LapTime> against = <int, LapTime>{
      for (final ApiLapSegment s
          in byLap[delta.reference.lapNumber] ?? const <ApiLapSegment>[])
        s.segmentIndex: LapTime.fromMilliseconds(s.durationMs),
    };
    final List<(int, LapTime, LapTime)> rows = <(int, LapTime, LapTime)>[
      for (final ApiLapSegment s
          in byLap[delta.lapNumber] ?? const <ApiLapSegment>[])
        if (against[s.segmentIndex] case final LapTime reference)
          (s.segmentIndex, LapTime.fromMilliseconds(s.durationMs), reference),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? head = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );
    Widget line(List<Widget> cells) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 0 ? 2 : 3,
              child: Align(
                alignment: i == 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: cells[i],
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xxl),
        SummarySectionHeader(title: strings.segmentsTitle),
        const SizedBox(height: AppSpacing.sm),
        RlGroup(
          children: <Widget>[
            line(<Widget>[
              const SizedBox.shrink(),
              Text(strings.deltaLapLabel(delta.lapNumber), style: head),
              Text(
                strings.deltaLapLabel(delta.reference.lapNumber),
                style: head,
              ),
              Text(strings.lapPlaybackGap, style: head),
            ]),
            for (final (int index, LapTime lap, LapTime reference) in rows)
              line(<Widget>[
                Text(
                  strings.lapsSplitsSegment(index + 1),
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
                Text(
                  lap.label,
                  style: AppTypography.numeric(size: 14, color: palette.ink),
                ),
                Text(
                  reference.label,
                  style: AppTypography.numeric(
                    size: 14,
                    color: palette.inkMuted,
                  ),
                ),
                Text(
                  lap.deltaLabel(reference),
                  style: AppTypography.numeric(
                    size: 14,
                    // Judged on what is printed, so 0.00 never wears a colour.
                    color: switch ((lap.differenceTo(reference) / 10).round()) {
                      0 => palette.inkMuted,
                      < 0 => palette.success,
                      _ => palette.danger,
                    },
                  ),
                ),
              ]),
          ],
        ),
      ],
    );
  }
}

/// What both laps were doing at the scrubbed point.
class _Readout extends StatelessWidget {
  const _Readout({
    required this.delta,
    required this.index,
    required this.units,
  });

  final ApiSessionDelta delta;
  final int index;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double gap = delta.deltaMs[index] / 1000;

    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            strings.deltaReadoutAt(
              Distance.fromMetres(
                delta.distanceM[index],
              ).lengthLabel(units, strings),
            ),
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ),
        Text(
          '${Speed.fromMph(delta.speedMph[index]).label(units, strings)} · '
          '${Speed.fromMph(delta.referenceSpeedMph[index]).label(units, strings)}',
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          '${gap < 0 ? '−' : '+'}${gap.abs().toStringAsFixed(2)}',
          style: AppTypography.numeric(
            size: 14,
            color: gap < 0 ? palette.success : palette.danger,
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.lapLabel, required this.referenceLabel});

  final String lapLabel;
  final String referenceLabel;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Row(
      children: <Widget>[
        _Swatch(color: palette.accent, label: lapLabel),
        const SizedBox(width: AppSpacing.lg),
        _Swatch(color: palette.inkFaint, label: referenceLabel),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _DeltaMap extends ConsumerWidget {
  const _DeltaMap({required this.delta, required this.markerIndex});

  final ApiSessionDelta delta;
  final int? markerIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);

    // Each lap's own line, start to finish: the delta's stops where either
    // lap's does. A lap from another session keeps the delta's, since its
    // telemetry may not be on the phone.
    List<GeoPoint> lineOf(String sessionId, int lap, List<GeoPoint> shared) {
      if (sessionId != delta.sessionId) return shared;
      final List<StoredSample> samples =
          ref
              .watch(
                sessionLapSamplesProvider((
                  sessionId: sessionId,
                  lapNumber: lap,
                )),
              )
              .valueOrNull ??
          const <StoredSample>[];
      return samples.length < 2
          ? shared
          : <GeoPoint>[for (final StoredSample s in samples) s.position];
    }

    final ApiDeltaReference reference = delta.reference;
    final List<GeoPoint> path = lineOf(
      delta.sessionId,
      delta.lapNumber,
      delta.path,
    );
    final List<GeoPoint> referencePath = lineOf(
      reference.sessionId,
      reference.lapNumber,
      delta.referencePath,
    );
    final int? at = markerIndex;

    // Framed on both laps together, so a divergence never runs off the edge.
    final GeoBounds? bounds = GeoBounds.fromPoints(<GeoPoint>[
      ...path,
      ...referencePath,
    ]);
    if (bounds == null) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      child: RlMap(
        tiles: tiles,
        bounds: bounds,
        attribution: strings.mapAttribution,
        attributionSemanticLabel: strings.mapAttributionSemantics,
        recentreSemanticLabel: strings.mapRecentre,
        onAttributionTap: () =>
            ref.read(linkServiceProvider).open(tiles.copyright),
        overlayBuilder: (BuildContext context, MapCamera camera) =>
            DeltaMapOverlay(
              camera: camera,
              path: path,
              referencePath: referencePath,
              marker: at != null && at < delta.path.length
                  ? delta.path[at]
                  : null,
            ),
      ),
    );
  }
}
