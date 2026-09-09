import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_stat_tile.dart';
import '../application/session_insights_providers.dart';
import 'widgets/gg_plot.dart';

/// The friction circle, and the honesty note it sometimes has to carry.
///
/// **`aligned: false` is said first and said plainly.** It means the
/// accelerometer frame could not be rotated into the car's, so the axes are
/// the phone's own and the plot is a blob turned by however the phone was
/// mounted. A driver who reads a mounting angle as a driving flaw is worse
/// served than one shown nothing, so the caveat sits above the picture rather
/// than in a footnote under it.
class SessionGgScreen extends ConsumerWidget {
  const SessionGgScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionGgScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionGg> gg = ref.watch(sessionGgProvider(sessionId));

    return RlScaffold(
      appBar: RlAppBar(title: strings.ggTitle, showBackButton: true),
      body: gg.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          icon: Icons.cloud_off_rounded,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (ApiSessionGg value) => value.isEmpty
            ? RlEmptyState(
                icon: Icons.bubble_chart_outlined,
                title: strings.ggEmptyTitle,
                message: strings.ggEmptyBody,
              )
            : _Body(gg: value),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.gg});

  final ApiSessionGg gg;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        if (!gg.aligned)
          RlNotice(
            message: '${strings.ggUnalignedTitle}. ${strings.ggUnalignedBody}',
            tone: RlNoticeTone.info,
          )
        else if (gg.rotationConfidence case final double confidence)
          Text(
            strings.ggAlignedConfidence(
              '${(confidence.clamp(0.0, 1.0) * 100).round()}',
            ),
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        GgPlot(
          gg: gg,
          brakingLabel: strings.ggAxisBraking,
          powerLabel: strings.ggAxisAccel,
          leftLabel: strings.ggAxisLeft,
          rightLabel: strings.ggAxisRight,
          ringLabel: strings.cornerGForce,
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: <Widget>[
            Expanded(
              child: RlStatTile(
                icon: Icons.speed_outlined,
                value: strings.cornerGForce(gg.peakG.toStringAsFixed(2)),
                label: strings.ggPeakG,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: RlStatTile(
                icon: Icons.circle_outlined,
                value: '${(gg.roundness.clamp(0.0, 1.0) * 100).round()}%',
                label: strings.ggRoundness,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          strings.ggRoundnessExplainer,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
      ],
    );
  }
}
