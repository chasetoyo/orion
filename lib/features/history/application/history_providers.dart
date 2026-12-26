import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/api/models/driver_history.dart';
import '../../sessions/application/saved_session_data.dart';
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
final AutoDisposeStreamProviderFamily<ApiProgress, ProgressKey>
progressProvider = StreamProvider.autoDispose.family<ApiProgress, ProgressKey>((
  Ref ref,
  ProgressKey key,
) {
  ref.watch(sessionDataVersionProvider);
  return ref
      .watch(savedSessionDataProvider)
      .watch(key.trackConfigId, progressPiece(key.vehicleId));
}, name: 'progress');
