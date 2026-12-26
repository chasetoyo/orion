import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/session_store.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/database/track_store.dart';
import 'saved_session_data.dart';
import 'sector_analysis.dart';

/// Which lap the analysis measures against, per session.
///
/// Absent means the theoretical best — the quickest pass through each sector,
/// whichever lap owned it. A stored value names one lap instead.
String analysisReferenceKey(String sessionId) =>
    'analysis.reference.$sessionId';

/// The chosen reference lap for a session, or null for the theoretical best.
final AutoDisposeProviderFamily<int?, String> analysisReferenceLapProvider =
    Provider.autoDispose.family<int?, String>((Ref ref, String sessionId) {
      final String? stored = ref
          .watch(keyValueStoreProvider)
          .getString(analysisReferenceKey(sessionId));
      if (stored == null) return null;
      return int.tryParse(stored);
    }, name: 'analysisReferenceLap');

@immutable
class SessionAnalysisState {
  const SessionAnalysisState({
    this.isLoading = false,
    this.hasRun = false,
    this.analysis,
    this.failure,
  });

  final bool isLoading;

  /// Finished without a failure, so an absent [analysis] means the session
  /// holds nothing to analyse.
  final bool hasRun;

  final SessionAnalysis? analysis;
  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionAnalysisState &&
          other.isLoading == isLoading &&
          other.hasRun == hasRun &&
          other.analysis == analysis &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(isLoading, hasRun, analysis, failure);
}

/// Runs the per-sector analysis for one session, on its saved telemetry.
class SessionAnalysisController
    extends AutoDisposeFamilyAsyncNotifier<SessionAnalysisState, String> {
  SessionStore get _sessions => ref.read(sessionStoreProvider);

  TrackStore get _tracks => ref.read(trackStoreProvider);

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  Future<SessionAnalysisState> build(String arg) async {
    return const SessionAnalysisState();
  }

  /// Chooses the reference lap; null restores the theoretical best.
  Future<void> setReferenceLap(int? lapNumber) async {
    if (lapNumber == null) {
      await _prefs.remove(analysisReferenceKey(arg));
    } else {
      await _prefs.setString(analysisReferenceKey(arg), '$lapNumber');
    }
    // The store mutates in place, so nothing tells the provider reading it to
    // look again — the trap already fixed in the OBD and playback work.
    ref.invalidate(analysisReferenceLapProvider(arg));
    await run();
  }

  /// Measures and scores. Overlapping calls are ignored.
  Future<void> run() async {
    if (state.valueOrNull?.isLoading ?? false) return;
    state = const AsyncValue<SessionAnalysisState>.data(
      SessionAnalysisState(isLoading: true),
    );

    try {
      final List<StoredSample> samples = await ref
          .read(savedSessionDataProvider)
          .watch(arg, telemetryPiece)
          .first;
      state = AsyncValue<SessionAnalysisState>.data(
        SessionAnalysisState(hasRun: true, analysis: await _analyse(samples)),
      );
    } on AppFailure catch (failure) {
      state = AsyncValue<SessionAnalysisState>.data(
        SessionAnalysisState(failure: failure),
      );
    }
  }

  Future<SessionAnalysis?> _analyse(List<StoredSample> samples) async {
    final Map<int, List<StoredSample>> byLap = <int, List<StoredSample>>{};
    for (final StoredSample sample in samples) {
      final int? lapNumber = sample.lapNumber;
      // Lap zero is the out-lap and a null lap belongs to no lap at all;
      // neither is a timed effort, so neither can be coached.
      if (lapNumber == null || lapNumber <= 0) continue;
      byLap.putIfAbsent(lapNumber, () => <StoredSample>[]).add(sample);
    }
    if (byLap.isEmpty) return null;

    final List<GeoSegment> splitLines = await _splitLines();

    final Map<int, List<SectorPass>> passesByLap = <int, List<SectorPass>>{};
    final List<int> lapNumbers = byLap.keys.toList()..sort();
    for (final int lapNumber in lapNumbers) {
      final List<SectorPass> passes = SectorAnalysis.measureLap(
        samples: byLap[lapNumber]!,
        splitLines: splitLines,
        lapNumber: lapNumber,
      );
      if (passes.isNotEmpty) passesByLap[lapNumber] = passes;
    }
    if (passesByLap.isEmpty) return null;

    final List<List<SectorPass>> allLaps = passesByLap.values.toList();

    // The subject is the quickest lap: coaching a slow lap against a fast one
    // mostly says "drive faster", while a driver's best lap against what they
    // have already proven possible names something they can actually take.
    final int subjectLap = _quickestLap(passesByLap);
    final int? chosen = ref.read(analysisReferenceLapProvider(arg));
    final List<SectorPass>? reference = chosen == null
        ? SectorAnalysis.bestPassPerSector(allLaps)
        : passesByLap[chosen];
    if (reference == null) return null;

    return SessionAnalysis(
      sectors: SectorAnalysis.score(
        lap: passesByLap[subjectLap]!,
        reference: reference,
        allLaps: allLaps,
      ),
      lapNumber: subjectLap,
      referenceLapNumber: chosen,
      isDerivedSectors: splitLines.isEmpty,
      lapNumbers: passesByLap.keys.toList()..sort(),
    );
  }

  static int _quickestLap(Map<int, List<SectorPass>> passesByLap) {
    int? best;
    int bestMs = 0;
    for (final MapEntry<int, List<SectorPass>> entry in passesByLap.entries) {
      final int total = entry.value.fold(
        0,
        (int sum, SectorPass pass) => sum + pass.duration.milliseconds,
      );
      if (best == null || total < bestMs) {
        best = entry.key;
        bestMs = total;
      }
    }
    return best!;
  }

  /// The layout's split lines, or empty when the track has none recorded.
  ///
  /// Empty is not a failure: `LapAnalysis.sectorTimesFor` then divides the lap
  /// into equal thirds, and the screen says so rather than calling a third of
  /// a lap a timing sector.
  Future<List<GeoSegment>> _splitLines() async {
    final StoredSession? session = await _sessions.sessionById(arg);
    final String? configId = session?.trackConfigId;
    if (configId == null) return const <GeoSegment>[];

    for (final StoredTrack track in await _tracks.allTracks()) {
      for (final StoredTrackConfig config in track.configs) {
        if (config.id == configId) {
          return TrackGeometry.parseSegments(config.splitLines);
        }
      }
    }
    return const <GeoSegment>[];
  }
}

final AutoDisposeAsyncNotifierProviderFamily<
  SessionAnalysisController,
  SessionAnalysisState,
  String
>
sessionAnalysisControllerProvider = AsyncNotifierProvider.autoDispose
    .family<SessionAnalysisController, SessionAnalysisState, String>(
      SessionAnalysisController.new,
      name: 'sessionAnalysisController',
    );
