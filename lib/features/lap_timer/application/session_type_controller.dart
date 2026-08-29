import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_session.dart';
import 'selected_track_controller.dart';
import 'session_recorder.dart';

/// Which discipline the timer is set up for, remembered across restarts.
///
/// Persisted for the same reason as the selected track: someone doing a
/// weekend of hill climbs should not have to say so before every run, and the
/// choice is a statement about what they are doing rather than about this
/// launch of the app.
///
/// Stored by wire name, and read back through [SessionType.fromStored], so a
/// value written by a later build is a circuit session here rather than a
/// crash on open.
class SessionTypeController extends Notifier<SessionType> {
  static const String _storageKey = 'lapTimer.sessionType';

  @override
  SessionType build() => SessionType.fromStored(
    ref.watch(keyValueStoreProvider).getString(_storageKey),
  );

  Future<void> select(SessionType type) async {
    if (type == state) return;
    state = type;
    await ref.read(keyValueStoreProvider).setString(_storageKey, type.apiValue);
  }
}

final NotifierProvider<SessionTypeController, SessionType> sessionTypeProvider =
    NotifierProvider<SessionTypeController, SessionType>(
      SessionTypeController.new,
      name: 'sessionType',
    );

/// The setup an untimed session starts from.
///
/// Carries the selected layout when there is one, because a hill climb run at
/// a circuit Orion knows is still worth filing under it — Perseus keeps
/// `track_config_id` and `session_type` independent, so nothing about
/// attaching one implies laps will be timed. A driver with no track selected,
/// or one whose layout hasn't synced, simply sends none.
final Provider<LapTimerSetup?> untimedSetupProvider = Provider<LapTimerSetup?>((
  Ref ref,
) {
  final SessionType type = ref.watch(sessionTypeProvider);
  if (type.timesLaps) return null;

  return LapTimerSetup.untimed(
    sessionType: type,
    trackConfigId: ref.watch(selectedTrackConfigIdProvider),
  );
}, name: 'untimedSetup');
