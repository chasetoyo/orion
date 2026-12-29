import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../application/drive_line.dart';
import '../../application/lap_turns.dart';
import '../../application/playback_channel.dart';
import 'drive_dials.dart';
import 'drive_scene.dart';
import 'playback_lanes.dart';
import 'turn_panel.dart';

/// The compared lap, at the same moment of its own lap.
typedef DriveRival = ({DriveLap lap, double seconds, ApiLapCorner? corner});

/// The lap as it was driven: the road from behind the car, the dials, and the
/// few figures the chosen preset is about.
///
/// Both cars are shown where each was at this moment, so every figure here is
/// by time. The Graphs view compares by place.
class PlaybackDriveView extends StatelessWidget {
  const PlaybackDriveView({
    required this.lap,
    required this.seconds,
    required this.phases,
    required this.turns,
    required this.turn,
    required this.gapMs,
    required this.units,
    required this.presetId,
    required this.presets,
    required this.graphs,
    this.rival,
    super.key,
  });

  final DriveLap lap;
  final double seconds;
  final List<DrivePhase>? phases;
  final List<LapTurn> turns;
  final LapTurn? turn;

  /// To the compared lap.
  final double? gapMs;
  final DriveRival? rival;
  final UnitSystem units;

  /// Null while the driver's own graphs are up.
  final String? presetId;
  final Widget presets;

