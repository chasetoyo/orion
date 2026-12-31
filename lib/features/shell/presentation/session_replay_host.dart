import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/session_replay/replay_masks.dart';
import '../../../services/session_replay/session_replay.dart';
import '../../lap_timer/application/lap_timer_state.dart';
import '../../lap_timer/application/session_recorder.dart';

/// Records the app under it, except while a drive is being recorded.
///
/// Timing a lap needs the phone's battery and frame time more than anyone needs
/// to watch a stopwatch. Does nothing in a build without a [SessionReplay].
class SessionReplayHost extends ConsumerStatefulWidget {
  const SessionReplayHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SessionReplayHost> createState() => _SessionReplayHostState();
}

class _SessionReplayHostState extends ConsumerState<SessionReplayHost> {
  late final SessionReplay? _replay = ref.read(sessionReplayProvider);

  @override
  void initState() {
    super.initState();
    final SessionReplay? replay = _replay;
    if (replay == null) return;

    ref.listenManual<bool>(
      sessionRecorderProvider.select(
        (LapTimerState it) => it.phase.holdsReceivers,
      ),
      (bool? wasDriving, bool driving) {
        if (driving) {
          replay.pause();
        } else if (wasDriving ?? false) {
          replay.resume();
        }
      },
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) replay.start(context);
    });
  }

  @override
  Widget build(BuildContext context) =>
      _replay == null ? widget.child : HiddenInReplay(child: widget.child);
}
