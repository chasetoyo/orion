import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/geo_bounds.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../services/maps/map_providers.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_scrubber.dart';
import '../../application/lap_analysis.dart';
import '../../application/playback_view_controller.dart';
import '../../application/sector_analysis.dart';
import 'playback_controls.dart';

/// The analysed lap on a map to pan and pinch, marked where it lost time and
/// where it gained, and played back with the same controls as a lap's replay.
///
/// The numbers are the sectors on the cards below; tapping one opens its card.
/// Fills the height it is given.
class SectorLossMap extends ConsumerStatefulWidget {
  const SectorLossMap({
    required this.sectors,
    required this.samples,
    required this.onSectorTap,
    super.key,
  });

  /// In any order.
  final List<SectorVerdict> sectors;

  /// The whole lap, to play back.
  final List<StoredSample> samples;
  final ValueChanged<SectorVerdict> onSectorTap;

  @override
  ConsumerState<SectorLossMap> createState() => _SectorLossMapState();
}

class _SectorLossMapState extends ConsumerState<SectorLossMap>
    with SingleTickerProviderStateMixin {
  /// How far from a number a tap still counts as on it.
  static const double _reach = 32;

  late final AnimationController _controller;
  double _speed = playbackSpeeds.first;

  /// In track order.
  late List<SectorVerdict> _sectors;
  late List<GeoPoint> _line;
  late List<double> _elapsedS;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _derive();
  }

  @override
  void didUpdateWidget(SectorLossMap old) {
    super.didUpdateWidget(old);
    if (old.sectors != widget.sectors || old.samples != widget.samples) {
      _derive();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _derive() {
    _sectors = <SectorVerdict>[...widget.sectors]
      ..sort((SectorVerdict a, SectorVerdict b) => a.index.compareTo(b.index));
    _line = <GeoPoint>[
      for (final SectorVerdict sector in _sectors)
        for (final SectorPoint point in sector.trace) point.position,
    ];
    final double startS = widget.samples.first.elapsedS;
    _elapsedS = <double>[
      for (final StoredSample s in widget.samples) s.elapsedS - startS,
    ];
    setPlaybackRate(_controller, _realTime, _speed);
  }

  Duration get _realTime =>
      Duration(milliseconds: math.max(1, (_elapsedS.last * 1000).round()));

  void _togglePlayback() => setState(() {
    if (_controller.isAnimating) {
      _controller.stop();
    } else {
      _controller.forward(from: _controller.isCompleted ? 0 : null);
    }
  });

  /// [points] are [_line] on screen, then the car.
  List<_Stretch> _stretches(List<Offset> points) {
    int from = 0;
    return <_Stretch>[
      for (final SectorVerdict sector in _sectors)
        _Stretch(sector, points.sublist(from, from += sector.trace.length)),
    ];
  }

  void _onTap(Offset at, List<Offset> points) {
    final _Stretch nearest = _stretches(points).reduce(
      (_Stretch a, _Stretch b) =>
          (b.badge - at).distance < (a.badge - at).distance ? b : a,
    );
    if ((nearest.badge - at).distance <= _reach) {
      widget.onSectorTap(nearest.sector);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final GeoBounds? bounds = GeoBounds.fromPoints(_line);
    if (bounds == null) return const SizedBox.shrink();
    final bool onMap = ref.watch(playbackViewProvider).onMap;
    final bool overImagery =
        onMap && ref.watch(replayTileSourceProvider).isImagery;
    bool marked(bool Function(int deltaMs) test) => _sectors.any(
      (SectorVerdict s) => s.phases.any((PhaseVerdict p) => test(p.deltaMs)),
    );
    final bool lost = marked((int ms) => ms >= SectorVerdict.onPaceMs);
    final bool gained = marked((int ms) => ms <= -SectorVerdict.onPaceMs);

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) {
        final (int i, double t) = LapAnalysis.bracketFor(
          _elapsedS,
          _controller.value * _elapsedS.last,
        );
        final GeoPoint car = GeoPoint.lerp(
          widget.samples[i].position,
          widget.samples[i + 1].position,
          t,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Semantics(
                label: strings.analysisMapLabel,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadii.lg),
                    ),
                    border: Border.all(color: palette.hairline),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadii.lg),
                    ),
                    child: PlaybackGroundMap(
                      positions: <GeoPoint>[..._line, car],
                      bounds: bounds,
                      showTiles: onMap,
                      onTap: _onTap,
                      painterFor: (List<Offset> points) => _LossPainter(
                        stretches: _stretches(points),
                        car: points.last,
                        palette: palette,
                        casing: overImagery ? palette.surfaceRaised : null,
                        numberStyle: context.typography.labelMedium!.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        textDirection: Directionality.of(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.lg,
              children: <Widget>[
                if (lost)
                  _Legend(
                    color: palette.danger,
                    label: strings.analysisMapLost,
                  ),
                if (gained)
                  _Legend(
                    color: palette.success,
                    label: strings.analysisMapGained,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                RlIconButton(
                  icon: Icon(
                    _controller.isAnimating
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: palette.ink,
                  ),
                  semanticLabel: _controller.isAnimating
                      ? strings.lapPlaybackPause
                      : strings.lapPlaybackPlay,
                  onPressed: _togglePlayback,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: RlScrubber(
                    progress: _controller.value,
                    onScrubStart: _controller.stop,
                    onScrub: (double value) =>
                        setState(() => _controller.value = value),
                    onScrubEnd: () {
                      if (_controller.value < 1) _controller.forward();
                    },
                    semanticLabel: strings.lapPlaybackTimelineLabel,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                PlaybackSpeedChip(
                  speed: _speed,
                  onChanged: (double speed) => setState(() {
                    _speed = speed;
                    setPlaybackRate(_controller, _realTime, speed);
                  }),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// One sector and its line on screen.
class _Stretch {
  const _Stretch(this.sector, this.line);

  final SectorVerdict sector;
  final List<Offset> line;

  Offset get badge {
    final int middle = sector.trace.indexWhere(
      (SectorPoint p) => p.progress >= 0.5,
    );
    return line[math.max(middle, 0)];
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: AppSpacing.lg,
        height: 5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs)),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text(
        label,
        style: context.typography.bodySmall?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    ],
  );
}

class _LossPainter extends CustomPainter {
  const _LossPainter({
    required this.stretches,
    required this.car,
    required this.casing,
    required this.palette,
    required this.numberStyle,
    required this.textDirection,
  });

  final List<_Stretch> stretches;
  final Offset car;

  /// An edge under the line for satellite imagery. Null draws none.
  final Color? casing;
  final AppPalette palette;
  final TextStyle numberStyle;
  final TextDirection textDirection;

  static const double badgeRadius = 11;
  static const double _line = 3;

  /// Wide enough to see over tiles, and the same however much time it cost:
  /// the cards give the figures.
  static const double _marked = 5;
  static const double _carRadius = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final Path lap = Path();
    for (final (int i, _Stretch stretch) in stretches.indexed) {
      for (final (int j, Offset p) in stretch.line.indexed) {
        i == 0 && j == 0 ? lap.moveTo(p.dx, p.dy) : lap.lineTo(p.dx, p.dy);
      }
    }
    // Only closed laps are analysed, so the line always comes back round.
    lap.close();
    if (casing case final Color edge) {
      canvas.drawPath(lap, _stroke(edge, _marked + 2));
    }
    canvas.drawPath(lap, _stroke(palette.inkMuted, _line));

    for (final _Stretch stretch in stretches) {
      for (final PhaseVerdict phase in stretch.sector.phases) {
        if (phase.deltaMs.abs() < SectorVerdict.onPaceMs) continue;
        final bool lost = phase.deltaMs > 0;
        canvas.drawPath(
          _phasePath(stretch, phase.phase),
          _stroke(
            lost ? palette.danger : palette.success,
            // Told apart by width where the colours alone may not be.
            lost && palette.colorSafe ? _marked + 3 : _marked,
          ),
        );
      }
    }

    for (final _Stretch stretch in stretches) {
      final bool losing = stretch.sector.focus != null;
      canvas
        ..drawCircle(
          stretch.badge,
          badgeRadius + 2,
          Paint()..color = palette.canvas,
        )
        ..drawCircle(
          stretch.badge,
          badgeRadius,
          Paint()..color = losing ? palette.ink : palette.surfaceRaised,
        );
      final TextPainter number = TextPainter(
        text: TextSpan(
          text: '${stretch.sector.index + 1}',
          style: numberStyle.copyWith(
            color: losing ? palette.canvas : palette.inkMuted,
          ),
        ),
        textDirection: textDirection,
      )..layout();
      number
        ..paint(canvas, stretch.badge - number.size.center(Offset.zero))
        ..dispose();
    }

    canvas
      ..drawCircle(car, _carRadius, Paint()..color = palette.accent)
      ..drawCircle(car, _carRadius, _stroke(const Color(0xFFFFFFFF), 2));
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  static Path _phasePath(_Stretch stretch, SectorPhase phase) {
    final Path path = Path();
    bool started = false;
    for (final (int i, SectorPoint p) in stretch.sector.trace.indexed) {
      if (p.progress < phase.index / 3) continue;
      if (p.progress > (phase.index + 1) / 3) break;
      final Offset at = stretch.line[i];
      started ? path.lineTo(at.dx, at.dy) : path.moveTo(at.dx, at.dy);
      started = true;
    }
    return path;
  }

  @override
  bool shouldRepaint(_LossPainter old) =>
      old.stretches != stretches ||
      old.car != car ||
      old.casing != casing ||
      old.palette != palette;
}
