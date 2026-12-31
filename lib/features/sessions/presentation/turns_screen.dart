import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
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
import '../application/session_turns.dart';
import '../application/turn_pass.dart';
import 'lap_playback_screen.dart';
import 'widgets/graph_title.dart';
import 'widgets/pick_bars.dart';
import 'widgets/screen_explanation.dart';
import 'widgets/track_parts_map.dart';
import 'widgets/turn_speed_graph.dart';

/// What each turn of the track usually costs, where in it, and what the
/// quickest pass did differently. One turn at a time.
///
/// Not for a session recorded on phone GPS. A fix a second is about a tenth out
/// in one turn, which is most of what a turn costs.
class TurnsScreen extends ConsumerWidget {
  const TurnsScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'turns'),
    builder: (_) => TurnsScreen(sessionId: sessionId),
  );

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<SessionTurns?> turns = ref.watch(
      sessionTurnsProvider(sessionId),
    );
    final bool showsTurns = !(turns.valueOrNull?.isCoarse ?? true);
    return RlScaffold(
      appBar: RlTitleBar(
        title: strings.turnsTitle,
        actions: <Widget>[
          if (showsTurns) ExplanationButton(ScreenExplanation.turns(strings)),
        ],
      ),
      body: switch (turns) {
        AsyncValue<SessionTurns?>(hasError: true, :final Object? error) =>
          RlFailureState(
            error: error,
            onRetry: () => retrySavedSession(ref, sessionId),
          ),
        AsyncLoading<SessionTurns?>() => const SizedBox.shrink(),
        AsyncData<SessionTurns?>(value: final SessionTurns value)
            when showsTurns =>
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

  static const double _barHeight = 60;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionTurns turns = widget.turns;
    final TurnLoss turn = turns.turns.firstWhere(
      (TurnLoss t) => t.number == _picked,
      orElse: () => turns.costliest.first,
    );
    final TurnPasses? passes = turn.passes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.lg,
      ),
      children: <Widget>[
        _Headline(turn: turn, line: turns.line),
        const SizedBox(height: AppSpacing.md),
        _Difference(turn: turn),
        if (passes != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          TurnSpeedGraph(passes: passes),
        ],
        const SizedBox(height: AppSpacing.lg),
        _Figures(turn: turn),
        const SizedBox(height: AppSpacing.md),
        GraphTitle(strings.timeLostPerTurn),
        PickBars(
          pill: true,
          height: _barHeight,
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
  }
}

String _loss(AppStrings strings, TurnLoss turn) =>
    strings.timeLostSeconds('+${turn.lostLabel}');

/// The turn, what it usually costs, and where on the track it is.
class _Headline extends StatelessWidget {
  const _Headline({required this.turn, required this.line});

  final TurnLoss turn;
  final DrivingLine line;

  static const double _mapHeight = 112;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TextStyle? quiet = context.typography.bodyMedium?.copyWith(
      color: context.palette.inkMuted,
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(strings.turnNumber(turn.number), style: quiet),
              const SizedBox(height: AppSpacing.xxs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _loss(strings, turn),
                  style: AppTypography.numeric(
                    size: 34,
                    color: context.palette.ink,
                  ).copyWith(letterSpacing: -1.2),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(strings.turnsVsQuickest, style: quiet),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: SizedBox(
            height: _mapHeight,
            child: TrackPartsMap(
              line: line,
              parts: <TrackPart>[TrackPart.turn(line, turn.stretch)],
              semanticLabel: strings.turnsMap,
              compact: true,
            ),
          ),
        ),
      ],
    );
  }
}

/// What the quickest pass did differently, in one sentence.
class _Difference extends ConsumerWidget {
  const _Difference({required this.turn});

  final TurnLoss turn;

