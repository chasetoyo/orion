import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_title_bar.dart';
import '../../settings/application/units_controller.dart';
import '../application/driving_line.dart';
import '../application/lap_trace_providers.dart';
import '../application/retry_saved_session.dart';
import '../application/session_time_lost.dart';
import '../application/session_turns.dart';
import 'lap_playback_screen.dart';
import 'widgets/pick_bars.dart';
import 'widgets/screen_explanation.dart';
import 'widgets/track_parts_map.dart';

/// What each turn of the track usually costs, one picked at a time.
///
/// A session recorded on phone GPS shows its sectors instead. A fix a second
/// is about a tenth out in one turn, which is most of what a turn costs.
class TurnsScreen extends ConsumerWidget {
  const TurnsScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    builder: (_) => TurnsScreen(sessionId: sessionId),
  );

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<SessionTurns?> turns = ref.watch(
      sessionTurnsProvider(sessionId),
    );
    final bool isCoarse = turns.valueOrNull?.isCoarse ?? false;
    final AsyncValue<SessionTimeLost?>? sectors = isCoarse
        ? ref.watch(sessionTimeLostProvider(sessionId))
        : null;
    final bool showsSectors =
        sectors?.valueOrNull?.sectors.every(
          (BestSector s) => s.startM != null,
        ) ??
        false;
    final bool showsTurns = !isCoarse && turns.valueOrNull != null;
    return RlScaffold(
      appBar: RlTitleBar(
        title: strings.turnsTitle,
        actions: <Widget>[
          if (showsSectors)
            ExplanationButton(ScreenExplanation.sectors(strings))
          else if (showsTurns)
            ExplanationButton(ScreenExplanation.turns(strings)),
        ],
      ),
      body: switch ((turns, sectors)) {
        (AsyncValue<SessionTurns?>(hasError: true, :final Object? error), _) ||
        (
          _,
          AsyncValue<SessionTimeLost?>(hasError: true, :final Object? error),
        ) => RlFailureState(
          error: error,
          onRetry: () => retrySavedSession(ref, sessionId),
        ),
        (AsyncLoading<SessionTurns?>(), _) ||
        (_, AsyncLoading<SessionTimeLost?>()) => const SizedBox.shrink(),
        (_, AsyncData<SessionTimeLost?>(value: final SessionTimeLost lost))
            when showsSectors =>
          _Sectors(lost: lost, line: turns.valueOrNull!.line),
        (AsyncData<SessionTurns?>(value: final SessionTurns value), null) =>
          _Turns(sessionId: sessionId, turns: value),
        _ => RlEmptyState(
          glyph: RlGlyphs.laps,
          title: strings.turnsEmptyTitle,
          message: strings.turnsEmptyBody,
        ),
      },
    );
  }
}

class _Turns extends StatefulWidget {
  const _Turns({required this.sessionId, required this.turns});

  final String sessionId;
  final SessionTurns turns;

  @override
  State<_Turns> createState() => _TurnsState();
}

class _TurnsState extends State<_Turns> {
  /// Null until a turn is tapped, which shows the costliest.
  int? _picked;

