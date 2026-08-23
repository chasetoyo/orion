import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/lap_time.dart';
import '../../../services/database/stored_session.dart';
import '../../sessions/application/sessions_providers.dart';

/// The quickest lap ever recorded on one track configuration, or null if this
/// is the driver's first time out on it.
///
/// Keyed by configuration rather than by track, for the same reason
/// `sessionsForTrackProvider` matches that way: a club layout and the full
/// course are different circuits wearing one name, and a personal best from
/// one says nothing about the other.
///
/// Read from the local catalog, so it survives a paddock with no signal — a
/// number the driver wants precisely where the connection isn't.
final AutoDisposeProviderFamily<LapTime?, String> personalBestLapProvider =
    Provider.autoDispose.family<LapTime?, String>((Ref ref, String configId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];

      int? best;
      for (final StoredSession session in sessions) {
        if (session.trackConfigId != configId) continue;
        final int? lap = session.summary?.bestLapMs;
        if (lap == null) continue;
        if (best == null || lap < best) best = lap;
      }
      return best == null ? null : LapTime.fromMilliseconds(best);
    }, name: 'personalBestLap');
