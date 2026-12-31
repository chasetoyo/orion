import 'dart:math' as math;

import 'package:intl/intl.dart' show NumberFormat;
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
import 'drive_scene.dart';
import 'lap_shape_view.dart';
import 'playback_lanes.dart';
import 'race_dash.dart';
import 'turn_panel.dart';

/// The compared lap, at the same moment of its own lap.
typedef DriveRival = ({DriveLap lap, double seconds, ApiLapCorner? corner});

/// What stands over the road in place of a lap time: the time of day, say, and
/// how far the drive has come.
typedef DriveMoment = ({String time, String detail, String semanticLabel});

/// The lap as it was driven: the road from behind the car, the dash, and the
/// few figures the chosen preset is about.
///
/// Both cars are shown where each was at this moment, so every figure here is
/// by time. Their two colours are kept for the cars and their dots on the map.
/// The Graphs view compares by place.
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
    this.moment,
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

  /// Null shows the time into the lap, and the turn or the gap.
  final DriveMoment? moment;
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
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints road) {
                final double dash = RaceDash.heightIn(
                  road.maxHeight,
                  revs: _revsOf(lap) != null,
                );
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Semantics(
                      label: strings.driveSceneLabel,
                      child: ColoredBox(
                        color: context.palette.surface,
                        child: CustomPaint(
                          painter: DriveScenePainter(
                            lap: lap,
                            atM: atM,
                            coveredAbove:
                                _TrackMap.size.height + AppSpacing.sm * 2,
                            coveredBelow: dash + AppSpacing.sm * 2,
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
                    Positioned(
                      left: AppSpacing.gutter,
                      right: AppSpacing.gutter,
                      top: AppSpacing.sm,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            // No taller than the map, so it stays in the sky.
                            child: SizedBox(
                              height: _TrackMap.size.height,
                              child: switch (moment) {
                                final DriveMoment moment => _Moment(
                                  label: moment.semanticLabel,
                                  time: moment.time,
                                  under: (
                                    moment.detail,
                                    context.palette.inkMuted,
                                  ),
                                ),
                                null => _Moment.ofLap(
                                  context,
                                  seconds: seconds,
                                  turn: turn,
                                  gapMs: rival == null ? null : gapMs,
                                ),
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          _TrackMap(
                            lap: lap,
                            atM: atM,
                            rival: rival,
                            inks: inks,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      // The road's own ground, so its lines stop short of the
                      // figures.
                      child: ColoredBox(
                        color: context.palette.surface,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.gutter,
                            vertical: AppSpacing.sm,
                          ),
                          child: SizedBox(height: dash, child: _dash(strings)),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          presets,
          ConstrainedBox(
            // Names in very large type scroll, rather than push out the road.
            constraints: BoxConstraints(maxHeight: panel.maxHeight * 0.26),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
                vertical: AppSpacing.sm,
              ),
              child: graphs.isEmpty
                  ? Text(
                      strings.playbackGraphsPickEmpty,
                      style: context.typography.bodySmall,
                    )
                  : DriveReadings(
                      readings: <DriveReading>[
                        for (final PlaybackChannel graph in graphs)
                          _readingOf(strings, graph),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dash(AppStrings strings) {
    final DriveRival? rival = this.rival;
    final PlaybackChannel speed = PlaybackChannel.builtIns.firstWhere(
      (PlaybackChannel c) => c.id == PlaybackChannel.speedId,
    );
    final String? revs = _revsOf(lap);
    final String? otherRevs = rival == null ? null : _revsOf(rival.lap);
    final NumberFormat whole = NumberFormat.decimalPattern(strings.localeName);
    String shown(double? v, String Function(double v) format) =>
        v == null ? strings.gpsValueUnknown : format(v);
    String speedOf(double v) => playbackReading(speed, v, units);
    String revsOf(double v) => whole.format(v.round());

    final double? rivalRevs = rival == null || otherRevs == null
        ? null
        : rival.lap.valueAt(otherRevs, rival.seconds);
    return RaceDash(
      speed: (
        value: shown(lap.valueAt(speed.id, seconds), speedOf),
        other: rival == null
            ? null
            : shown(rival.lap.valueAt(speed.id, rival.seconds), speedOf),
        unit: speed.unitFor(units),
        widest: speedOf(lap.peakOf(speed.id)),
      ),
      revs: revs == null
          ? null
          : (
              reading: (
                value: shown(lap.valueAt(revs, seconds), revsOf),
                other: rival == null ? null : shown(rivalRevs, revsOf),
                unit: strings.unitRpmShort,
                widest: revsOf(lap.peakOf(revs)),
              ),
              bars: RevBars(
                at: lap.valueAt(revs, seconds) ?? 0,
                other: rivalRevs,
                top: math.max(
                  lap.peakOf(revs),
                  rival == null || otherRevs == null
                      ? 0
                      : rival.lap.peakOf(otherRevs),
                ),
              ),
            ),
      load: lap.loads == null
          ? null
          : GMeter(
              lap: lap,
              seconds: seconds,
              other: rival?.lap.loadAt(rival.seconds),
              // A round figure past the hardest either car pulled, so the rings
              // mean something and neither dot leaves them.
              fullG: math.max(
                1,
                (math.max(lap.peakG, rival?.lap.peakG ?? 0) * 4).ceil() / 4,
              ),
            ),
    );
  }

  static String? _revsOf(DriveLap lap) => lap.values.keys
      .where(
        (String id) => PlaybackSignal.ofEngineChannel(id) == PlaybackSignal.rpm,
      )
      .firstOrNull;

  /// The same graphs the preset plots, whether or not the dash has the figure
  /// too, so what is under a tab never depends on what the car recorded.
  DriveReading _readingOf(AppStrings strings, PlaybackChannel graph) {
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

typedef DriveReading = ({
  String label,
  String value,
  String? other,
  String unit,
});

/// The figures under a preset, side by side.
///
/// A name is never cut off: an imported file calls its channels whatever it
/// likes, and the end is often the part that tells two apart. Names get two
/// lines, and when one needs more they all move to rows of their own.
class DriveReadings extends StatelessWidget {
  const DriveReadings({required this.readings, super.key});

  final List<DriveReading> readings;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = context.typography.bodySmall?.copyWith(
      color: context.palette.inkMuted,
      height: 1.2,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double column =
            (box.maxWidth - AppSpacing.md * (readings.length - 1)) /
            readings.length;
        return readings.every(
              (DriveReading r) => _fits(context, r.label, style, column),
            )
            ? Row(
                // So that the figures line up under names of one line and two.
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: AppSpacing.md,
                children: <Widget>[
                  for (final DriveReading reading in readings)
                    Expanded(
                      child: _Column(reading: reading, style: style),
                    ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: <Widget>[
                  for (final DriveReading reading in readings)
                    _Row(reading: reading, style: style),
                ],
              );
      },
    );
  }

  static bool _fits(
    BuildContext context,
    String name,
    TextStyle? style,
    double width,
  ) {
    final TextPainter text = TextPainter(
      text: TextSpan(
        text: name,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: width);
    // One long word would be broken in the middle rather than run over.
    final bool fits =
        !text.didExceedMaxLines && text.minIntrinsicWidth <= width;
    text.dispose();
    return fits;
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.reading, required this.style});

  final DriveReading reading;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(reading.label, style: style),
        const SizedBox(height: AppSpacing.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: _Value(reading: reading),
        ),
        if (reading.other case final String other)
          _Versus(other: other, style: style),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.reading, required this.style});

  final DriveReading reading;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: <Widget>[
        Expanded(child: Text(reading.label, style: style)),
        const SizedBox(width: AppSpacing.lg),
        _Value(reading: reading),
        if (reading.other case final String other) ...<Widget>[
          const SizedBox(width: AppSpacing.sm),
          _Versus(other: other, style: style),
        ],
      ],
    ),
  );
}

class _Value extends StatelessWidget {
  const _Value({required this.reading});

  final DriveReading reading;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: <InlineSpan>[
        TextSpan(text: reading.value),
        if (reading.unit.isNotEmpty)
          TextSpan(
            text: ' ${reading.unit}',
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
      ],
    ),
    maxLines: 1,
    style: AppTypography.numeric(size: 20, color: context.palette.ink),
  );
}

/// The compared lap's figure, small and quiet: the cars carry the colours.
class _Versus extends StatelessWidget {
  const _Versus({required this.other, required this.style});

  final String other;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    context.strings.driveVersus(other),
    maxLines: 1,
    style: style?.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: AppTypography.numeric(
        size: 13,
        color: context.palette.inkMuted,
      ).fontFeatures,
    ),
  );
}

/// The time into the lap, and under it the turn, or how the two cars stand.
class _Moment extends StatelessWidget {
  const _Moment({required this.label, required this.time, required this.under});

  factory _Moment.ofLap(
    BuildContext context, {
    required double seconds,
    required LapTurn? turn,
    required double? gapMs,
  }) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return _Moment(
      label: strings.lapPlaybackTime,
      time: LapTime.fromMilliseconds((seconds * 1000).round()).shortLabel,
      under: switch (gapMs) {
        final double gap => (_standing(strings, gap), deltaInk(palette, gap)),
        _ when turn != null => (
          strings.turnNumber(turn.number),
          palette.inkMuted,
        ),
        _ => null,
      },
    );
  }

  /// What [time] is, for a screen reader.
  final String label;
  final String time;
  final (String, Color)? under;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          label: label,
          child: Text(
            time,
            style: AppTypography.numeric(
              size: 34,
              color: context.palette.ink,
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

  static String _standing(AppStrings strings, double gapMs) {
    final String gap = (gapMs.abs() / 1000).toStringAsFixed(2);
    return gapMs >= 0 ? strings.driveBehind(gap) : strings.driveAhead(gap);
  }
}

/// Where on the track each car is.
class _TrackMap extends StatelessWidget {
  const _TrackMap({
    required this.lap,
    required this.atM,
    required this.rival,
    required this.inks,
  });

  static const Size size = Size(104, 64);

  final DriveLap lap;
  final double atM;
  final DriveRival? rival;
  final List<LapInk> inks;

  @override
  Widget build(BuildContext context) {
    final DriveRival? rival = this.rival;
    return Semantics(
      label: context.strings.driveTrackMap,
      // Only the cars move from frame to frame.
      child: CustomPaint(
        foregroundPainter: _CarsPainter(
          line: lap.line,
          car: lap.line.pointAt(atM),
          other: rival?.lap.line.pointAt(rival.lap.metresAt(rival.seconds)),
          palette: context.palette,
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: _TrackPainter(
              line: lap.line,
              // Plain when comparing, so the two cars are what stands out.
              inks: rival == null ? inks : const <LapInk>[],
              plain: context.palette.inkFaint,
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays [line] out in the middle of [size].
Offset Function(Offset) _fitLine(DriveLine line, Size size) {
  Rect bounds = Rect.fromPoints(line.points.first, line.points.last);
  for (int i = 0; i < line.points.length; i += _TrackPainter._stepOf(line)) {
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
  const _TrackPainter({
    required this.line,
    required this.inks,
    required this.plain,
  });

  /// One point in this many is plenty at this size, however long the drive.
  static int _stepOf(DriveLine line) => math.max(10, line.points.length ~/ 600);

  final DriveLine line;

  /// Evenly spaced along the lap. Empty draws it all in [plain].
  final List<LapInk> inks;
  final Color plain;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset Function(Offset) at = _fitLine(line, size);
    final int last = line.points.length - 1;
    Color inkAt(int i) => inks.isEmpty
        ? plain
        : inks[(i / last * (inks.length - 1)).round()].color;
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
    final int step = _stepOf(line);
    for (int i = step; i < last + step; i += step) {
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
      old.line != line || old.plain != plain || !identical(old.inks, inks);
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
      ..drawCircle(at(p), r + 1.5, Paint()..color = palette.surface)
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