  /// Closer than this and two braking points are the same one.
  static const double _sameSpotM = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextStyle? style = context.typography.titleMedium;
    // Two lines' room for every turn, so the page holds still from one to the
    // next.
    final double line = (style?.fontSize ?? 0) * (style?.height ?? 1.3);
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: MediaQuery.textScalerOf(context).scale(line) * 2,
      ),
      child: Text(
        _sentence(context.strings, ref.watch(unitsProvider)),
        style: style,
      ),
    );
  }

  String _sentence(AppStrings strings, UnitSystem units) {
    final TurnPasses? passes = turn.passes;
    final TurnPart? worst = passes?.worst;
    if (passes == null || worst == null) return '';
    final ApiLapCorner? usual = turn.usual;
    final ApiLapCorner? quickest = turn.quickest;

    /// As the figures below print them, so the two agree.
    int faster(double? Function(ApiLapCorner) read) {
      final double? own = usual == null ? null : read(usual);
      final double? best = quickest == null ? null : read(quickest);
      return own == null || best == null
          ? 0
          : _whole(best, units) - _whole(own, units);
    }

    final double? usualBrakes = brakesBeforeM(usual, quickest: quickest);
    final double? quickestBrakes = brakesBeforeM(quickest, quickest: quickest);
    final double later = usualBrakes == null || quickestBrakes == null
        ? 0
        : usualBrakes - quickestBrakes;
    final double sooner = passes.soonerOnPowerM ?? 0;
    final int fasterIn = faster((ApiLapCorner c) => c.entrySpeedMph);
    final int fasterMiddle = faster((ApiLapCorner c) => c.minSpeedMph);
    final int fasterOut = faster((ApiLapCorner c) => c.exitSpeedMph);

    String speed(int gain) => switch (units) {
      UnitSystem.imperial => strings.sessionSummaryTopSpeedMph('$gain'),
      UnitSystem.metric => strings.sessionSummaryTopSpeedKph('$gain'),
    };
    String distance(double metres) =>
        Distance.fromMetres(metres.abs()).lengthLabel(units, strings);

    final List<String> gains = <String>[
      for (final PassGain gain in gainsFor(worst, <PassGain>{
        if (fasterIn >= 1) PassGain.fasterIn,
        if (later >= _sameSpotM) PassGain.brakesLater,
        if (later <= -_sameSpotM) PassGain.brakesEarlier,
        if (fasterMiddle >= 1) PassGain.fasterMiddle,
        if (sooner >= _sameSpotM) PassGain.soonerOnPower,
        if (fasterOut >= 1) PassGain.fasterOut,
      }))
        switch (gain) {
          PassGain.fasterIn => strings.turnsFasterIn(speed(fasterIn)),
          PassGain.brakesLater => strings.turnsBrakesLater(distance(later)),
          PassGain.brakesEarlier => strings.turnsBrakesEarlier(distance(later)),
          PassGain.fasterMiddle => strings.turnsFasterMiddle(
            speed(fasterMiddle),
          ),
          PassGain.soonerOnPower => strings.turnsSoonerOnPower(
            distance(sooner),
          ),
          PassGain.fasterOut => strings.turnsFasterOut(speed(fasterOut)),
        },
    ];
    return switch (gains) {
      <String>[final String only] => strings.turnsQuickestDid(only),
      <String>[final String first, final String second] =>
        strings.turnsQuickestDidBoth(first, second),
      _ => '',
    };
  }
}

int _whole(double mph, UnitSystem units) {
  final Speed speed = Speed.fromMph(mph);
  return units == UnitSystem.imperial ? speed.wholeMph : speed.wholeKph;
}

/// Where the usual lap and the quickest braked, and how fast each was at its
/// slowest and on the way out.
class _Figures extends ConsumerWidget {
  const _Figures({required this.turn});

  final TurnLoss turn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final TextStyle? quiet = context.typography.bodySmall;

    String speed(double? mph) => mph == null
        ? strings.gpsValueUnknown
        : Speed.fromMph(mph).label(units, strings);
    String braking(ApiLapCorner? corner) {
      if (corner == null) return strings.gpsValueUnknown;
      final double? before = brakesBeforeM(corner, quickest: turn.quickest);
      return before == null
          ? strings.turnNoBraking
          : Distance.fromMetres(before).lengthLabel(units, strings);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.hairline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Column(
        children: <Widget>[
          _Row(
            const SizedBox.shrink(),
            Text(strings.turnsUsual, style: quiet),
            Text(strings.turnsQuickest, style: quiet),
          ),
          for (final (int i, (String name, String usual, String quickest))
              in <(String, String, String)>[
                (
                  strings.turnBrakesAt,
                  braking(turn.usual),
                  braking(turn.quickest),
                ),
                (
                  strings.turnSlowest,
                  speed(turn.usual?.minSpeedMph),
                  speed(turn.quickest?.minSpeedMph),
                ),
                (
                  strings.turnExit,
                  speed(turn.usual?.exitSpeedMph),
                  speed(turn.quickest?.exitSpeedMph),
                ),
              ].indexed) ...<Widget>[
            if (i > 0) Divider(height: 1, color: palette.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: _Row(
                Text(
                  name,
                  style: context.typography.bodyLarge?.copyWith(
                    color: palette.ink,
                  ),
                ),
                Text(
                  usual,
                  style: AppTypography.numeric(size: 17, color: palette.ink),
                ),
                Text(
                  quickest,
                  style: AppTypography.numeric(
                    size: 17,
                    color: palette.success,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A name, then the two laps' figures lined up in columns.
class _Row extends StatelessWidget {
  const _Row(this.name, this.usual, this.quickest);

  final Widget name;
  final Widget usual;
  final Widget quickest;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(flex: 4, child: name),
      for (final Widget cell in <Widget>[usual, quickest])
        Expanded(
          flex: 3,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(fit: BoxFit.scaleDown, child: cell),
          ),
        ),
    ],
  );
}
