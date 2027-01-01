import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/lap_analysis.dart';
import '../../application/sessions_providers.dart';
import 'compared_lap.dart';
import 'lap_picker_sheet.dart';

/// Which lap is playing, and which it is compared with. Each opens the list
/// it was chosen from.
class PlaybackHeader extends StatelessWidget {
  const PlaybackHeader({
    required this.lapNumber,
    required this.lapTime,
    required this.against,
    required this.againstTime,
    required this.onChooseLap,
    required this.onCompare,
    super.key,
  });

  final int lapNumber;
  final LapTime? lapTime;

  /// Null while nothing is compared.
  final ComparedLap? against;
  final LapTime? againstTime;
  final VoidCallback onChooseLap;

  /// Null while there is nothing to compare yet.
  final VoidCallback? onCompare;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String lap = strings.sessionSummaryLapNumber(lapNumber);
    final String time = lapTime?.shortLabel ?? '';
    final String choose = strings.lapPlaybackChooseLap(lap, time);
    final ComparedLap? against = this.against;

    if (against == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: RlPressable(
                  onPressed: onChooseLap,
                  scale: 0.98,
                  semanticLabel: choose,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      // Clear of the rounded corners a press is clipped to.
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _Named(
                            name: lap,
                            style: context.typography.titleLarge,
                          ),
                          Text(
                            time,
                            style: AppTypography.numeric(
                              size: 13,
                              color: palette.inkMuted,
                              weight: FontWeight.w400,
                            ).copyWith(letterSpacing: 0, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            RlIconButton(
              icon: const Icon(Icons.compare_arrows_rounded),
              semanticLabel: strings.compareAction,
              onPressed: onCompare,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _LapChip(
              name: lap,
              detail: time,
              color: palette.accent,
              semanticLabel: choose,
              onTap: onChooseLap,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _LapChip(
              name: against.lap,
              detail: <String>[
                ?against.date,
                ?againstTime?.shortLabel,
              ].join(', '),
              color: palette.compareLap,
              semanticLabel: strings.compareChangeLap(
                <String>[against.lap, ?against.date].join(', '),
              ),
              onTap: onCompare,
            ),
          ),
        ],
      ),
    );
  }
}

class _Named extends StatelessWidget {
  const _Named({required this.name, required this.style});

  final String name;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(name, style: style),
      const SizedBox(width: AppSpacing.xs),
      RlGlyph(RlGlyphs.chevronDown, size: 16, color: context.palette.inkMuted),
    ],
  );
}

/// One of two compared laps, with a dot of the colour it is drawn in below.
class _LapChip extends StatelessWidget {
  const _LapChip({
    required this.name,
    required this.detail,
    required this.color,
    required this.semanticLabel,
    required this.onTap,
  });

  final String name;
  final String detail;
  final Color color;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => RlPressable(
    onPressed: onTap,
    semanticLabel: semanticLabel,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: context.palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: AppSpacing.sm,
            height: AppSpacing.sm,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _Named(
                    name: name,
                    style: context.typography.titleMedium?.copyWith(
                      height: 1.2,
                    ),
                  ),
                  Text(
                    detail,
                    style: AppTypography.numeric(
                      size: 13,
                      color: context.palette.inkMuted,
                      weight: FontWeight.w400,
                    ).copyWith(letterSpacing: 0, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Picks another lap of this session to play. Null when dismissed.
Future<int?> showLapListSheet({
  required BuildContext context,
  required LapKey playing,
}) => showRlSheet<int>(
  context: context,
  builder: (_) => _LapListSheet(playing: playing),
);

class _LapListSheet extends ConsumerWidget {
  const _LapListSheet({required this.playing});

  final LapKey playing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<StoredLap> laps =
        ref.watch(sessionLapsProvider(playing.sessionId)).valueOrNull ??
        const <StoredLap>[];
    final StoredLap? best = LapAnalysis.bestAndWorstLap(laps).best;
    return RlSheet(
      title: context.strings.lapPlaybackLaps,
      children: <Widget>[
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          child: ColoredBox(
            color: context.palette.quietFill,
            child: Column(
              children: <Widget>[
                for (final StoredLap lap in laps)
                  if (lap.isRaced)
                    LapChoiceRow(
                      lap: lap,
                      best: best,
                      selected: lap.lapNumber == playing.lapNumber,
                      onTap: () => Navigator.of(context).pop(lap.lapNumber),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
