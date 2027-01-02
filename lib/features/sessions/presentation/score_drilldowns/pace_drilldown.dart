import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/driver_history.dart';
import '../../../../services/api/shared_session_id.dart';
import '../../../../services/database/stored_session.dart';
import '../../../history/application/history_providers.dart';
import '../../application/pace_days.dart';
import '../../application/score_notes.dart';
import '../widgets/graph_title.dart';
import '../widgets/score_readout.dart';
import '../widgets/time_chart.dart';
import 'drilldown_parts.dart';

/// The best lap of each day at this layout, then the sessions of the day that
/// is picked. On a first day, the best lap of each session instead.
class PaceDrilldown extends ConsumerWidget {
  const PaceDrilldown({
    required this.session,
    required this.summary,
    super.key,
  });

  final StoredSession session;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The history is this driver's own, and so no measure of someone else's.
    final String? configId = SharedSessionId.matches(session.id)
        ? null
        : session.trackConfigId;
    // Every vehicle: absent and empty are different queries, and this screen
    // has no car to narrow to.
    final ApiProgress? progress = configId == null
        ? null
        : ref
              .watch(
                progressProvider((trackConfigId: configId, vehicleId: null)),
              )
              .valueOrNull;
    final List<PaceDay> days = progress == null
        ? const <PaceDay>[]
        : paceDays(progress);
    return _Pace(
      // A new history is a new set of columns to pick from.
      key: ValueKey<(int, int)>((days.length, pacePoints(days).length)),
      days: days,
      sessionId: session.id,
      summary: summary,
    );
  }
}

