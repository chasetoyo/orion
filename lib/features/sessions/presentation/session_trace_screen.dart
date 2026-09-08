import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/links/link_providers.dart';
import '../../../services/maps/map_providers.dart';
import '../../../services/maps/map_tile_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_segmented.dart';
import '../../settings/application/units_controller.dart';
import '../application/session_insights_providers.dart';
import 'widgets/trace_map_overlay.dart';

/// The session's ground track, coloured by one channel.
///
/// Downsampled server-side — a twenty-minute session is around twelve thousand
/// samples and a map needs a few hundred — and the scale comes with the
/// payload, so the colours need no second pass over the points.
///
/// Lateral G carries a caveat rather than being hidden: it is measured in the
/// device's own axes unless the frame was aligned, and a driver comparing two
/// corners on a rotated frame is comparing the phone's mounting as much as
/// their driving.
class SessionTraceScreen extends ConsumerStatefulWidget {
  const SessionTraceScreen({
    required this.sessionId,
    this.channel = TraceChannel.speed,
    super.key,
  });

  /// [channel] opens the map already coloured by one channel.
  ///
  /// Speed is the default because it is the one that always means something.
  /// The Control drilldown asks for lateral G outright, having already checked
  /// the frame alignment that makes it readable — a caller who has done that
  /// work should not land on speed and have to find the segment.
  static Route<void> route(
    String sessionId, {
    TraceChannel channel = TraceChannel.speed,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) =>
          SessionTraceScreen(sessionId: sessionId, channel: channel),
    );
  }

  final String sessionId;
  final TraceChannel channel;

  @override
  ConsumerState<SessionTraceScreen> createState() => _SessionTraceScreenState();
}

class _SessionTraceScreenState extends ConsumerState<SessionTraceScreen> {
  late TraceChannel _channel = widget.channel;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionTrace> trace = ref.watch(
      sessionTraceProvider((
        sessionId: widget.sessionId,
        channel: _channel,
        lapNumber: null,
      )),
    );
    // Whether lateral G means anything at all is a property of the session's
    // frame alignment, which only the g-g response reports. Read here rather
    // than guessed, and absent while it loads rather than assumed good.
    final bool? aligned = ref
        .watch(sessionGgProvider(widget.sessionId))
        .valueOrNull
        ?.aligned;

    return RlScaffold(
      appBar: RlAppBar(title: strings.traceTitle, showBackButton: true),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              0,
            ),
            child: RlSegmented(
              selectedIndex: _channel.index,
              segments: <RlSegment>[
                RlSegment(label: strings.traceChannelSpeed),
                RlSegment(label: strings.traceChannelLatG),
              ],
              onSelected: (int index) =>
                  setState(() => _channel = TraceChannel.values[index]),
            ),
          ),
          if (_channel == TraceChannel.latG && aligned == false)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.md,
                AppSpacing.gutter,
                0,
              ),
              child: RlNotice(
                message: strings.traceLatGNeedsAlignment,
                tone: RlNoticeTone.info,
              ),
            ),
          Expanded(
            child: trace.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object error, StackTrace _) => RlEmptyState(
                icon: Icons.cloud_off_rounded,
                title: strings.errorTitle,
                message: error is AppFailure
                    ? error.describe(strings)
                    : strings.errorUnknown,
              ),
              data: (ApiSessionTrace value) => value.isEmpty
                  ? RlEmptyState(
                      icon: Icons.map_outlined,
                      title: strings.traceEmptyTitle,
                      message: strings.traceEmptyBody,
                    )
                  : _TraceMap(trace: value),
            ),
          ),
        ],
      ),
    );
  }
}

class _TraceMap extends ConsumerWidget {
  const _TraceMap({required this.trace});

  final ApiSessionTrace trace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);

    final GeoBounds? bounds = GeoBounds.fromPoints(<GeoPoint>[
      for (final ApiTracePoint point in trace.points) point.position,
    ]);
    if (bounds == null) return const SizedBox.shrink();

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: RlMap(
            tiles: tiles,
            bounds: bounds,
            attribution: strings.mapAttribution,
            attributionSemanticLabel: strings.mapAttributionSemantics,
            recentreSemanticLabel: strings.mapRecentre,
            controlsInset: const EdgeInsets.only(top: AppSpacing.xxxl),
            onAttributionTap: () =>
                ref.read(linkServiceProvider).open(tiles.copyright),
            overlayBuilder: (BuildContext context, MapCamera camera) =>
                TraceMapOverlay(camera: camera, trace: trace),
          ),
        ),
        Positioned(
          left: AppSpacing.gutter,
          top: AppSpacing.md,
          child: _Scale(
            low: _format(trace.min, trace.channel, units, strings),
            high: _format(trace.max, trace.channel, units, strings),
            cool: palette.channelRampCool,
            hot: palette.channelRampHot,
          ),
        ),
      ],
    );
  }

  static String _format(
    double value,
    TraceChannel? channel,
    UnitSystem units,
    AppStrings strings,
  ) => switch (channel) {
    TraceChannel.speed => Speed.fromMph(value).label(units, strings),
    // Lateral G is a ratio, not a length, so it is the one channel here that
    // does not go through the unit system at all.
    TraceChannel.latG => strings.cornerGForce(value.toStringAsFixed(2)),
    null => value.toStringAsFixed(1),
  };
}

/// The colour ramp with its two ends named, so the map needs no legend key.
class _Scale extends StatelessWidget {
  const _Scale({
    required this.low,
    required this.high,
    required this.cool,
    required this.hot,
  });

  final String low;
  final String high;
  final Color cool;
  final Color hot;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: 0.9),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
        border: Border.all(color: palette.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            low,
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 48,
            height: 6,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: <Color>[cool, hot]),
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            high,
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}
