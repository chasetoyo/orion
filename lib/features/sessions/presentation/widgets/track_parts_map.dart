import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/driving_line.dart';
import '../../application/session_time_lost.dart';
import '../../application/session_turns.dart';

/// A piece of the track to pick out, in metres from the start line.
@immutable
class TrackPart {
  const TrackPart({
    required this.fromM,
    required this.toM,
    required this.atM,
    required this.label,
    this.detail,
    this.isLost = true,
  });

  /// The bend itself, without the straights either side, numbered.
  factory TrackPart.turn(DrivingLine line, TurnStretch turn) {
    final double reach = line.lengthM * _turnReach;
    return TrackPart(
      fromM: math.max(turn.startM, turn.apexM - reach),
      toM: math.min(turn.endM, turn.apexM + reach),
      atM: turn.apexM,
      label: '${turn.number}',
    );
  }

  static const double _turnReach = 0.027;

  final double fromM;
  final double toM;

  /// The place [label] is about.
  final double atM;

  final String label;

  /// A second line under [label]. Without one, the label is ringed.
  final String? detail;

  /// Red and thick. The rest are plain ink.
  final bool isLost;

  @override
  bool operator ==(Object other) =>
      other is TrackPart &&
      other.fromM == fromM &&
      other.toM == toM &&
      other.atM == atM &&
      other.label == label &&
      other.detail == detail &&
      other.isLost == isLost;

  @override
  int get hashCode => Object.hash(fromM, toM, atM, label, detail, isLost);
}

/// The outline of the track with some parts of it picked out and labelled.
/// Fills its parent.
class TrackPartsMap extends StatelessWidget {
  const TrackPartsMap({
    required this.line,
    required this.parts,
    required this.semanticLabel,
    super.key,
  });

  final DrivingLine line;
  final List<TrackPart> parts;
  final String semanticLabel;

  /// How tall a map [width] wide should be to show [line] at a good size:
  /// [least] for a track that is wide, up to [most] for one that is tall.
  static double heightFor(
    DrivingLine line,
    double width, {
    required double least,
    required double most,
  }) {
    final Size track = _flatBounds(line).size;
    if (track.isEmpty) return least;
    // Names go beside a tall track, and need this much of the width.
    final double drawn = width - 2 * _besideTrack;
    return (drawn * track.height / track.width +
            2 * _TrackPartsPainter._padding)
        .clamp(least, most);
  }

