import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/ghost_lap.dart';
import '../../application/sessions_providers.dart';

/// Picks the lap to race against, from this session or any other on the same
/// layout. Null when dismissed; a null `ghost` when turned off.
Future<({LapKey? ghost})?> showGhostLapSheet({
  required BuildContext context,
  required LapKey replayed,
  required LapKey? current,
}) => showRlSheet<({LapKey? ghost})>(
  context: context,
  builder: (_) => _GhostLapSheet(replayed: replayed, current: current),
);

class _GhostLapSheet extends ConsumerWidget {
  const _GhostLapSheet({required this.replayed, required this.current});

  final LapKey replayed;
  final LapKey? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<StoredSession> others = ref.watch(
      ghostSessionsProvider(replayed.sessionId),
    );
    final LapKey? current = this.current;

    void pick(LapKey? ghost) => Navigator.of(context).pop((ghost: ghost));

    Future<void> openSession(StoredSession session) async {
      final LapKey? lap = await showRlSheet<LapKey>(
        context: context,
        builder: (BuildContext sheetContext) => RlSheet(
          title: _dateOf(session, strings),
          children: <Widget>[
            _LapRows(
              sessionId: session.id,
              replayed: replayed,
              current: current,
              onPick: (LapKey lap) => Navigator.of(sheetContext).pop(lap),
            ),
          ],
        ),
      );
      if (lap != null && context.mounted) pick(lap);
    }

    return RlSheet(
      title: strings.ghostTitle,
      message: strings.ghostMessage,
      children: <Widget>[
        if (current != null)
          RlListRow(
            label: strings.ghostOff,
            showChevron: false,
            onTap: () => pick(null),
          ),
        RlSheetSection(
          label: strings.ghostThisSession,
          children: <Widget>[
            _LapRows(
              sessionId: replayed.sessionId,
              replayed: replayed,
              current: current,
              onPick: pick,
            ),
          ],
        ),
        if (others.isNotEmpty)
          RlSheetSection(
            label: strings.ghostOtherSessions,
            children: <Widget>[
              for (final StoredSession session in others)
                RlListRow(
                  label: _dateOf(session, strings),
                  // Two sessions on one track day differ only by the clock.
                  subtitle: switch (session.startedAt) {
                    final DateTime at => DateFormatting.clockTime(
                      at.toLocal(),
                      strings.localeName,
                      use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
                    ),
                    null => null,
                  },
                  value: session.summary?.bestLap?.label,
                  labelColor: current?.sessionId == session.id
                      ? context.palette.accent
                      : null,
                  onTap: () => openSession(session),
                ),
            ],
          ),
      ],
    );
  }
}

String _dateOf(StoredSession session, AppStrings strings) =>
    switch (session.startedAt) {
      final DateTime at => DateFormatting.sessionDate(
        at.toLocal(),
        strings.localeName,
      ),
      null => strings.sessionsUnknownTrack,
    };

/// A session's timed laps. Not its out or in lap, which no one races.
class _LapRows extends ConsumerWidget {
  const _LapRows({
    required this.sessionId,
    required this.replayed,
    required this.current,
    required this.onPick,
  });

  final String sessionId;
  final LapKey replayed;
  final LapKey? current;
  final ValueChanged<LapKey> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    Widget say(String text) => Text(
      text,
      style: context.typography.bodyMedium?.copyWith(
        color: context.palette.inkMuted,
      ),
    );

    return ref
        .watch(sessionLapsProvider(sessionId))
        .when(
          loading: () => const Center(child: RlActivityDots()),
          error: (_, _) => say(strings.ghostUnavailable),
          data: (List<StoredLap> laps) {
            final List<Widget> rows = <Widget>[
              for (final StoredLap lap in laps)
                if ((sessionId: sessionId, lapNumber: lap.lapNumber)
                    case final LapKey key
                    when lap.isClosed && !lap.isEdge && key != replayed)
                  RlListRow(
                    label: strings.sessionSummaryLapNumber(lap.lapNumber),
                    value: lap.duration?.label,
                    trailing: RlRadioMark(selected: key == current),
                    onTap: () => onPick(key),
                  ),
            ];
            return rows.isEmpty
                ? say(strings.ghostNoLaps)
                : Column(children: rows);
          },
        );
  }
}