class _Pace extends StatefulWidget {
  const _Pace({
    required this.days,
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final List<PaceDay> days;
  final String sessionId;
  final StoredSessionSummary summary;

  @override
  State<_Pace> createState() => _PaceState();
}

class _PaceState extends State<_Pace> {
  late int _selected = switch (_bySession ? _thisSession : _today) {
    < 0 => _points.length - 1,
    final int i => i,
  };

  List<PacePoint> get _points => pacePoints(widget.days);

  /// Whether the graph is of the only day's sessions.
  bool get _bySession => widget.days.length == 1;

  int get _thisSession => widget.days.single.sessions.indexWhere(
    (PaceSession s) => s.sessionId == widget.sessionId,
  );

  /// The day this session was driven on, or -1.
  int get _today => widget.days.indexWhere(
    (PaceDay day) =>
        day.sessions.any((PaceSession s) => s.sessionId == widget.sessionId),
  );

  @override
  Widget build(BuildContext context) {
    final List<PaceDay> days = widget.days;
    final AppStrings strings = context.strings;
    String name(PaceDay day) =>
        DateFormatting.dayMonth(day.date, strings.localeName);
    final List<PacePoint> points = _points;
    final String chartTitle = _bySession
        ? strings.scorePaceChartBySession
        : strings.scorePaceChart;
    final bool use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    String clock(DateTime at) =>
        DateFormatting.clockTime(at, strings.localeName, use24Hour: use24Hour);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // One time is a point, and it is already in the list below.
        if (points.length > 1) ...<Widget>[
          ScoreReadout(
            label: _bySession
                ? clock(points[_selected].at)
                : DateFormatting.sessionDate(
                    points[_selected].at,
                    strings.localeName,
                  ),
            value: _time(points[_selected].bestMs),
            aside: switch (points[_selected].deltaMs) {
              final int ms => ScoreNotes.signedSeconds(ms),
              null => null,
            },
            asideColor: deltaColor(context.palette, points[_selected].deltaMs),
          ),
          const SizedBox(height: AppSpacing.md),
          GraphTitle(chartTitle),
          TimeChart(
            height: 290,
            filled: true,
            semanticLabel: chartTitle,
            points: <TimeChartPoint>[
              for (final PacePoint p in points)
                (
                  ms: p.bestMs,
                  label: _bySession
                      ? clock(p.at)
                      : DateFormatting.dayMonth(p.at, strings.localeName),
                ),
            ],
            selected: _selected,
            onSelected: (int i) => setState(() => _selected = i),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        _Gains(summary: widget.summary, days: days, today: _today),
        if (days.isNotEmpty)
          if (days[_bySession ? 0 : _selected] case final PaceDay day)
            DrilldownSection(
              title: strings.scorePaceSessionsOn(name(day)),
              child: _Sessions(
                day: day,
                bestMs: days
                    .map((PaceDay d) => d.bestMs)
                    .reduce((int a, int b) => a < b ? a : b),
              ),
            ),
      ],
    );
  }
}

String _time(int ms) => LapTime.fromMilliseconds(ms).shortLabel;

/// Green for quicker, red for slower. A tie is neither.
Color deltaColor(AppPalette palette, int? ms) => switch (ms) {
  null || 0 => palette.inkMuted,
  < 0 => palette.success,
  _ => palette.danger,
};

/// This session's best lap against the one the score is measured from, and
/// against the first day here.
class _Gains extends StatelessWidget {
  const _Gains({
    required this.summary,
    required this.days,
    required this.today,
  });

  final StoredSessionSummary summary;
  final List<PaceDay> days;
  final int today;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final int? best = summary.bestLapMs;
    if (best == null) return const SizedBox.shrink();

    DrilldownStat stat(String label, int ms) => DrilldownStat(
      label: label,
      value: ScoreNotes.signedSeconds(ms),
      unit: strings.scoreSecondsUnit,
      color: deltaColor(context.palette, ms),
    );

    final List<Widget> stats = <Widget>[
      if (summary.paceReferenceMs case final int previous)
        stat(
          summary.paceReferenceSource?.isEstimated ?? false
              ? strings.scorePaceVsEstimate
              : strings.scorePaceVsPrevious,
          ScoreNotes.gapMs(best, previous),
        ),
      if (today > 0)
        stat(
          strings.scorePaceSince(_firstDay(strings)),
          ScoreNotes.gapMs(best, days.first.bestMs),
        ),
    ];
    return stats.isEmpty
        ? const SizedBox.shrink()
        : DrilldownGrid(children: stats);
  }

  /// "March", or "8 Mar" when both days are in the same month, or the year
  /// too when it was another one.
  String _firstDay(AppStrings strings) {
    final DateTime first = days.first.date;
    final DateTime now = days[today].date;
    if (first.year != now.year) {
      return DateFormatting.monthYear(first, strings.localeName);
    }
    return first.month == now.month
        ? DateFormatting.dayMonth(first, strings.localeName)
        : DateFormatting.monthFull(first, strings.localeName);
  }
}

/// A day's sessions, latest first, each against everything before it.
class _Sessions extends StatelessWidget {
  const _Sessions({required this.day, required this.bestMs});

  final PaceDay day;

  /// The best lap ever driven here, which is green wherever it appears.
  final int bestMs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final bool use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final List<PaceSession> sessions = day.sessions.reversed.toList();
    const EdgeInsets cell = EdgeInsets.symmetric(vertical: AppSpacing.lg);

    return DrilldownBox(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
          horizontalInside: BorderSide(color: palette.hairline),
        ),
        columnWidths: const <int, TableColumnWidth>{
          0: FlexColumnWidth(),
          1: IntrinsicColumnWidth(),
          2: IntrinsicColumnWidth(),
        },
        children: <TableRow>[
          for (final PaceSession s in sessions)
            TableRow(
              children: <Widget>[
                Padding(
                  padding: cell,
                  child: Text(
                    DateFormatting.clockTime(
                      s.startedAt,
                      strings.localeName,
                      use24Hour: use24Hour,
                    ),
                    style: context.typography.bodyLarge?.copyWith(
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  switch (s.deltaMs) {
                    final int ms => ScoreNotes.signedSeconds(ms),
                    null => '',
                  },
                  textAlign: TextAlign.end,
                  style: AppTypography.numeric(
                    size: 15,
                    color: deltaColor(palette, s.deltaMs),
                    weight: FontWeight.w600,
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.xl,
                  ),
                  child: Text(
                    _time(s.bestMs),
                    textAlign: TextAlign.end,
                    style: AppTypography.numeric(
                      size: 17,
                      color: s.bestMs == bestMs ? palette.success : palette.ink,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
