import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/stored_session.dart';
import 'saved_session_data.dart';
import 'session_insights_providers.dart';
import 'sessions_providers.dart';

/// The explicit lap and reference to ask for when "against the session best"
/// would compare the session's best lap with itself, or null when it would not.
///
/// The server resolves an unnamed lap to the last clean one, and when that is
/// also the quickest it draws a flat line. The best lap is then measured
/// against the next quickest instead, which is the comparison a driver who
/// just set their best actually wants.
(int, int)? sessionBestSelfComparisonPair(
  List<StoredLap> laps, {
  int? lapNumber,
}) {
  final List<StoredLap> clean = <StoredLap>[
    for (final StoredLap lap in laps)
      if (lap.quality.isClean && lap.isClosed && !lap.isOutLap) lap,
  ];
  if (clean.length < 2) return null;
  final int examined =
      lapNumber ??
      clean
          .map((StoredLap lap) => lap.lapNumber)
          .reduce((int a, int b) => a > b ? a : b);
  final List<StoredLap> byTime = <StoredLap>[
    ...clean,
  ]..sort((StoredLap a, StoredLap b) => a.durationMs!.compareTo(b.durationMs!));
  if (byTime.first.lapNumber != examined) return null;
  return (examined, byTime[1].lapNumber);
}

/// One lap against the session's best, for playback's live gap.
///
/// One small request on a fixed distance grid. Null or an error whenever no
/// honest comparison exists (no racing line, a failed request, or a lap
/// measured against itself), and the screen then simply shows no gap.
final AutoDisposeStreamProviderFamily<ApiSessionDelta?, LapKey>
lapGapDeltaProvider = StreamProvider.autoDispose
    .family<ApiSessionDelta?, LapKey>((Ref ref, LapKey key) async* {
      holdSaved(ref, <ProviderListenable<Object?>>[
        sessionLapsProvider(key.sessionId),
      ]);
      final bool? hasRacingLine = await ref.watch(
        sessionHasRacingLineProvider(key.sessionId).future,
      );
      if (hasRacingLine == false) {
        yield null;
        return;
      }

      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(key.sessionId).future,
      );
      final (int, int)? pair = sessionBestSelfComparisonPair(
        laps,
        lapNumber: key.lapNumber,
      );
      yield* watchSaved(
        ref,
        key.sessionId,
        deltaPiece(lap: key.lapNumber, referenceLap: pair?.$2),
      ).map(
        (ApiSessionDelta delta) =>
            delta.deltaMs.isEmpty ||
                (delta.reference.sessionId ==
                        SharedSessionId.remote(key.sessionId) &&
                    delta.reference.lapNumber == key.lapNumber)
            ? null
            : delta,
      );
    }, name: 'lapGapDelta');
