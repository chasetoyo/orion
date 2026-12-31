import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_button.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/drive_trace.dart';
import '../drive_replay_screen.dart';
import '../widgets/drive_route_mark.dart';
import 'stat_tiles.dart';
import 'summary_card.dart';
import 'summary_loading.dart';

/// A free drive under its route: how far, how fast along the way, the way in
/// to the replay, and the same figure tiles a track session ends with.
///
/// No score. With no laps there is nothing to grade.
class DriveSummary extends ConsumerWidget {
  const DriveSummary({required this.session, required this.summary, super.key});

  final StoredSession session;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionTrace> answer = ref.watch(
      driveRouteProvider(session.id),
    );
    final ApiSessionTrace? trace = answer.valueOrNull;
    final bool drawable =
        trace != null &&
        trace.channel == TraceChannel.speed &&
        trace.points.length >= 2;
    final double? lat = summary.maxLatG;
    final double? long = summary.maxLongG;

    // With no G beside it the tile is as wide as the page, and a route under
    // the figure would float in the middle of it.
    final bool alone = lat == null && long == null;
    final Widget? where = drawable || answer.isFirstLoad
        ? _TopSpeedRoute(points: drawable ? trace.points : null, aside: alone)
        : null;
    final Widget topSpeed = SpeedTile(
      label: strings.sessionSummaryTopSpeed,
      mph: summary.topSpeedMph,
      detail: alone ? null : where,
      aside: alone ? where : null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Distance(metres: summary.totalDistanceM),
        const SizedBox(height: AppSpacing.lg),
        if (drawable || answer.isFirstLoad) ...<Widget>[
          _SpeedCard(
            points: drawable ? trace.points : null,
            startedAt: session.startedAt,
          ),
          const SizedBox(height: StatTile.gap),
        ],
        RlButton(
          label: strings.freeDriveReplay,
          icon: Icons.play_arrow_rounded,
          onPressed: () =>
              Navigator.of(context).push(DriveReplayScreen.route(session.id)),
        ),
        const OverallHeading(),
        StatTileRow(
          first: StatTile(
            label: strings.freeDriveDuration,
            value: switch (summary.durationMs ?? _wallClockMs) {
              final int ms => _duration(ms, strings),
              null => null,
            },
          ),
          second: SpeedTile(
            label: strings.summaryAvgSpeed,
            mph: summary.avgSpeedMph,
          ),
        ),
        const SizedBox(height: StatTile.gap),
        if (alone)
          topSpeed
        else
          StatTileRow(
            first: topSpeed,
            second: MaxGTile(sessionId: session.id, summary: summary),
          ),
      ],
    );
  }

  /// End minus start, for a summary computed before the server sent a
  /// duration. `totalTimeMs` sums laps, so it is zero on a drive.
  int? get _wallClockMs {
    final DateTime? start = session.startedAt;
    final DateTime? end = session.endedAt;
    if (start == null || end == null || end.isBefore(start)) return null;
    return end.difference(start).inMilliseconds;
  }

  /// "1h 4m", or "29m". Seconds are noise on a drive.
  static String _duration(int ms, AppStrings strings) {
    final int minutes = (ms / Duration.millisecondsPerMinute).round();
    final int hours = minutes ~/ Duration.minutesPerHour;
    return hours == 0
        ? strings.profileMinutes(minutes)
        : strings.profileHoursMinutes(
            '$hours',
            minutes % Duration.minutesPerHour,
          );
  }
}

class _Distance extends ConsumerWidget {
  const _Distance({required this.metres});