  static const double _shortestMap = 130;
  static const double _tallestMap = 230;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionTurns turns = widget.turns;
    final TurnLoss turn = turns.turns.firstWhere(
      (TurnLoss t) => t.number == _picked,
      orElse: () => turns.costliest.first,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // Everything but the map keeps its size. The map takes what is left,
        // so one turn fits a screen, and a small phone scrolls a little.
        final double rest = MediaQuery.textScalerOf(context).scale(232) + 246;
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.lg,
            AppSpacing.page,
            AppSpacing.lg,
          ),
          children: <Widget>[
            ExplanationLine(ScreenExplanation.turns(strings)),
            const SizedBox(height: AppSpacing.lg),
            _Headline(turn: turn),
            SizedBox(
              height: (box.maxHeight - rest).clamp(_shortestMap, _tallestMap),
              child: TrackPartsMap(
                line: turns.line,
                parts: <TrackPart>[TrackPart.turn(turns.line, turn.stretch)],
                semanticLabel: strings.turnsMap,
              ),
            ),
            PickBars(
              pill: true,
              bars: <PickBar>[
                for (final TurnLoss t in turns.turns)
                  (
                    number: t.number,
                    ms: t.lossMs.round(),
                    semanticLabel:
                        '${strings.turnNumber(t.number)}, ${_loss(strings, t)}',
                  ),
              ],
              picked: turn.number,
              onPick: (int number) => setState(() => _picked = number),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Speeds(turn: turn),
            const SizedBox(height: AppSpacing.md),
            RlButton(
              label: strings.turnsSeeLine,
              variant: RlButtonVariant.secondary,
              onPressed: () => Navigator.of(context).push(
                LapPlaybackScreen.route(
                  sessionId: widget.sessionId,
                  lapNumber: turn.usualLap,
                  compareWith: (
                    sessionId: widget.sessionId,
                    lapNumber: turn.quickestLap,
                  ),
                  turn: turn.number,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _loss(AppStrings strings, TurnLoss turn) => strings.timeLostSeconds(
  LapTime.fromMilliseconds(
    turn.lossMs.round(),
  ).deltaLabel(const LapTime.zero()),
);

class _Headline extends StatelessWidget {
  const _Headline({required this.turn});

  final TurnLoss turn;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TextStyle? quiet = context.typography.bodyMedium?.copyWith(
      color: context.palette.inkMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(strings.turnNumber(turn.number), style: quiet),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _loss(strings, turn),
                  style: AppTypography.numeric(
                    size: 34,
                    color: context.palette.ink,
                  ).copyWith(letterSpacing: -1.2),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                strings.turnsVsQuickest,
                textAlign: TextAlign.end,
                style: quiet,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// How fast the usual lap and the quickest went in, round and out.
class _Speeds extends ConsumerWidget {
  const _Speeds({required this.turn});

  final TurnLoss turn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool imperial = ref.watch(unitsProvider) == UnitSystem.imperial;
    final TextStyle? quiet = context.typography.bodySmall;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Column(
        children: <Widget>[
          _SpeedRow(
            Text(
              imperial ? strings.unitMphShort : strings.unitKphShort,
              style: quiet,
            ),
            <Widget>[
              for (final String name in <String>[
                strings.turnEntry,
                strings.turnSlowest,
                strings.turnExit,
              ])
                Text(name, style: quiet),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _LapSpeeds(
            name: strings.turnsUsual,
            corner: turn.usual,
            color: palette.ink,
            imperial: imperial,
          ),
          const SizedBox(height: AppSpacing.sm),
          _LapSpeeds(
            name: strings.turnsQuickest,
            corner: turn.quickest,
            color: palette.success,
            imperial: imperial,
          ),
        ],
      ),
    );
  }
}

class _LapSpeeds extends StatelessWidget {
  const _LapSpeeds({
    required this.name,
    required this.corner,
    required this.color,
    required this.imperial,
  });

  final String name;

  /// Null when Perseus found no such turn in the lap.
  final ApiLapCorner? corner;
  final Color color;
  final bool imperial;

  String _shown(AppStrings strings, double? mph) {
    if (mph == null) return strings.gpsValueUnknown;
    final Speed speed = Speed.fromMph(mph);
    return '${imperial ? speed.wholeMph : speed.wholeKph}';
  }

  @override
  Widget build(BuildContext context) {
    return _SpeedRow(
      Text(
        name,
        style: context.typography.bodyLarge?.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
      <Widget>[
        for (final double? mph in <double?>[
          corner?.entrySpeedMph,
          corner?.minSpeedMph,
          corner?.exitSpeedMph,
        ])
          Text(
            _shown(context.strings, mph),
            style: AppTypography.numeric(size: 22, color: color),
          ),
      ],
    );
  }
}

/// A name, then figures lined up in columns.
class _SpeedRow extends StatelessWidget {
  const _SpeedRow(this.name, this.cells);

  final Widget name;
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: <Widget>[
      Expanded(flex: 3, child: name),
      for (final Widget cell in cells)
        Expanded(
          flex: 2,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(fit: BoxFit.scaleDown, child: cell),
          ),
        ),
    ],
  );
}

/// The phone GPS version: what each sector usually costs, to a tenth.
class _Sectors extends StatelessWidget {
  const _Sectors({required this.lost, required this.line});

  final SessionTimeLost lost;
  final DrivingLine line;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final Map<BestSector, int> tenths = <BestSector, int>{
      for (final BestSector s in lost.sectors) s: sectorTenths(lost, s),
    };
    final List<BestSector> ranked = <BestSector>[...lost.sectors]
      ..sort((BestSector a, BestSector b) {
        final int byLoss = tenths[b]!.compareTo(tenths[a]!);
        return byLoss != 0 ? byLoss : a.index.compareTo(b.index);
      });
    final int most = tenths[ranked.first]!;
    bool isWorst(BestSector s) => most > 0 && tenths[s] == most;
    String shown(BestSector s) =>
        strings.timeLostSeconds((tenths[s]! / 10).toStringAsFixed(1));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        ExplanationLine(ScreenExplanation.sectors(strings)),
        const SizedBox(height: AppSpacing.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => SizedBox(
            height: TrackPartsMap.heightFor(
              line,
              box.maxWidth,
              least: 230,
              most: 360,
            ),
            child: TrackPartsMap(
              line: line,
              parts: sectorParts(strings, lost),
              semanticLabel: strings.turnsMap,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final (int i, BestSector s) in ranked.indexed) ...<Widget>[
          if (i > 0) Divider(height: 1, color: palette.hairline),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    strings.analysisSector(s.number),
                    style: context.typography.bodyLarge?.copyWith(
                      color: palette.ink,
                    ),
                  ),
                ),
                Text(
                  shown(s),
                  style: AppTypography.numeric(
                    size: 17,
                    color: isWorst(s) ? palette.danger : palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(strings.turnsPhoneGps, style: context.typography.bodySmall),
      ],
    );
  }
}
