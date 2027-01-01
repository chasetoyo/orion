import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_map.dart';
import '../../application/ghost_lap.dart';
import '../../application/lap_turns.dart';
import '../../application/playback_channel.dart';
import 'compared_lap.dart';
import 'playback_controls.dart';
import 'playback_lanes.dart';
import 'turn_labels_painter.dart';

/// The line on the track, and the turn being driven under it.
///
/// The map takes whatever the rest leaves and never scrolls, so a pan on it is
/// only ever a pan.
class PlaybackLineView extends StatelessWidget {
  const PlaybackLineView({
    required this.map,
    required this.legend,
    required this.clock,
    required this.turn,
    required this.following,
    required this.onFollowing,
    this.mapControl,
    super.key,
  });

  final Widget map;

  /// Beside the button that follows the car, on a map that has another look.
  final Widget? mapControl;
  final Widget legend;
  final Widget clock;

  /// Null on a layout with no corners to divide it.
  final Widget? turn;
  final bool following;
  final ValueChanged<bool> onFollowing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              map,
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.md,
                child: Row(
                  children: <Widget>[
                    PlaybackFollowToggle(
                      following: following,
                      onChanged: onFollowing,
                    ),
                    if (mapControl case final Widget control) ...<Widget>[
                      const SizedBox(width: AppSpacing.sm),
                      control,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xs,
            AppSpacing.md,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(fit: BoxFit.scaleDown, child: clock),
              ),
              const SizedBox(height: AppSpacing.xs),
              Align(alignment: Alignment.centerLeft, child: legend),
              ?turn,
            ],
          ),
        ),
      ],
    );
  }
}

/// The colour a stretch of the line is drawn in.
Color phaseColor(
  AppPalette palette,
  DrivePhase phase, {
  required bool onTiles,
}) => switch (phase) {
  DrivePhase.braking => onTiles ? palette.mapBraking : palette.warning,
  DrivePhase.steady => onTiles ? palette.mapSteady : palette.inkFaint,
  DrivePhase.accelerating => onTiles ? palette.mapLap : palette.accent,
};

/// A channel colouring the map, and its lowest and highest readings.
typedef ChannelRamp = ({String name, String low, String high});

/// What [channel] ran from and to, in the driver's units.
ChannelRamp channelRamp(
  PlaybackChannel channel,
  (double, double) range,
  UnitSystem units,
) => (
  name: channel.name,
  low: playbackReading(channel, range.$1, units),
  high: '${playbackReading(channel, range.$2, units)} ${channel.unitFor(units)}'
      .trimRight(),
);

/// One colour for each of [values], by where it falls in [range].
List<Color> channelColors(
  AppPalette palette,
  Iterable<double?> values,
  (double, double) range,
) {
  final (double low, double high) = range;
  return <Color>[
    for (final double? v in values)
      v == null || !v.isFinite || high == low
          ? palette.inkFaint
          : Color.lerp(
              palette.channelRampCool,
              palette.channelRampHot,
              (v - low) / (high - low),
            )!,
  ];
}

/// What the colours on the map mean: the two laps, or what the car was doing,
/// or how far up its range a channel was.
class PlaybackLegend extends StatelessWidget {
  const PlaybackLegend({
    required this.lap,
    required this.other,
    required this.showsPhases,
    required this.onTiles,
    this.ramp,
    super.key,
  });

  /// Null unless a channel colours the map.
  final ChannelRamp? ramp;

  /// Both null unless two laps are compared.
  final String? lap;
  final ComparedLap? other;
  final bool showsPhases;
  final bool onTiles;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? lap = this.lap;
    final ComparedLap? other = this.other;
    final List<(Color, String)> entries = <(Color, String)>[
      if (lap != null && other != null) ...<(Color, String)>[
        (onTiles ? palette.mapLap : palette.accent, lap),
        (
          onTiles ? palette.mapCompareLap : palette.compareLap,
          switch (other.date) {
            final String date => strings.compareLapOn(other.lap, date),
            null => other.lap,
          },
        ),
      ] else if (showsPhases)
        for (final DrivePhase phase in DrivePhase.values)
          (
            phaseColor(palette, phase, onTiles: onTiles),
            switch (phase) {
              DrivePhase.braking => strings.playbackBraking,
              DrivePhase.steady => strings.playbackSteady,
              DrivePhase.accelerating => strings.playbackAccelerating,
            },
          ),
    ];
    if (entries.isEmpty) {
      return switch (ramp) {
        null => const SizedBox.shrink(),
        final ChannelRamp ramp => _RampKey(ramp: ramp),
      };
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: <Widget>[
          for (final (Color color, String label) in entries) ...<Widget>[
            Container(
              width: 16,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: palette.inkFaint, width: 0.5),
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.xs),
                ),
              ),
            ),
            const SizedBox(width: AppRadii.sm),
            Text(
              label,
              style: context.typography.labelSmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

class _RampKey extends StatelessWidget {
  const _RampKey({required this.ramp});

  final ChannelRamp ramp;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final TextStyle? style = context.typography.labelSmall?.copyWith(
      color: palette.inkMuted,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: <Widget>[
          Text(ramp.name, style: style?.copyWith(color: palette.ink)),
          const SizedBox(width: AppSpacing.sm),
          Text(ramp.low, style: style),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 40,
            height: 6,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  palette.channelRampCool,
                  palette.channelRampHot,
                ],
              ),
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.xs),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(ramp.high, style: style),
        ],
      ),
    );
  }
}

