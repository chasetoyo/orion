import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../tracks/presentation/track_detail_screen.dart';
import '../../tracks/presentation/widgets/track_layout_mark.dart';
import '../application/driver_history.dart';
import 'widgets/profile_fact_row.dart';

/// Every track the driver has been to, with the best lap on each layout.
class DrivenTracksScreen extends ConsumerWidget {
  const DrivenTracksScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'driven_tracks'),
    builder: (BuildContext context) => const DrivenTracksScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<DrivenTrack> tracks =
        ref.watch(driverHistoryProvider)?.tracks ?? const <DrivenTrack>[];

    return RlScaffold(
      appBar: RlAppBar(title: strings.drivenTracksTitle, showBackButton: true),
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: tracks.length + 1,
        itemBuilder: (BuildContext context, int index) => index == 0
            ? const _Columns()
            : _TrackEntry(track: tracks[index - 1], isFirst: index == 1),
      ),
    );
  }
}

/// What the order and the right-hand figures mean.
class _Columns extends StatelessWidget {
  const _Columns();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            strings.drivenTracksOrder,
            style: context.typography.bodySmall,
          ),
        ),
        Text(strings.drivenTracksBestLap, style: context.typography.bodySmall),
      ],
    );
  }
}

class _TrackEntry extends StatelessWidget {
  const _TrackEntry({required this.track, required this.isFirst});

  static const double _markWidth = 76;
  static const double _gap = AppSpacing.md + AppSpacing.xxs;

  final DrivenTrack track;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: () =>
          Navigator.of(context).push(TrackDetailScreen.route(track.track.id)),
      scale: 0.99,
      // Square, or the rounded clip eats the ends of the divider.
      highlightRadius: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: _gap),
        decoration: isFirst
            ? null
            : BoxDecoration(
                border: Border(top: BorderSide(color: palette.hairline)),
              ),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                TrackLayoutMark(
                  config: track.layouts.first.config,
                  size: _markWidth,
                  height: 60,
                  strokeWidth: 2.2,
                  padding: AppSpacing.xs,
                  color: palette.accent,
                ),
                const SizedBox(width: _gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        track.track.name,
                        style: context.typography.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        context.strings.profileSessionCount(track.sessionCount),
                        style: context.typography.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const ProfileChevron(),
              ],
            ),
            for (final DrivenLayout layout in track.layouts)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: _markWidth + _gap,
                  top: AppSpacing.sm,
                ),
                child: _LayoutLine(layout: layout),
              ),
          ],
        ),
      ),
    );
  }
}

class _LayoutLine extends StatelessWidget {
  const _LayoutLine({required this.layout});

  final DrivenLayout layout;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            layout.config.name,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          layout.bestLap?.label ?? '—',
          style: AppTypography.numeric(
            size: 15,
            color: palette.ink,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
