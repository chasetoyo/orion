import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/driver_history.dart';
import '../../../services/api/sessions_api.dart';
import '../../sessions/application/session_sync_controller.dart';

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
