import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_best_mark.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../tracks/application/track_config_names.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/ghost_lap.dart';
import '../../application/lap_analysis.dart';
import '../../application/retry_saved_session.dart';
import '../../application/sessions_providers.dart';

/// Picks the lap to compare with, from this session or any other on the same
/// layout. Null when dismissed; a null `ghost` when turned off, by a button
/// called [clearLabel].
Future<({LapKey? ghost})?> showLapPickerSheet({
  required BuildContext context,
  required LapKey replayed,
  required LapKey? current,
  required String clearLabel,
}) => showRlSheet<({LapKey? ghost})>(
  context: context,
  builder: (_) => _LapPickerSheet(
    replayed: replayed,
    current: current,
    clearLabel: clearLabel,
  ),
);

/// A card for each session, opening in place onto its laps. One sheet rather
/// than a second over the first, so the sessions stay in sight.
class _LapPickerSheet extends ConsumerStatefulWidget {
  const _LapPickerSheet({
    required this.replayed,
    required this.current,
    required this.clearLabel,
  });

  final LapKey replayed;
  final LapKey? current;
  final String clearLabel;

  @override
  ConsumerState<_LapPickerSheet> createState() => _LapPickerSheetState();
}

class _LapPickerSheetState extends ConsumerState<_LapPickerSheet> {
  /// The session whose laps are showing. Null once the driver closes it.
  late String? _open = widget.current?.sessionId ?? widget.replayed.sessionId;

  void _pick(LapKey? lap) => Navigator.of(context).pop((ghost: lap));

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final String here = widget.replayed.sessionId;
    final StoredSession? session = ref
        .watch(sessionByIdProvider(here))
        .valueOrNull;
    final List<StoredSession> others = ref.watch(ghostSessionsProvider(here));
    final LapKey? best = ref.watch(personalBestLapProvider(here)).valueOrNull;
    final LapTime? bestTime = others
        .where((StoredSession s) => s.id == best?.sessionId)
        .firstOrNull
        ?.summary
        ?.bestLap;

    return RlSheet(
      title: strings.compareTitle,
      // Pinned, so it is in reach however many laps are listed.
      actions: <Widget>[
        if (widget.current != null)
          RlButton(
            label: widget.clearLabel,
            variant: RlButtonVariant.secondary,
            onPressed: () => _pick(null),
          ),
      ],
      children: <Widget>[
        if (best != null)
          _PersonalBestCard(time: bestTime, onTap: () => _pick(best)),
        for (final StoredSession s in <StoredSession>[?session, ...others])
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: _SessionCard(
              session: s,
              title: s.id == here
                  ? strings.compareThisSession
                  : _dateOf(s, strings),
              open: _open == s.id,
              onToggle: () =>
                  setState(() => _open = _open == s.id ? null : s.id),
              replayed: widget.replayed,
              current: widget.current,
              onPick: _pick,
            ),
          ),
      ],
    );
  }
}

String _dateOf(StoredSession session, AppStrings strings) =>
    switch (session.startedAt) {
      final DateTime at => DateFormatting.sessionDate(
        at.toLocal(),
        strings.localeName,
      ),
      null => strings.sessionsUnknownTrack,
    };

/// The driver's quickest lap here, one tap away. Shaped like the session cards
/// below it, which is what says it can be pressed.
class _PersonalBestCard extends StatelessWidget {
  const _PersonalBestCard({required this.time, required this.onTap});