  final double? metres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final Distance? distance = metres == null
        ? null
        : Distance.fromMetres(metres!);
    final double? value = switch (units) {
      UnitSystem.imperial => distance?.miles,
      UnitSystem.metric => distance?.kilometres,
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: value == null
                  ? '—'
                  : NumberFormat.decimalPatternDigits(
                      locale: strings.localeName,
                      decimalDigits: 1,
                    ).format(value),
              style: AppTypography.numericIn(
                context,
                size: 60,
                color: palette.ink,
                weight: FontWeight.w800,
              ).copyWith(height: 1.1, letterSpacing: -2.4),
            ),
            TextSpan(
              text:
                  '  ${switch (units) {
                    UnitSystem.imperial => strings.freeDriveMilesDriven,
                    UnitSystem.metric => strings.freeDriveKilometresDriven,
                  }}',
              style: context.typography.bodyLarge?.copyWith(
                fontSize: 17,
                color: palette.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The route again, small, with where the top speed was.
class _TopSpeedRoute extends StatelessWidget {
  const _TopSpeedRoute({required this.points, required this.aside});

  static const double _height = 64;
  static const double _asideWidth = 128;

  /// Beside the figure rather than under it.
  final bool aside;

  /// Null while the route loads.
  final List<ApiTracePoint>? points;

  @override
  Widget build(BuildContext context) {
    final List<ApiTracePoint>? points = this.points;
    return Padding(
      padding: EdgeInsets.only(top: aside ? 0 : AppSpacing.sm),
      child: Semantics(
        label: context.strings.summaryTopSpeedMapLabel,
        image: true,
        child: LoadingGraph(
          width: aside ? _asideWidth : double.infinity,
          height: _height,
          child: points == null ? null : _SmallRoute(points: points),
        ),
      ),
    );
  }
}

class _SmallRoute extends StatelessWidget {
  const _SmallRoute({required this.points});

  final List<ApiTracePoint> points;

  @override
  Widget build(BuildContext context) {
    int fastest = 0;
    for (int i = 1; i < points.length; i++) {
      if (points[i].value > points[fastest].value) fastest = i;
    }
    final List<double> elapsed = <double>[
      for (final ApiTracePoint p in points) p.elapsedS,
    ];
    return DriveRouteMark(
      positions: <GeoPoint>[for (final ApiTracePoint p in points) p.position],
      elapsedS: elapsed,
      maxGapS: dropoutGapS(elapsed),
      compact: true,
      padding: AppSpacing.sm,
      spotIndex: fastest,
    );
  }
}

class _SpeedCard extends ConsumerWidget {
  const _SpeedCard({required this.points, required this.startedAt});

  /// Null while the drive's trace loads.
  final List<ApiTracePoint>? points;
  final DateTime? startedAt;

  static const double _height = 118;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<ApiTracePoint>? points = this.points;
    return SummaryCard(
      title: strings.freeDriveSpeedIn(switch (ref.watch(unitsProvider)) {
        UnitSystem.imperial => strings.unitMphShort,
        UnitSystem.metric => strings.unitKphShort,
      }),
      child: LoadingGraph(
        height: MediaQuery.textScalerOf(context).scale(_height),
        child: points == null
            ? null
            : _SpeedChart(points: points, startedAt: startedAt),
      ),
    );
  }
}

class _SpeedChart extends ConsumerWidget {
  const _SpeedChart({required this.points, required this.startedAt});

  final List<ApiTracePoint> points;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final DateTime? start = startedAt?.toLocal();
    final bool use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final double span = points.last.elapsedS - points.first.elapsedS;
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final List<double> elapsed = <double>[
      for (final ApiTracePoint p in points) p.elapsedS - points.first.elapsedS,
    ];

