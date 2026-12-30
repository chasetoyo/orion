import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/driving_line.dart';
import '../../application/lap_trace_providers.dart';
import '../../application/session_time_lost.dart';
import '../../application/session_turns.dart';
import '../widgets/track_parts_map.dart';
import 'summary_card.dart';
import 'summary_loading.dart';
import 'summary_routes.dart';

/// The three turns that usually cost the most, picked out on the track.
///
/// Sectors instead on phone GPS, as on the screen behind it: a fix a second is
/// too rough for one turn. Nothing at all without a driving line.
class CostliestTurnsCard extends ConsumerWidget {
  const CostliestTurnsCard({
    required this.sessionId,
    this.cleanLaps,
    super.key,
  });

  final String sessionId;

  /// How many the summary counted, when it says.
  final int? cleanLaps;

  static const int _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<SessionTurns?> answer = ref.watch(
      sessionTurnsProvider(sessionId),
    );
    final SessionTurns? turns = answer.valueOrNull;
    if (turns == null) {
      final DrivingLine? line = ref.watch(
        sessionDrivingLineProvider(sessionId),
      );
      return line != null &&
              line.turns.isNotEmpty &&
              answer.isFirstLoad &&
              (cleanLaps ?? SessionTurns.fewestLaps) >= SessionTurns.fewestLaps
          ? _Loading(line: line)
          : const SizedBox.shrink();
    }

    if (turns.isCoarse) {
      final SessionTimeLost? lost = ref
          .watch(sessionTimeLostProvider(sessionId))
          .valueOrNull;
      if (lost == null ||
          lost.sectors.any((BestSector s) => s.startM == null)) {
        return const SizedBox.shrink();
      }
      return SummaryCard.next(
        title: strings.summaryCostliestSectors,
        route: () => SummaryRoutes.turns(sessionId),
        child: _Map(
          line: turns.line,
          child: TrackPartsMap(
            line: turns.line,
            parts: sectorParts(strings, lost),
            semanticLabel: strings.turnsMap,
          ),
        ),
      );
    }

    // A turn that costs nothing as shown is not a costly one.
    final List<TurnLoss> costly = <TurnLoss>[
      for (final TurnLoss t in turns.costliest.take(_shown))
        if (t.lossMs >= 5) t,
    ];
    if (costly.isEmpty) return const SizedBox.shrink();
    return SummaryCard.next(
      title: strings.summaryCostliestTurns,
      route: () => SummaryRoutes.turns(sessionId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Map(
            line: turns.line,
            child: TrackPartsMap(
              line: turns.line,
              parts: costliestTurnParts(turns, costly.length),
              semanticLabel: strings.turnsMap,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              for (final TurnLoss t in costly) Expanded(child: _Turn(turn: t)),
              // Keeps two turns in the columns three would have.
              for (int i = costly.length; i < _shown; i++) const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

/// The track, in as much height as its shape needs to fill the card.
class _Map extends StatelessWidget {
  const _Map({required this.line, required this.child});

  static const double _least = 200;
  static const double _most = 320;

  final DrivingLine line;

  /// Null while it loads.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => LoadingGraph(
        height: TrackPartsMap.heightFor(
          line,
          box.maxWidth,
          least: _least,
          most: _most,
        ),
        child: child,
      ),
    );
  }
}

/// The card at its finished height. Untitled, because whether it is about turns
/// or sectors depends on the recording being read.
class _Loading extends StatelessWidget {
  const _Loading({required this.line});

  final DrivingLine line;

  @override
  Widget build(BuildContext context) {
    return SummaryCard.next(
      title: null,
      child: Column(
        children: <Widget>[
          _Map(line: line, child: null),
          const SizedBox(height: AppSpacing.sm),
          const Opacity(
            opacity: 0,
            child: _Figures(label: '', figure: ''),
          ),
        ],
      ),
    );
  }
}

class _Turn extends StatelessWidget {
  const _Turn({required this.turn});

  final TurnLoss turn;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _Figures(
      label: strings.turnNumber(turn.number),
      figure: strings.timeLostSeconds(
        (turn.lossMs.round() / 1000).toStringAsFixed(2),
      ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.label, required this.figure});

  final String label;
  final String figure;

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
        const SizedBox(height: AppSpacing.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            figure,
            style: AppTypography.numeric(
              size: 20,
              color: palette.ink,
            ).copyWith(letterSpacing: -0.5),
          ),
        ),
      ],
    );
  }
}