  static const double _besideTrack = 72;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: CustomPaint(
        size: Size.infinite,
        painter: _TrackPartsPainter(
          line: line,
          parts: parts,
          palette: context.palette,
          labelStyle: context.typography.labelSmall!.copyWith(
            fontSize: 13,
            letterSpacing: 0,
            height: 1.25,
          ),
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

class _TrackPartsPainter extends CustomPainter {
  const _TrackPartsPainter({
    required this.line,
    required this.parts,
    required this.palette,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final DrivingLine line;
  final List<TrackPart> parts;
  final AppPalette palette;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  /// Room round the track for its labels.
  static const double _padding = 30;
  static const double _edge = 12;
  static const double _ring = 13;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset Function(GeoPoint)? at = _fit(size);
    if (at == null) return;
    List<Offset> onScreen(List<GeoPoint> points) => <Offset>[
      for (final GeoPoint p in points) at(p),
    ];
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final List<Offset> track = onScreen(line.points);
    canvas.drawPath(
      Path()..addPolygon(track, line.closed),
      stroke(palette.dataRest, 5),
    );
    for (final TrackPart part in <TrackPart>[
      // Red goes over the ends of its neighbours.
      ...parts.where((TrackPart p) => !p.isLost),
      ...parts.where((TrackPart p) => p.isLost),
    ]) {
      canvas.drawPath(
        Path()..addPolygon(onScreen(line.slice(part.fromM, part.toM)), false),
        part.isLost ? stroke(palette.danger, 8) : stroke(palette.ink, 5),
      );
    }
    canvas
      ..drawCircle(track.first, 7, Paint()..color = palette.canvas)
      ..drawCircle(track.first, 5, Paint()..color = palette.ink);

    final List<Rect> taken = <Rect>[
      Rect.fromCircle(center: track.first, radius: 7),
    ];
    for (final TrackPart part in parts) {
      final TextPainter text = TextPainter(
        text: TextSpan(
          style: labelStyle.copyWith(
            color: part.detail == null ? palette.ink : palette.inkMuted,
            fontWeight: part.detail == null ? FontWeight.w700 : FontWeight.w400,
          ),
          text: part.label,
          children: <InlineSpan>[
            if (part.detail case final String detail)
              TextSpan(
                text: '\n$detail',
                style: TextStyle(
                  color: palette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        textAlign: TextAlign.center,
        textScaler: textScaler,
        textDirection: textDirection,
      )..layout();
      final Size box = part.detail == null
          ? const Size.square(_ring * 2)
          : text.size;
      final double reach = part.toM - part.fromM;
      final Rect spot = _spotFor(
        box,
        <Offset>[
          // A long part can be named anywhere along it.
          for (final double off
              in part.detail == null
                  ? const <double>[0]
                  : const <double>[0, -0.15, 0.15, -0.3, 0.3])
            at(
              line.slice(part.atM + off * reach, part.atM + off * reach).first,
            ),
        ],
        track,
        taken,
        size,
      );
      taken.add(spot);
      if (part.detail == null) {
        canvas
          ..drawCircle(spot.center, _ring, Paint()..color = palette.canvas)
          ..drawCircle(
            spot.center,
            _ring,
            stroke(part.isLost ? palette.danger : palette.ink, 2),
          );
      }
      text
        ..paint(canvas, spot.center - text.size.center(Offset.zero))
        ..dispose();
    }
  }

  /// Beside one of [places], wherever is clearest of the track and of other
  /// labels.
  static Rect _spotFor(
    Size box,
    List<Offset> places,
    List<Offset> track,
    List<Rect> taken,
    Size size,
  ) {
    final Rect bounds = Offset.zero & size;
    Rect? best;
    double most = double.negativeInfinity;
    for (final (int i, Offset place) in places.indexed) {
      for (int turn = 0; turn < 24; turn++) {
        final Offset way = Offset.fromDirection(turn * math.pi / 12);
        // As far out as it takes to clear the line that way.
        final double reach =
            (way.dx * box.width / 2).abs() + (way.dy * box.height / 2).abs();
        for (final double gap in const <double>[9, 15]) {
          final Rect spot = Rect.fromCenter(
            center: place + way * (reach + gap),
            width: box.width,
            height: box.height,
          );
          double room = double.infinity;
          for (int k = 0; k < track.length; k += 2) {
            room = math.min(room, _distance(spot, track[k]));
          }
          // With enough room, nearer reads better than farther, and the middle
          // of a part better than its ends.
          double score = math.min(room, 8) * 2 - gap / 10 - i;
          if (taken.any((Rect r) => r.overlaps(spot))) score -= 100;
          if (bounds.expandToInclude(spot) != bounds) score -= 200;
          if (score > most) {
            most = score;
            best = spot;
          }
        }
      }
    }
    return best!;
  }

  static double _distance(Rect r, Offset p) => Offset(
    math.max(0, math.max(r.left - p.dx, p.dx - r.right)),
    math.max(0, math.max(r.top - p.dy, p.dy - r.bottom)),
  ).distance;

  /// Fits the track to the box, north up.
  Offset Function(GeoPoint)? _fit(Size size) {
    final Rect track = _flatBounds(line);
    final double scale = math.min(
      (size.width - _padding * 2) / track.width,
      // Names go beside a tall track, so it needs less room over and under.
      (size.height - (track.height > track.width ? _edge : _padding) * 2) /
          track.height,
    );
    if (!scale.isFinite || scale <= 0) return null;
    return (GeoPoint p) =>
        size.center(Offset.zero) + (_flat(line, p) - track.center) * scale;
  }

  @override
  bool shouldRepaint(_TrackPartsPainter old) =>
      !identical(old.line, line) ||
      !listEquals(old.parts, parts) ||
      old.palette != palette ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}

/// North up, in units of a degree of latitude.
Offset _flat(DrivingLine line, GeoPoint p) => Offset(
  p.longitude * math.cos(line.points.first.latitude * math.pi / 180),
  -p.latitude,
);

Rect _flatBounds(DrivingLine line) {
  double left = double.infinity;
  double top = double.infinity;
  double right = double.negativeInfinity;
  double bottom = double.negativeInfinity;
  for (final GeoPoint p in line.points) {
    final Offset o = _flat(line, p);
    left = math.min(left, o.dx);
    right = math.max(right, o.dx);
    top = math.min(top, o.dy);
    bottom = math.max(bottom, o.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// What [sector] usually costs, in tenths of a second. As shown, so two that
/// read the same are marked the same.
int sectorTenths(SessionTimeLost lost, BestSector sector) =>
    (lost.usualLossMs(sector) / 100).round();

/// Every sector with what it usually costs, the biggest in red. Each sector of
/// [lost] must have a place on the track.
List<TrackPart> sectorParts(AppStrings strings, SessionTimeLost lost) {
  final int most = lost.sectors.fold(
    0,
    (int most, BestSector s) => math.max(most, sectorTenths(lost, s)),
  );
  return <TrackPart>[
    for (final BestSector s in lost.sectors)
      TrackPart(
        fromM: s.startM!,
        toM: s.endM!,
        atM: (s.startM! + s.endM!) / 2,
        label: strings.analysisSector(s.number),
        detail: strings.timeLostSeconds(
          (sectorTenths(lost, s) / 10).toStringAsFixed(1),
        ),
        isLost: most > 0 && sectorTenths(lost, s) == most,
      ),
  ];
}

/// The costliest [count] turns of [turns], to pick out on the map.
List<TrackPart> costliestTurnParts(SessionTurns turns, int count) =>
    <TrackPart>[
      for (final TurnLoss t in turns.costliest.take(count))
        TrackPart.turn(turns.line, t.stretch),
    ];