    return Semantics(
      label: strings.freeDriveSpeedChartLabel,
      image: true,
      child: CustomPaint(
        painter: DriveSpeedPainter(
          elapsedS: elapsed,
          speeds: <double>[
            for (final ApiTracePoint p in points)
              switch (units) {
                UnitSystem.imperial => p.value,
                UnitSystem.metric => Speed.fromMph(p.value).kph,
              },
          ],
          maxGapS: dropoutGapS(elapsed),
          clock: <String>[
            if (start != null)
              for (final double share in <double>[0, 0.5, 1])
                DateFormatting.clockTime(
                  start.add(
                    Duration(milliseconds: (span * share * 1000).round()),
                  ),
                  strings.localeName,
                  use24Hour: use24Hour,
                ),
          ],
          palette: context.palette,
          style: AppTypography.numericIn(
            context,
            size: 12,
            color: context.palette.inkMuted,
            weight: FontWeight.w400,
          ).copyWith(letterSpacing: 0),
          scaler: scaler,
          direction: Directionality.of(context),
        ),
      ),
    );
  }
}

/// Speed against time, filled, broken where the GPS dropped out.
class DriveSpeedPainter extends CustomPainter {
  const DriveSpeedPainter({
    required this.elapsedS,
    required this.speeds,
    required this.maxGapS,
    required this.clock,
    required this.palette,
    required this.style,
    required this.scaler,
    required this.direction,
  });

  /// Seconds from the first point, ascending.
  final List<double> elapsedS;
  final List<double> speeds;
  final double maxGapS;

  /// The start, the middle and the end, or empty when the start is unknown.
  final List<String> clock;
  final AppPalette palette;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final double top = speeds.reduce(math.max);
    // Three lines at 0, 30, 60: two steps of ten that cover the top speed.
    final int step = math.max(10, (top / 2 / 10).floor() * 10);
    final double ceiling = math.max(top, step * 2) * 1.04;
    final double total = math.max(elapsedS.last, 1e-6);

    TextPainter text(String value) => TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout();

    final List<TextPainter> scale = <TextPainter>[
      for (int i = 0; i < 3; i++) text('${step * i}'),
    ];
    final double left = scale.last.width + AppSpacing.md;
    final double foot =
        size.height - (clock.isEmpty ? 0 : scale.first.height + AppSpacing.sm);
    double x(int i) => left + elapsedS[i] / total * (size.width - left);
    double y(double speed) => foot - speed / ceiling * foot;

    final Paint rule = Paint()
      ..color = palette.hairline
      ..strokeWidth = 1;
    for (int i = 0; i < scale.length; i++) {
      final double at = y(step * i.toDouble());
      canvas.drawLine(Offset(left, at), Offset(size.width, at), rule);
      scale[i].paint(canvas, Offset(0, at - scale[i].height / 2));
    }

    final Path line = Path();
    final Path area = Path();
    int from = 0;
    for (int i = 0; i < speeds.length; i++) {
      final bool starts = i == 0 || elapsedS[i] - elapsedS[i - 1] > maxGapS;
      final Offset at = Offset(x(i), y(speeds[i]));
      if (starts) {
        from = i;
        line.moveTo(at.dx, at.dy);
        area
          ..moveTo(at.dx, foot)
          ..lineTo(at.dx, at.dy);
      } else {
        line.lineTo(at.dx, at.dy);
        area.lineTo(at.dx, at.dy);
      }
      final bool ends =
          i == speeds.length - 1 || elapsedS[i + 1] - elapsedS[i] > maxGapS;
      if (ends) {
        area
          ..lineTo(at.dx, foot)
          ..lineTo(x(from), foot)
          ..close();
      }
    }
    canvas
      ..drawPath(area, Paint()..color = palette.accent.withValues(alpha: 0.2))
      ..drawPath(
        line,
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );

    for (int i = 0; i < clock.length; i++) {
      final TextPainter label = text(clock[i]);
      final double share = i / (clock.length - 1);
      label.paint(
        canvas,
        Offset(
          left + (size.width - left - label.width) * share,
          size.height - label.height,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(DriveSpeedPainter old) =>
      !listEquals(old.elapsedS, elapsedS) ||
      !listEquals(old.speeds, speeds) ||
      !listEquals(old.clock, clock) ||
      old.maxGapS != maxGapS ||
      old.palette != palette ||
      old.style != style ||
      old.scaler != scaler;
}
