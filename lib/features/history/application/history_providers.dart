import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/driver_history.dart';
import '../../../services/api/sessions_api.dart';
import '../../sessions/application/session_sync_controller.dart';

/// The driver's personal bests, newest first.
///
/// Names come joined in, so a row renders without four more requests — which
/// is what lets this be a straight list rather than a screen that resolves
/// itself as it scrolls.
///
/// Not cached locally. The shelf is small, it changes only when a session is
/// scored, and a second copy on disk would need its own invalidation story the
/// first time a lap was reclassified upstream.
final AutoDisposeFutureProvider<List<ApiPersonalBest>> personalBestsProvider =
    FutureProvider.autoDispose<List<ApiPersonalBest>>((Ref ref) async {
      // Refetched whenever a sync changed the sessions they are built from —
      // one deleted or re-scored on this device or another.
      ref.watch(sessionDataVersionProvider);
      final Result<List<ApiPersonalBest>> result = await ref
          .watch(sessionsApiProvider)
          .personalBests();
      return switch (result) {
        Ok<List<ApiPersonalBest>>(:final List<ApiPersonalBest> value) => value,
        Err<List<ApiPersonalBest>>(:final AppFailure failure) => throw failure,
      };
    }, name: 'personalBests');

/// Which slice of history to plot: one layout, optionally narrowed to one car.
///
/// [vehicleId] carries a meaningful null. **Omitting the parameter and sending
/// it empty are different queries server-side** — absent means every vehicle,
/// empty means the sessions recorded without one — so this is a nullable field
/// rather than a string that defaults to `''`, and the API layer never
/// substitutes one for the other.
typedef ProgressKey = ({String trackConfigId, String? vehicleId});

/// A driver's session-by-session pace at one layout.
final AutoDisposeFutureProviderFamily<ApiProgress, ProgressKey>
progressProvider = FutureProvider.autoDispose.family<ApiProgress, ProgressKey>((
  Ref ref,
  ProgressKey key,
) async {
  ref.watch(sessionDataVersionProvider);
  final Result<ApiProgress> result = await ref
      .watch(sessionsApiProvider)
      .progress(trackConfigId: key.trackConfigId, vehicleId: key.vehicleId);
  return switch (result) {
    Ok<ApiProgress>(:final ApiProgress value) => value,
    Err<ApiProgress>(:final AppFailure failure) => throw failure,
  };
}, name: 'progress');