/// How far a turn's number sits off the line, and how near a tap must be.
const double _badgeOffset = 26;
const double _tapReach = 40;

/// Each turn's slowest speed and brake point, or with the [whole] track in
/// view, its number.
TurnLabelsPainter turnLabels(
  BuildContext context, {
  required MapCamera camera,
  required List<GeoPoint> positions,
  required List<LapTurn> turns,
  required LapTurn? current,
  required GhostLap? ghost,
  required List<LapTurn> ghostTurns,
  required UnitSystem units,
  required bool whole,
}) {
  final AppPalette palette = context.palette;
  final AppStrings strings = context.strings;
  final bool imperial = units == UnitSystem.imperial;

  /// The way the car is going at [i], as a unit vector on screen.
  Offset along(List<GeoPoint> line, int i) {
    final Offset d =
        camera.toScreen(line[(i + 2).clamp(0, line.length - 1)]) -
        camera.toScreen(line[(i - 2).clamp(0, line.length - 1)]);
    return d.distance == 0 ? const Offset(1, 0) : d / d.distance;
  }

  /// 1 when the turn goes to the right on screen, -1 to the left.
  double bend(LapTurn turn) {
    final int i = turn.apexIndex;
    Offset at(int k) =>
        camera.toScreen(positions[k.clamp(0, positions.length - 1)]);
    final Offset before = at(i) - at(i - 8);
    final Offset after = at(i + 8) - at(i);
    return before.dx * after.dy - before.dy * after.dx >= 0 ? 1 : -1;
  }

  /// Off the line towards the middle of the track, where the map has room.
  Offset badgeAt(LapTurn turn) {
    final Offset at = camera.toScreen(positions[turn.apexIndex]);
    final Offset way = along(positions, turn.apexIndex);
    final Offset across = Offset(-way.dy, way.dx) * _badgeOffset;
    final Offset middle = camera.size.center(Offset.zero);
    return (at + across - middle).distance < (at - across - middle).distance
        ? at + across
        : at - across;
  }

  final List<TurnPin> pins = <TurnPin>[];
  void pinTurn(
    List<GeoPoint> line,
    LapTurn turn, {
    required Color color,
    required Color braking,
    required double side,
    required bool withUnit,
  }) {
    final double? mph = turn.corner.minSpeedMph;
    if (mph != null) {
      final Speed speed = Speed.fromMph(mph);
      final String figure = '${imperial ? speed.wholeMph : speed.wholeKph}';
      final String unit = imperial
          ? strings.unitMphShort
          : strings.unitKphShort;
      pins.add(
        TurnPin(
          at: camera.toScreen(line[turn.apexIndex]),
          along: along(line, turn.apexIndex),
          side: side,
          text: withUnit ? '$figure $unit' : figure,
          color: color,
        ),
      );
    }
    if (turn.brakeIndex case final int i) {
      pins.add(
        TurnPin(
          at: camera.toScreen(line[i]),
          along: along(line, i),
          side: side,
          text: strings.turnBrakePin,
          color: braking,
          crossesLine: true,
        ),
      );
    }
  }

  if (!whole) {
    for (final LapTurn turn in turns) {
      final double inside = bend(turn);
      // Two laps already have the unit under the map, once for both.
      pinTurn(
        positions,
        turn,
        color: ghost == null ? palette.mapSteady : palette.mapLap,
        braking: ghost == null ? palette.mapBraking : palette.mapLap,
        side: inside,
        withUnit: ghost == null,
      );
      if (ghost == null) continue;
      for (final LapTurn other in ghostTurns) {
        if (other.number != turn.number) continue;
        pinTurn(
          ghost.positions,
          other,
          color: palette.mapCompareLap,
          braking: palette.mapCompareLap,
          side: -inside,
          withUnit: false,
        );
      }
    }
  }

  return TurnLabelsPainter(
    pins: pins,
    badges: <TurnBadge>[
      if (whole)
        for (final LapTurn turn in turns)
          TurnBadge(
            at: badgeAt(turn),
            number: turn.number,
            current: turn == current,
          ),
    ],
    style: context.typography.labelMedium!.copyWith(
      fontWeight: FontWeight.w700,
    ),
    plate: palette.mapLabel,
    lead: palette.mapSteady,
    currentPlate: palette.mapLap,
    currentInk: AppColors.azureInk,
    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
  );
}

/// The turn a tap at [at] was meant for, if any. [points] is the lap on
/// screen.
LapTurn? turnNear(
  Offset at, {
  required List<Offset> points,
  required List<LapTurn> turns,
}) {
  LapTurn? nearest;
  double best = _tapReach + _badgeOffset;
  for (final LapTurn turn in turns) {
    final double off = (points[turn.apexIndex] - at).distance;
    if (off < best) {
      best = off;
      nearest = turn;
    }
  }
  return nearest;
}