  final LapTime? time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String label = context.strings.comparePersonalBest;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: <String>[label, ?time?.shortLabel].join(', '),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.quietFill,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: context.typography.titleMedium)),
            const RlBestMark(),
            if (time case final LapTime time)
              Text(
                time.shortLabel,
                style: AppTypography.numeric(
                  size: 17,
                  color: palette.success,
                  weight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SessionCard extends ConsumerWidget {
  const _SessionCard({
    required this.session,
    required this.title,
    required this.open,
    required this.onToggle,
    required this.replayed,
    required this.current,
    required this.onPick,
  });

  static const double _markWidth = 56;
  static const double _markHeight = 48;

  final StoredSession session;
  final String title;
  final bool open;
  final VoidCallback onToggle;
  final LapKey replayed;
  final LapKey? current;
  final ValueChanged<LapKey> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final StoredSessionSummary? summary = session.summary;
    return Semantics(
      expanded: open,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        child: ColoredBox(
          color: palette.quietFill,
          child: AnimatedSize(
            duration: AppDurations.quick,
            curve: AppCurves.standard,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                RlPressable(
                  onPressed: onToggle,
                  scale: 1,
                  semanticLabel: title,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: <Widget>[
                        TrackLayoutMark(
                          config: ref.watch(
                            trackConfigsByIdProvider,
                          )[session.trackConfigId],
                          size: _markWidth,
                          height: _markHeight,
                          strokeWidth: 2,
                          padding: AppSpacing.xs,
                          color: palette.inkMuted,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                title,
                                style: context.typography.titleMedium,
                              ),
                              // Two sessions on one track day differ only by
                              // the clock.
                              if (session.startedAt case final DateTime at)
                                Text(
                                  DateFormatting.clockTime(
                                    at.toLocal(),
                                    strings.localeName,
                                    use24Hour:
                                        MediaQuery.alwaysUse24HourFormatOf(
                                          context,
                                        ),
                                  ),
                                  style: context.typography.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            if (summary?.bestLap case final LapTime best)
                              Text(
                                best.shortLabel,
                                style: AppTypography.numeric(
                                  size: 16,
                                  color: palette.ink,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            if (summary?.scoreOverall
                                case final double score) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              RlScoreChip(
                                score: score,
                                lowConfidence: summary!.isLowConfidence,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AnimatedRotation(
                          turns: open ? 0.5 : 0,
                          duration: AppDurations.quick,
                          child: RlGlyph(
                            RlGlyphs.chevronDown,
                            size: 18,
                            color: palette.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (open)
                  _LapRows(
                    sessionId: session.id,
                    replayed: replayed,
                    current: current,
                    onPick: onPick,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A session's laps, each with its gap to that session's best.
class _LapRows extends ConsumerWidget {
  const _LapRows({
    required this.sessionId,
    required this.replayed,
    required this.current,
    required this.onPick,
  });

  final String sessionId;
  final LapKey replayed;
  final LapKey? current;
  final ValueChanged<LapKey> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    Widget say(String text) => Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Text(
        text,
        style: context.typography.bodyMedium?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );

    return ref
        .watch(sessionLapsProvider(sessionId))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: RlActivityDots()),
          ),
          error: (Object error, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: RlNotice(
              message: AppFailure.of(error).describe(strings),
              actionLabel: strings.actionTryAgain,
              onAction: () => unawaited(retrySavedSession(ref, sessionId)),
            ),
          ),
          data: (List<StoredLap> laps) {
            final StoredLap? best = LapAnalysis.bestAndWorstLap(laps).best;
            final List<Widget> rows = <Widget>[
              for (final StoredLap lap in laps)
                if ((sessionId: sessionId, lapNumber: lap.lapNumber)
                    case final LapKey key when lap.isRaced && key != replayed)
                  LapChoiceRow(
                    lap: lap,
                    best: best,
                    selected: key == current,
                    onTap: () => onPick(key),
                  ),
            ];
            return rows.isEmpty
                ? say(strings.compareNoLaps)
                : Column(children: rows);
          },
        );
  }
}

/// One lap in a list to choose from, with its gap to the session's best.
class LapChoiceRow extends StatelessWidget {
  const LapChoiceRow({
    required this.lap,
    required this.best,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final StoredLap lap;
  final StoredLap? best;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final bool isBest = lap.id == best?.id;
    final LapTime time = lap.duration!;
    return RlPressable(
      onPressed: onTap,
      scale: 1,
      highlightRadius: 0,
      semanticLabel:
          '${strings.sessionSummaryLapNumber(lap.lapNumber)}, ${time.shortLabel}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? palette.selectedWash : null,
          border: Border(top: BorderSide(color: palette.hairline)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.sessionSummaryLapNumber(lap.lapNumber),
                    style: context.typography.bodyLarge?.copyWith(
                      color: selected ? palette.accent : palette.ink,
                    ),
                  ),
                  if (best?.duration case final LapTime target)
                    Text(
                      isBest
                          ? strings.lapTimesLegendBest
                          : time.deltaLabel(target),
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (isBest) const RlBestMark(),
            Text(
              time.shortLabel,
              style: AppTypography.numeric(
                size: 17,
                color: isBest ? palette.success : palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
