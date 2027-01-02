import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../lap_timer/presentation/widgets/session_type_display.dart';
import '../../../sessions/presentation/widgets/session_row.dart';
import '../../../sessions/presentation/widgets/session_title.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/shared_session.dart';
import '../shared_session_screen.dart';
import 'driver_avatar.dart';

/// Another driver's session in a list, in the shape of this driver's own.
class SharedSessionRow extends ConsumerWidget {
  const SharedSessionRow({
    required this.shared,
    required this.showDriver,
    super.key,
  });

  static const double _markWidth = 80;
  static const double _markHeight = 64;

  final SharedSession shared;

  /// Off on the driver's own page, where every row is theirs.
  final bool showDriver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredSession session = shared.session;
    final String title = sessionTitle(session, strings);
    final LapTime? best = session.summary?.bestLap;
    final double? score = session.summary?.scoreOverall;

    return Padding(
      padding: SessionRow.cardInsets,
      child: RlPressable(
        onPressed: () {
          // The page opens on what this row already shows.
          ref.read(openedRowsProvider)[session.id] = shared;
          Navigator.of(context).push(SharedSessionScreen.route(session.id));
        },
        highlightRadius: SessionRow.cardRadius,
        semanticLabel: showDriver
            ? '${shared.driver.displayName}, $title'
            : title,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.all(
              Radius.circular(SessionRow.cardRadius),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (showDriver) ...<Widget>[
                _Driver(shared: shared),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: <Widget>[
                  if (session.isFreeDrive)
                    SizedBox(
                      width: _markWidth,
                      height: _markHeight,
                      child: Icon(
                        SessionType.freeDrive.icon,
                        color: palette.inkMuted,
                      ),
                    )
                  else
                    TrackLayoutMark(
                      config: ref.watch(
                        trackConfigsByIdProvider,
                      )[session.trackConfigId],
                      size: _markWidth,
                      height: _markHeight,
                      strokeWidth: 2.4,
                      padding: AppSpacing.xs,
                      color: palette.inkMuted,
                    ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(title, style: context.typography.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _detail(strings),
                          style: context.typography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      if (best != null)
                        Text(
                          best.label,
                          style: AppTypography.numeric(
                            size: 16,
                            color: palette.ink,
                            weight: FontWeight.w600,
                          ).copyWith(letterSpacing: 0),
                        ),
                      if (score != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        RlScoreChip(
                          score: score,
                          lowConfidence: session.summary!.isLowConfidence,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _detail(AppStrings strings) => <String>[
    ?shared.session.configName,
    if (shared.session.startedAt case final DateTime at)
      DateFormatting.sessionDate(
        at.toLocal(),
        strings.localeName,
      ).replaceAll(' ', '\u00a0'),
  ].join(' · ');
}

class _Driver extends StatelessWidget {
  const _Driver({required this.shared});

  final SharedSession shared;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      DriverAvatar(driver: shared.driver, diameter: 24),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          shared.driver.displayName,
          style: context.typography.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
