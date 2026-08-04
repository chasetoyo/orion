import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../sessions/application/sessions_providers.dart';
import 'tracks_providers.dart';

/// Every session recorded on one track, newest first.
///
/// Matched through the track's own configuration ids rather than a track id on
/// the session: [StoredSession] carries only `trackConfigId`, because that is
/// what a session is actually recorded against — the same circuit can hold a
/// full course and a club layout, and a lap time from one says nothing about
/// the other.
///
/// Reads from the local catalog, so this works at the track with no signal —
/// which is the one place a driver wants to see what they did here last time.
final AutoDisposeProviderFamily<List<StoredSession>, String>
sessionsForTrackProvider = Provider.autoDispose
    .family<List<StoredSession>, String>((Ref ref, String trackId) {
      final StoredTrack? track = ref
          .watch(trackByIdProvider(trackId))
          .valueOrNull;
      if (track == null) return const <StoredSession>[];

      final Set<String> configIds = <String>{
        for (final StoredTrackConfig config in track.configs) config.id,
      };
      if (configIds.isEmpty) return const <StoredSession>[];

      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];

      return <StoredSession>[
        for (final StoredSession session in sessions)
          if (session.trackConfigId != null &&
              configIds.contains(session.trackConfigId))
            session,
      ]..sort((StoredSession a, StoredSession b) {
        // Chronological, newest first. A session with no start time sorts last
        // rather than crashing the comparator — it is a row that arrived
        // half-formed, not a reason to lose the list.
        final DateTime? left = a.startedAt;
        final DateTime? right = b.startedAt;
        if (left == null && right == null) return 0;
        if (left == null) return 1;
        if (right == null) return -1;
        return right.compareTo(left);
      });
    }, name: 'sessionsForTrack');
