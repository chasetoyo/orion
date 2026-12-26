import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import 'score_facts.dart';
import 'sector_analysis.dart';
import 'sessions_providers.dart';

/// Which lap the analysis measures against, per session.
///
/// Null means the quickest pass through each sector, whichever lap owned it. A
/// stored value names one lap instead.
class AnalysisReferenceController
    extends AutoDisposeFamilyNotifier<int?, String> {
  String get _key => 'analysis.reference.$arg';

  @override
  int? build(String arg) =>
      int.tryParse(ref.watch(keyValueStoreProvider).getString(_key) ?? '');

  Future<void> choose(int? lapNumber) async {
    state = lapNumber;
    if (lapNumber == null) {
      await ref.read(keyValueStoreProvider).remove(_key);
    } else {
      await ref.read(keyValueStoreProvider).setString(_key, '$lapNumber');
    }
  }
}

final AutoDisposeNotifierProviderFamily<
  AnalysisReferenceController,
  int?,
  String
>
analysisReferenceProvider = NotifierProvider.autoDispose
    .family<AnalysisReferenceController, int?, String>(
      AnalysisReferenceController.new,
      name: 'analysisReference',
    );

/// The per-sector analysis of one session's quickest clean lap, or null when
/// there are not two clean laps with telemetry to compare.
///
/// The quickest lap, because coaching a slow lap against a fast one mostly
/// says "drive faster", while a driver's best against what they have already
/// proven possible names something they can take.
final AutoDisposeFutureProviderFamily<SessionAnalysis?, String>
sessionAnalysisProvider = FutureProvider.autoDispose
    .family<SessionAnalysis?, String>((Ref ref, String sessionId) async {
      final int? chosen = ref.watch(analysisReferenceProvider(sessionId));
      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(sessionId).future,
      );
      final List<StoredSample> samples = await ref.watch(
        sessionTelemetryProvider(sessionId).future,
      );
      final List<GeoSegment> splitLines = await _splitLines(ref, sessionId);

      // Clean, closed laps only. An unclosed in-lap covers part of the track,
      // so its short total would pass for the quickest lap of the day.
      final List<StoredLap> racing =
          <StoredLap>[...ScoreFacts.of(laps).racingLaps]..sort(
            (StoredLap a, StoredLap b) =>
                a.durationMs!.compareTo(b.durationMs!),
          );
      final Map<int, List<SectorPass>> passesByLap = <int, List<SectorPass>>{};
      for (final StoredLap lap in racing) {
        final List<SectorPass> passes = SectorAnalysis.measureLap(
          samples: <StoredSample>[
            for (final StoredSample sample in samples)
              if (sample.lapNumber == lap.lapNumber) sample,
          ],
          splitLines: splitLines,
          lapNumber: lap.lapNumber,
        );
        if (passes.isNotEmpty) passesByLap[lap.lapNumber] = passes;
      }
      // One lap is its own best everywhere, which says nothing.
      if (passesByLap.length < 2) return null;

      final int subject = passesByLap.keys.first;
      final List<SectorPass>? chosenPasses = chosen == subject
          ? null
          : passesByLap[chosen];

      return SessionAnalysis(
        sectors: SectorAnalysis.compare(
          lap: passesByLap[subject]!,
          reference:
              chosenPasses ??
              SectorAnalysis.bestPassPerSector(passesByLap.values.toList()),
        ),
        lapNumber: subject,
        referenceLapNumber: chosenPasses == null ? null : chosen,
        isDerivedSectors: splitLines.isEmpty,
        lapNumbers: passesByLap.keys.skip(1).toList()..sort(),
      );
    }, name: 'sessionAnalysis');

/// The layout's split lines, or empty when the track has none recorded, which
/// divides the lap into equal thirds instead.
Future<List<GeoSegment>> _splitLines(Ref ref, String sessionId) async {
  final StoredSession? session = await ref
      .read(sessionStoreProvider)
      .sessionById(sessionId);
  final String? configId = session?.trackConfigId;
  if (configId == null) return const <GeoSegment>[];

  for (final StoredTrack track
      in await ref.read(trackStoreProvider).allTracks()) {
    for (final StoredTrackConfig config in track.configs) {
      if (config.id == configId) {
        return TrackGeometry.parseSegments(config.splitLines);
      }
    }
  }
  return const <GeoSegment>[];
}
