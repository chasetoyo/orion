import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_title_bar.dart';
import '../application/retry_saved_session.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'widgets/lap_quality_sheet.dart';
import 'widgets/lap_splits_table.dart';

/// Every lap of a session, split by segment.
class LapTimesScreen extends ConsumerWidget {
  const LapTimesScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'lap_times'),
      builder: (_) => LapTimesScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<List<StoredLap>> laps = ref.watch(
      sessionLapsProvider(sessionId),
    );

    return RlScaffold(
      appBar: RlTitleBar(title: strings.summaryLaps),
      body: laps.when(
        skipLoadingOnReload: true,
        loading: () => const SizedBox.shrink(),
        error: (Object error, StackTrace _) => RlFailureState(
          error: error,
          onRetry: () => retrySavedSession(ref, sessionId),
        ),
        data: (List<StoredLap> all) {
          final List<StoredLap> value = <StoredLap>[
            for (final StoredLap lap in all)
              if (lap.isRaced) lap,
          ];
          if (value.isEmpty) {
            return RlEmptyState(
              glyph: RlGlyphs.laps,
              title: strings.errorNotFound,
              message: strings.sessionsEmptyBody,
            );
          }
          return _Laps(sessionId: sessionId, laps: value);
        },
      ),
    );
  }
}

class _Laps extends ConsumerWidget {
  const _Laps({required this.sessionId, required this.laps});

  final String sessionId;
  final List<StoredLap> laps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The times are already here; the segments fill in when they land.
    final AsyncValue<ApiSessionSegments> segments = ref.watch(
      sessionSegmentsProvider(sessionId),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        LapSplitsTable(
          laps: laps,
          segments: segments.valueOrNull,
          optimal: ref.watch(sessionOptimalLapProvider(sessionId)),
          onTapLap: (StoredLap lap) => _actionFor(context, lap),
        ),
        // Said about the track, since nothing went wrong.
        if (segments.valueOrNull?.isEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              context.strings.segmentsEmptyBody,
              style: context.typography.bodySmall?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
      ],
    );
  }

  /// A clean lap plays back. Any other explains its verdict first.
  VoidCallback _actionFor(BuildContext context, StoredLap lap) => () async {
    if (!lap.quality.isClean) {
      final bool? play = await showLapQualitySheet(context, lap);
      if (play != true || !context.mounted) return;
    }
    await Navigator.of(context).push(
      LapPlaybackScreen.route(sessionId: sessionId, lapNumber: lap.lapNumber),
    );
  };
}