  /// The channels the preset plots, read out here.
  final List<PlaybackChannel> graphs;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DriveRival? rival = this.rival;
    final double atM = lap.metresAt(seconds);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _Moment(
                    seconds: seconds,
                    turn: turn,
                    gapMs: rival == null ? null : gapMs,
                    apart: rival == null
                        ? null
                        : Distance.fromMetres(
                            (rival.lap.metresAt(rival.seconds) /
                                        rival.lap.line.lengthM -
                                    atM / lap.line.lengthM) *
                                lap.line.lengthM,
                          ),
                    units: units,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Semantics(
                  label: strings.driveTrackMap,
                  child: CustomPaint(
                    size: const Size(104, 64),
                    painter: _TrackPainter(
                      line: lap.line,
                      car: lap.line.pointAt(atM),
                      other: rival?.lap.line.pointAt(
                        rival.lap.metresAt(rival.seconds),
                      ),
                      palette: context.palette,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Semantics(
              label: strings.driveSceneLabel,
              child: ColoredBox(
                color: context.palette.surface,
                child: CustomPaint(
                  painter: DriveScenePainter(
                    lap: lap,
                    atM: atM,
                    phases: phases,
                    turns: turns,
                    turnName: strings.turnNumber,
                    other: rival?.lap,
                    otherM: rival?.lap.metresAt(rival.seconds) ?? 0,
                    palette: context.palette,
                    labelStyle: context.typography.labelLarge!,
                    textScaler: MediaQuery.textScalerOf(context),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            // Smaller on a short phone, so the road keeps the larger share.
            height: (panel.maxHeight * 0.3).clamp(104, 166),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                0,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(child: _speedDial(strings)),
                  if (lap.loads != null)
                    Expanded(
                      child: GMeter(
                        lap: lap,
                        seconds: seconds,
                        fullG: _fullG(),
                        other: rival?.lap,
                        otherSeconds: rival?.seconds ?? 0,
                      ),
                    ),
                ],
              ),
            ),
          ),
          presets,
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final _Reading reading in _readings(strings))
                  Expanded(child: _Cell(reading: reading)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A round figure past the hardest either lap pulled, so the rings mean
  /// something.
  double _fullG() {
    double most = 0;
    for (final Offset g in <Offset>[...?lap.loads, ...?rival?.lap.loads]) {
      most = math.max(most, g.distance);
    }
    return math.max(1, (most * 4).ceil() / 4);
  }

  Widget _speedDial(AppStrings strings) {
    final DriveRival? rival = this.rival;
    final PlaybackChannel speed = PlaybackChannel.builtIns.firstWhere(
      (PlaybackChannel c) => c.id == PlaybackChannel.speedId,
    );
    final String? revs = _find(lap, PlaybackSignal.rpm)?.id;
    final String? otherRevs = rival == null
        ? null
        : _find(rival.lap, PlaybackSignal.rpm)?.id;
    double most(DriveLap? lap, String? id) => <double?>[
      ...?lap?.values[id],
    ].fold(0, (double top, double? v) => math.max(top, v ?? 0));

    final double full = math.max(
      1,
      math.max(
        most(lap, revs ?? speed.id),
        most(rival?.lap, revs == null ? speed.id : otherRevs),
      ),
    );
    final double? rpm = revs == null ? null : lap.valueAt(revs, seconds);
    final double? otherRpm = rival == null || otherRevs == null
        ? null
        : rival.lap.valueAt(otherRevs, rival.seconds);
    final double? mph = lap.valueAt(speed.id, seconds);
    final double? otherMph = rival?.lap.valueAt(speed.id, rival.seconds);
    String shown(double? v) =>
        v == null ? strings.gpsValueUnknown : playbackReading(speed, v, units);
    return SpeedDial(
      speed: shown(mph),
      unit: speed.unitFor(units),
      share: ((revs == null ? mph : rpm) ?? 0) / full,
      rpm: rpm,
      otherSpeed: rival == null ? null : shown(otherMph),
      otherShare: rival == null
          ? null
          : ((revs == null ? otherMph : otherRpm) ?? 0) / full,
      otherRpm: otherRpm,
    );
  }

  static PlaybackChannel? _find(DriveLap lap, PlaybackSignal signal) => lap
      .values
      .keys
      .map(
        (String id) =>
            PlaybackChannel.builtIns
                .where((PlaybackChannel c) => c.id == id)
                .firstOrNull ??
            PlaybackChannel.engine(id),
      )
      .where(signal.matches)
      .firstOrNull;

  /// The three figures the preset is about, less what this lap cannot say.
  List<_Reading> _readings(AppStrings strings) {
    final DriveRival? rival = this.rival;
    _Reading channel(PlaybackChannel c) {
      String shown(double? v) =>
          v == null ? strings.gpsValueUnknown : playbackReading(c, v, units);
      return (
        label: c.name,
        value: shown(lap.valueAt(c.id, seconds)),
        other: rival == null
            ? null
            : shown(rival.lap.valueAt(c.id, rival.seconds)),
        unit: c.unitFor(units),
      );
    }

    _Reading load(String label, double Function(Offset g) read) {
      String shown(Offset? g) =>
          g == null ? strings.gpsValueUnknown : read(g).toStringAsFixed(2);
      return (
        label: label,
        value: shown(lap.loadAt(seconds)),
        other: rival == null ? null : shown(rival.lap.loadAt(rival.seconds)),
        unit: strings.unitGShort,
      );
    }

    final PlaybackChannel? throttle = _find(lap, PlaybackSignal.throttle);
    final LapTurn? turn = this.turn;
    if (presetId == PlaybackPreset.turnsId && turn != null) {
      return <_Reading>[
        for (final (String label, double? Function(ApiLapCorner) read)
            in <(String, double? Function(ApiLapCorner))>[
              (
                strings.driveTurnEntry(turn.number),
                (ApiLapCorner c) => c.entrySpeedMph,
              ),
              (
                strings.driveTurnSlowest(turn.number),
                (ApiLapCorner c) => c.minSpeedMph,
              ),
              (
                strings.driveTurnExit(turn.number),
                (ApiLapCorner c) => c.exitSpeedMph,
              ),
            ])
          (
            label: label,
            value: _speed(strings, read(turn.corner)),
            other: rival == null
                ? null
                : _speed(
                    strings,
                    rival.corner == null ? null : read(rival.corner!),
                  ),
            unit: units == UnitSystem.metric
                ? strings.unitKphShort
                : strings.unitMphShort,
          ),
      ];
    }
    if (presetId == PlaybackPreset.drivingId ||
        presetId == PlaybackPreset.turnsId) {
      return <_Reading>[
        if (throttle != null) channel(throttle),
        if (lap.loads != null) ...<_Reading>[
          load(strings.driveBraking, (Offset g) => math.max(0, -g.dy)),
          load(strings.driveCornering, (Offset g) => g.dx.abs()),
        ],
      ];
    }
    return <_Reading>[
      for (final PlaybackChannel c in <PlaybackChannel>[
        // The dial above already says these two.
        if (presetId == PlaybackPreset.engineId) ...<PlaybackChannel>[
          ...graphs.where(
            (PlaybackChannel c) => !PlaybackSignal.rpm.matches(c),
          ),
          ?throttle,
        ] else
          ...graphs,
      ].take(PlaybackChannel.maxSelected))
        channel(c),
    ];
  }

  String _speed(AppStrings strings, double? mph) => switch (mph) {
    null => strings.gpsValueUnknown,
    final double v when units == UnitSystem.metric =>
      '${Speed.fromMph(v).wholeKph}',
    final double v => '${Speed.fromMph(v).wholeMph}',
  };
}

typedef _Reading = ({String label, String value, String? other, String unit});

class _Cell extends StatelessWidget {
  const _Cell({required this.reading});

  final _Reading reading;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            reading.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: DrivePair(
              value: reading.value,
              other: reading.other,
              unit: reading.unit,
              size: reading.other == null ? 20 : 18,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The time into the lap, and under it the turn, or how the two cars stand.
class _Moment extends StatelessWidget {
  const _Moment({
    required this.seconds,
    required this.turn,
    required this.gapMs,
    required this.apart,
    required this.units,
  });

  final double seconds;
  final LapTurn? turn;
  final double? gapMs;

  /// How far up the road the other car is.
  final Distance? apart;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? gapMs = this.gapMs;
    final Distance? apart = this.apart;
    final LapTurn? turn = this.turn;
    final (String, Color)? under = switch ((gapMs, apart)) {
      (final double gap, final Distance apart) => (
        _standing(strings, gap, apart),
        deltaInk(palette, gap),
      ),
      _ when turn != null => (
        strings.turnNumber(turn.number),
        palette.inkMuted,
      ),
      _ => null,
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            label: strings.lapPlaybackTime,
            child: Text(
              LapTime.fromMilliseconds((seconds * 1000).round()).shortLabel,
              style: AppTypography.numeric(
                size: 34,
                color: palette.ink,
              ).copyWith(height: 1.1),
            ),
          ),
          if (under case (final String text, final Color color))
            Text(
              text,
              style: context.typography.labelLarge?.copyWith(color: color),
            ),
        ],
      ),
    );
  }

  String _standing(AppStrings strings, double gapMs, Distance apart) {
    final bool imperial = units == UnitSystem.imperial;
    final int distance = (imperial ? apart.feet : apart.metres).abs().round();
    final String unit = imperial
        ? strings.unitFeetShort
        : strings.unitMetresShort;
    final String gap = LapTime.fromMilliseconds(
      gapMs.round(),
    ).deltaLabel(const LapTime.zero());
    // Read off the gap, so the words never argue with its sign when the two
    // cars are all but level.
    return gapMs >= 0
        ? strings.driveBehind(gap, distance, unit)
        : strings.driveAhead(gap, distance, unit);
  }
}

/// The whole track, small, with each car on it.
class _TrackPainter extends CustomPainter {
  const _TrackPainter({
    required this.line,
    required this.car,
    required this.other,
    required this.palette,
  });

  final DriveLine line;
  final Offset car;
  final Offset? other;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    // One point in ten is plenty at this size.
    final List<Offset> points = <Offset>[
      for (int i = 0; i < line.points.length; i += 10) line.points[i],
      line.points.last,
    ];
    Rect bounds = Rect.fromPoints(points.first, points.last);
    for (final Offset p in points) {
      bounds = bounds.expandToInclude(Rect.fromLTWH(p.dx, p.dy, 0, 0));
    }
    const double room = 8;
    final double scale = math.min(
      (size.width - room * 2) / math.max(1, bounds.width),
      (size.height - room * 2) / math.max(1, bounds.height),
    );
    Offset at(Offset p) =>
        (p - bounds.center) * scale + size.center(Offset.zero);
    canvas.drawPath(
      Path()..addPolygon(<Offset>[
        for (final Offset p in points) at(p),
      ], line.joins),
      Paint()
        ..color = palette.inkFaint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    void dot(Offset p, Color color, double r) => canvas
      ..drawCircle(at(p), r + 1.5, Paint()..color = palette.canvas)
      ..drawCircle(at(p), r, Paint()..color = color);
    if (other case final Offset other) dot(other, palette.compareLap, 4);
    dot(car, palette.accent, 5);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.car != car ||
      old.other != other ||
      old.line != line ||
      old.palette != palette;
}
