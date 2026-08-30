import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_session.dart';
import 'session_recorder.dart';

/// Which discipline the timer is set up for, remembered across restarts.
///
/// Persisted for the same reason as the selected track: it is a statement
/// about what the driver does with the app, not about this launch of it.
/// Someone who only ever free drives should say so once.
///
/// Stored by wire name, and read back through [SessionType.fromStored], so a
/// value written by a later build is a circuit session here rather than a
/// crash on open.
class SessionTypeController extends Notifier<SessionType> {
  static const String _storageKey = 'lapTimer.sessionType';

  @override
  SessionType build() {
    final SessionType stored = SessionType.fromStored(
      ref.watch(keyValueStoreProvider).getString(_storageKey),
    );
    // A discipline this build no longer offers — written by a later one, or
    // one that offered more — must not leave the chooser with nothing marked
    // and no way to get back. It reads as the nearest thing it is: untimed
    // disciplines fall to free drive, anything else to circuit.
    if (SessionType.selectable.contains(stored)) return stored;
    return stored.timesLaps ? SessionType.circuit : SessionType.freeDrive;
  }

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
/// **No track, deliberately.** Perseus keeps `track_config_id` and
/// `session_type` independent and would happily take both, but a free drive is
/// a drive that is not at a circuit — attaching whichever layout the lap timer
/// happened to have selected would file a drive to the shops under Summit
/// Point. `LapTimerSetup.untimed` still accepts one, because the server
/// contract allows it and a point-to-point discipline would want it; nothing
/// in this build passes one.
final Provider<LapTimerSetup?> untimedSetupProvider = Provider<LapTimerSetup?>((
  Ref ref,
) {
  final SessionType type = ref.watch(sessionTypeProvider);
  if (type.timesLaps) return null;
  return LapTimerSetup.untimed(sessionType: type);
}, name: 'untimedSetup');
