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
import 'lap_shape_view.dart';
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
    required this.presets,
    required this.graphs,
    required this.inks,
    this.nextTurns = const <LapTurn>[],
    this.rival,
    super.key,
  });

  final DriveLap lap;
  final double seconds;
  final List<DrivePhase>? phases;
  final List<LapTurn> turns;

  /// The turns of the lap that follows straight on, for the road ahead.
  final List<LapTurn> nextTurns;
  final LapTurn? turn;

  /// To the compared lap.
  final double? gapMs;
  final DriveRival? rival;
  final UnitSystem units;

  final Widget presets;

  /// The channels the preset plots, read out here.
  final List<PlaybackChannel> graphs;

  /// The small map's colours, evenly spaced along the lap.
  final List<LapInk> inks;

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
                  // Only the cars move from frame to frame.
                  child: CustomPaint(
                    foregroundPainter: _CarsPainter(
                      line: lap.line,
                      car: lap.line.pointAt(atM),
                      other: rival?.lap.line.pointAt(
                        rival.lap.metresAt(rival.seconds),
                      ),
                      palette: context.palette,
                    ),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: const Size(104, 64),
                        painter: _TrackPainter(line: lap.line, inks: inks),
                      ),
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
                    nextTurns: nextTurns,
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
            child: graphs.isEmpty
                ? Text(
                    strings.playbackGraphsPickEmpty,
                    style: context.typography.bodySmall,
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final PlaybackChannel graph in graphs)
                        Expanded(
                          child: _Cell(reading: _readingOf(strings, graph)),
                        ),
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
    final double most = math.max(lap.peakG, rival?.lap.peakG ?? 0);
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
    final double full = math.max(
      1,
      math.max(
        lap.peakOf(revs ?? speed.id),
        rival?.lap.peakOf(revs == null ? speed.id : otherRevs) ?? 0,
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

  /// The same graphs the preset plots, whether or not a dial has the figure
  /// too, so what is under a tab never depends on what the car recorded.
  _Reading _readingOf(AppStrings strings, PlaybackChannel graph) {
    final DriveRival? rival = this.rival;
    String shown(double? v) =>
        v == null ? strings.gpsValueUnknown : playbackReading(graph, v, units);
    return (
      label: graph.name,
      value: shown(lap.valueAt(graph.id, seconds)),
      other: rival == null
          ? null
          : shown(rival.lap.valueAt(graph.id, rival.seconds)),
      unit: graph.unitFor(units),
    );
  }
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

/// Lays [line] out in the middle of [size].
Offset Function(Offset) _fitLine(DriveLine line, Size size) {
  Rect bounds = Rect.fromPoints(line.points.first, line.points.last);
  for (int i = 0; i < line.points.length; i += _TrackPainter._step) {
    bounds = bounds.expandToInclude(line.points[i] & Size.zero);
  }
  const double room = 8;
  final double scale = math.min(
    (size.width - room * 2) / math.max(1, bounds.width),
    (size.height - room * 2) / math.max(1, bounds.height),
  );
  return (Offset p) => (p - bounds.center) * scale + size.center(Offset.zero);
}

/// The whole track, small.
class _TrackPainter extends CustomPainter {
  const _TrackPainter({required this.line, required this.inks});

  /// One point in this many is plenty at this size.
  static const int _step = 10;

  final DriveLine line;
  final List<LapInk> inks;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset Function(Offset) at = _fitLine(line, size);
    final int last = line.points.length - 1;
    Color inkAt(int i) => inks[(i / last * (inks.length - 1)).round()].color;
    void draw(List<Offset> points, Color color) => canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    List<Offset> stretch = <Offset>[at(line.points.first)];
    Color ink = inkAt(0);
    for (int i = _step; i < last + _step; i += _step) {
      final int k = math.min(i, last);
      stretch.add(at(line.points[k]));
      final Color next = inkAt(k);
      if (next == ink && k < last) continue;
      draw(stretch, ink);
      stretch = <Offset>[stretch.last];
      ink = next;
    }
    if (line.joins) {
      draw(<Offset>[at(line.points.last), at(line.points.first)], inkAt(last));
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.line != line || !identical(old.inks, inks);
}

/// Each car on [_TrackPainter]'s track.
class _CarsPainter extends CustomPainter {
  const _CarsPainter({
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
    final Offset Function(Offset) at = _fitLine(line, size);
    void dot(Offset p, Color color, double r) => canvas
      ..drawCircle(at(p), r + 1.5, Paint()..color = palette.canvas)
      ..drawCircle(at(p), r, Paint()..color = color);
    if (other case final Offset other) dot(other, palette.compareLap, 4);
    dot(car, palette.accent, 5);
  }

  @override
  bool shouldRepaint(_CarsPainter old) =>
      old.car != car ||
      old.other != other ||
      old.line != line ||
      old.palette != palette;
}
