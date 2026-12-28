import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/result/result.dart';
import '../../../../services/api/sessions_api.dart';
import '../../../../services/files/document_picker.dart';
import '../../../../services/files/file_providers.dart';
import '../../../lap_timer/application/lap_timer_state.dart';
import '../../../lap_timer/application/session_recorder.dart';
import '../../application/session_import_controller.dart';
import '../session_import_flow.dart';

/// Opens the import sheet for a file shared from another app.
///
/// Part of the signed-in frame, so a file shared while signed out waits for a
/// sign-in. It also waits until the lap timer is idle, because nothing may cover
/// the stopwatch, and until an import that is going up has finished.
class SharedRecordingListener extends ConsumerStatefulWidget {
  const SharedRecordingListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SharedRecordingListener> createState() =>
      _SharedRecordingListenerState();
}

class _SharedRecordingListenerState
    extends ConsumerState<SharedRecordingListener> {
  late final StreamSubscription<void> _arrivals;

  @override
  void initState() {
    super.initState();
    _arrivals = ref
        .read(sharedDocumentsProvider)
        .arrivals
        .listen((_) => unawaited(_openWaiting()));
    // The file that launched the app arrived before anyone was listening.
    _openAfterFrame();
  }

  @override
  void dispose() {
    unawaited(_arrivals.cancel());
    super.dispose();
  }

  /// After the frame, so the screen that was busy has finished its own
  /// navigation and can't replace the sheet.
  void _openAfterFrame() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => unawaited(_openWaiting()))
      ..scheduleFrame();
  }

  Future<void> _openWaiting() async {
    if (!mounted ||
        ref.read(sessionRecorderProvider).phase != LapTimerPhase.idle ||
        ref.read(sessionImportRunningProvider)) {
      return;
    }
    final Result<PickedDocument?> shared = await ref
        .read(sharedDocumentsProvider)
        .take(maxBytes: SessionsApi.maxImportBytes);
    if (!mounted) return;
    if (shared case Ok<PickedDocument?>(value: null)) return;
    await importSession(context, shared: shared);
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen<bool>(
        sessionRecorderProvider.select(
          (LapTimerState state) => state.phase == LapTimerPhase.idle,
        ),
        (bool? _, bool isIdle) {
          if (isIdle) _openAfterFrame();
        },
      )
      ..listen<bool>(sessionImportRunningProvider, (bool? _, bool isRunning) {
        if (!isRunning) _openAfterFrame();
      });
    return widget.child;
  }
}
