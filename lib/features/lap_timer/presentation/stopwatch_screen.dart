import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_haptics.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/color_safe_controller.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/screen/screen_providers.dart';
import '../../../services/screen/screen_wake_service.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_sheet.dart';
import '../../settings/application/units_controller.dart';
import '../../shell/application/upload_scheduler.dart';
import '../application/lap_crossing_detector.dart';
import '../application/lap_progress.dart';
import '../application/lap_timer_state.dart';
import '../application/personal_best.dart';
import '../application/selected_track_controller.dart';
import '../application/session_minimum.dart';
import '../application/session_recorder.dart';
import 'session_saved_screen.dart';
import 'widgets/lap_outline.dart';
import 'widgets/road_map.dart';

/// The running session, full screen.
///
/// No app bar, no tab bar, no back gesture — the only way out is Stop,
/// confirmed. The whole screen is the verdict — green ahead, red behind,
/// purple on a new session best — because a colour is read in peripheral
/// vision at speed and a number is not.
class StopwatchScreen extends ConsumerStatefulWidget {
  const StopwatchScreen({required this.setup, super.key});

  static Route<void> route(LapTimerSetup setup) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'stopwatch'),
      fullscreenDialog: true,
      builder: (_) => StopwatchScreen(setup: setup),
    );
  }

  final LapTimerSetup setup;

  @override
  ConsumerState<StopwatchScreen> createState() => _StopwatchScreenState();
}

class _StopwatchScreenState extends ConsumerState<StopwatchScreen>
    with SingleTickerProviderStateMixin {
  /// Built once. [ThemeData] is expensive enough that rebuilding it on every
  /// tick — which is every frame — would cost more than the screen does.
  static final ThemeData _carbon = AppTheme.carbon();
  static final ThemeData _carbonSafe = AppTheme.carbon(colorSafe: true);

  /// Recomputed from wall time on every tick, so this doesn't hold — and
  /// can't drift from — anything the recorder itself owns.
  late final Ticker _ticker;

  /// Tapping the big readout swaps it between the live delta and the
  /// current lap's own elapsed time.
  bool _showDelta = true;

  /// Tapping the best tile swaps the session's best for the all-time best
  /// here, and the reference the live delta is measured against with it.
  bool _showPersonalBest = false;

  /// Running while the lap just finished holds the screen. Timed from when the
  /// crossing arrives rather than from its GPS timestamp, so a phone clock a
  /// few seconds out can't skip the hold or stretch it.
  Timer? _lapHold;

  /// How far round the track the car is. Null for a layout with no shape, and
  /// for a session with no laps.
  LapProgress? _progress;
  StoredTrackConfig? _progressOf;

  /// Kept, not rebuilt: the ticker runs this screen every frame, and the map
  /// only changes when the car moves.
  static const Widget _driveMap = _DriveMap();

  /// Read once in [initState] and held rather than fetched again in
  /// [dispose]: Riverpod's `ref` refuses reads once the element has started
  /// unmounting, and `dispose` runs after that point.
  late final ScreenWakeService _screenWake;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((Duration _) => setState(() {}))..start();
    _screenWake = ref.read(screenWakeServiceProvider);

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _screenWake.enable();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sessionRecorderProvider.notifier).start(widget.setup);
    });
  }

  @override
  void dispose() {
    _lapHold?.cancel();
    _ticker.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    _screenWake.disable();
    super.dispose();
  }

  /// Guards against a second teardown once one is already under way —
  /// whether that is a second tap of Stop, or the recorder ending
  /// the session itself.
  ///
  /// Ending is not instantaneous — it flushes buffered samples and closes the
  /// recording — and the button stays on screen throughout. Two taps used to
  /// mean two teardowns and two pops, the second of which had no route left to
  /// take and brought the app down with it.
  bool _ending = false;

  /// Closes the recording, then hands over to [SessionSavedScreen].
  ///
  /// Shared by Stop and by the recorder ending the session itself when the car
  /// leaves the track. In the second case `stop()` is already under way and
  /// this waits for it: before the recording is closed there is nothing to
  /// upload.
  Future<void> _finish({required SessionEnd end}) async {
    if (_ending) return;
    _ending = true;

    // Captured before any await: after the teardown this element may be on its
    // way out, and looking either up would be reading a dead tree.
    final NavigatorState navigator = Navigator.of(context);
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    final SessionRecorder recorder = ref.read(sessionRecorderProvider.notifier);
    final UploadScheduler uploads = ref.read(uploadSchedulerProvider.notifier);

    await recorder.stop();
    if (!mounted) {
      unawaited(uploads.uploadNow());
      return;
    }
    // The car can leave the track with the End sheet open, and it is the
    // stopwatch that has to go, not the sheet.
    if (route != null) {
      navigator.popUntil((Route<Object?> r) => r == route);
    }

    bool discarded = false;
    if (recorder.isTooShort) {
      discarded = !await _askToKeepShort();
      if (!mounted) return;
      await (discarded
          ? recorder.discardShortSession()
          : recorder.keepShortSession());
      if (!mounted) return;
    }

    final LapTimerState ended = ref.read(sessionRecorderProvider);
    final List<GeoPoint> driven = List<GeoPoint>.unmodifiable(recorder.route);
    // Not before the question: what was shared to Orion waits for the timer to
    // be idle, and would open over it.
    recorder.reset();

    // `canPop` as well as `mounted`: the stopwatch is normally a pushed route,
    // but it must not take the whole app down with it if it ever isn't.
    if (!navigator.canPop()) {
      unawaited(uploads.uploadNow());
      return;
    }

    final String? recordingId = ended.recordingId;
    if (recordingId == null || discarded || !_wasKept(ended)) {
      unawaited(uploads.uploadNow());
      if (!discarded) {
        await _explainNothingKept(ended);
        if (!mounted) return;
      }
      navigator.pop();
      return;
    }
    final bool noLaps = widget.setup.endedWithoutLaps(ended);
    // The saved screen starts the upload itself, because it reports on it.
    unawaited(
      navigator.pushReplacement(
        SessionSavedScreen.route(
          recordingId: recordingId,
          setup: noLaps
              ? LapTimerSetup.untimed(
                  sessionType: SessionType.freeDrive,
                  trackConfigId: widget.setup.trackConfigId,
                )
              : widget.setup,
          noLaps: noLaps,
          bestLap: ended.bestLap,
          lapCount: ended.completedLaps,
          end: end,
          driven: driven,
        ),
      ),
    );
  }

  /// Whether there is a session to call saved. The upload queue deletes a
  /// recording with no samples.
  bool _wasKept(LapTimerState ended) =>
      ended.failure is! StorageFailure && ended.sampleCount > 0;

  /// Says why a session the driver sat through isn't there afterwards.
  ///
  /// Silent for one ended within moments of starting: nothing was driven, and
  /// nobody will go looking for it.
  Future<void> _explainNothingKept(LapTimerState ended) async {
    final DateTime? from = ended.sessionStartedAt;
    final AppFailure? failure = ended.failure is StorageFailure
        ? ended.failure
        : null;
    if (failure == null &&
        (from == null ||
            DateTime.now().toUtc().difference(from) < minimumSessionLength)) {
      return;
    }
    final AppStrings strings = context.strings;
    await showRlSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => Theme(
        data: _screenTheme(),
        child: RlSheet(
          title: strings.stopwatchNothingSavedTitle,
          message:
              failure?.describe(strings) ?? strings.stopwatchNothingSavedBody,
          children: <Widget>[
            RlButton(
              label: strings.actionDone,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// Whether the driver wants a session too short to keep by default.
  ///
  /// It has to be answered: either way of dismissing it would be a guess about
  /// the only copy of a drive.
  Future<bool> _askToKeepShort() async {
    final AppStrings strings = context.strings;
    final bool? keep = await showRlSheet<bool>(
      context: context,
      isDismissible: false,
      builder: (BuildContext sheetContext) => PopScope(
        canPop: false,
        child: Theme(
          data: _screenTheme(),
          child: RlSheet(
            title: strings.stopwatchTooShortTitle,
            message: strings.stopwatchTooShortBody,
            children: <Widget>[
              RlButton(
                label: strings.stopwatchTooShortDiscard,
                variant: RlButtonVariant.danger,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
              const SizedBox(height: AppSpacing.md),
              RlButton(
                label: strings.stopwatchTooShortKeep,
                variant: RlButtonVariant.secondary,
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    return keep ?? false;
  }

  Future<void> _confirmEnd() async {
    if (_ending) return;
    if (_endSheetOpen) return;
    _endSheetOpen = true;
    final SessionRecorder recorder = ref.read(sessionRecorderProvider.notifier);
    final bool? confirmed = await showRlSheet<bool>(
      context: context,
      // The sheet is a page of its own and inherits nothing from this screen.
      builder: (_) => Theme(
        data: _screenTheme(),
        child: _EndSheet(setup: widget.setup),
      ),
    );
    _endSheetOpen = false;
    if (!mounted || _ending) return;
    if (confirmed == true) {
      await _finish(end: SessionEnd.driver);
    } else {
      recorder.keepDriving();
    }
  }

  /// One sheet for both ways in: the button, and the car being parked.
  bool _endSheetOpen = false;

  ThemeData _verdictTheme() =>
      ref.read(colorSafeProvider) ? _carbonSafe : _carbon;

  /// The app's own light theme by day. Laps in the dark are on carbon, which is
  /// darker than the rest of the app; a free drive's panel is not, because
  /// against the map it is a hole in the screen.
  ThemeData _screenTheme() {
    final ThemeData app = Theme.of(context);
    return app.brightness == Brightness.light || !widget.setup.timesLaps
        ? app
        : _verdictTheme();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(colorSafeProvider);
    // Crossing the line is the one event on this screen the driver should not
    // have to look down to notice, so it gets a haptic of its own. Fired from
    // a listener rather than the build body: the ticker rebuilds this widget
    // every frame, and a naive comparison would buzz continuously.
    ref.listen<LapTimerState>(sessionRecorderProvider, (
      LapTimerState? previous,
      LapTimerState next,
    ) {
      if (next.position case final GeoPoint position
          when position != previous?.position) {
        _progress?.place(position);
      }
      if (previous == null) return;
      if (next.currentLapNumber > previous.currentLapNumber) {
        _progress?.startLap();
      }
      if (next.currentLapNumber > previous.currentLapNumber) {
        AppHaptics.event();
        // Crossing out of the out lap finishes nothing.
        if (previous.currentLapNumber > 0) {
          _lapHold?.cancel();
          _lapHold = Timer(_TimerTone.flash, () {});
        }
      }
      if (previous.phase.isRecording && next.phase == LapTimerPhase.finished) {
        unawaited(
          _finish(
            end: next.isParked ? SessionEnd.parked : SessionEnd.leftTrack,
          ),
        );
      } else if (next.isParked && !previous.isParked) {
        unawaited(_confirmEnd());
      }
    });

    final LapTimerState state = ref.watch(sessionRecorderProvider);

    // Only a circuit session has one, and only a circuit session names a
    // layout to look it up by. An untimed session skips the provider outright
    // rather than passing it a null id — there is no record to beat on a drive
    // that isn't being timed.
    final String? configId = widget.setup.timesLaps
        ? widget.setup.trackConfigId
        : null;
    final LapTime? personalBest = configId == null
        ? null
        : ref.watch(personalBestLapProvider(configId));
    final StoredTrackConfig? config = configId == null
        ? null
        : ref.watch(trackConfigByIdProvider(configId));
    if (!identical(config, _progressOf)) {
      _progressOf = config;
      _progress = config == null ? null : LapProgress.forConfig(config);
    }
    final DateTime now = DateTime.now().toUtc();

    // Dead-reckoned every frame from the last GPS fix — see
    // `SessionRecorder.projectedDelta`. A read, not a watch: it depends on
    // `now`, which the ticker already forces this whole build to re-run for,
    // and watching it too would double the invalidation for no benefit.
    final Duration? liveDelta = ref
        .read(sessionRecorderProvider.notifier)
        .projectedDelta(now: now, useAllTimeBest: _showPersonalBest);

    return PopScope(
      // The only exit is the confirmed Stop button — an accidental system
      // back gesture must not silently drop a running session.
      canPop: false,
      child: Theme(
        data: _screenTheme(),
        child: _StatusBarInk(
          // A Scaffold for the Material ancestor the digits' text style comes
          // from; the fill is the layout's own, so it paints nothing itself.
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: !widget.setup.timesLaps
                ? _DriveLayout(
                    state: state,
                    now: now,
                    map: _driveMap,
                    onEnd: _confirmEnd,
                  )
                : _TimerLayout(
                    verdictTheme: _verdictTheme(),
                    progress: _progress,
                    state: state,
                    now: now,
                    liveDelta: liveDelta,
                    finishedLap: (_lapHold?.isActive ?? false)
                        ? state.lastLap
                        : null,
                    personalBest: personalBest,
                    showDelta: _showDelta,
                    showPersonalBest: _showPersonalBest && personalBest != null,
                    onToggleView: () =>
                        setState(() => _showDelta = !_showDelta),
                    onToggleBest: personalBest == null
                        ? null
                        : () => setState(
                            () => _showPersonalBest = !_showPersonalBest,
                          ),
                    onEnd: _confirmEnd,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Asks whether to end the session.
///
/// While the car is parked it also counts down to ending by itself, and it goes
/// away when the car drives off.
class _EndSheet extends ConsumerStatefulWidget {
  const _EndSheet({required this.setup});

  final LapTimerSetup setup;

  @override
  ConsumerState<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends ConsumerState<_EndSheet> {
  Timer? _tick;

  /// By the phone's clock, which a receiver's can be seconds away from.
  DateTime? _endsAt;

  @override
  void initState() {
    super.initState();
    if (ref.read(sessionRecorderProvider).isParked) _countDown();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _countDown() {
    _endsAt = DateTime.now().add(SessionRecorder.parkedAnswerTime);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      sessionRecorderProvider.select((LapTimerState s) => s.isParked),
      (_, bool isParked) {
        if (isParked) {
          setState(_countDown);
        } else if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop();
        }
      },
    );

    final AppStrings strings = context.strings;
    final DateTime? endsAt = _endsAt;
    return RlSheet(
      title: endsAt == null
          ? strings.stopwatchEndConfirmTitle
          : strings.stopwatchEndParkedTitle(_left(endsAt)),
      message: endsAt == null
          ? widget.setup.timesLaps
                ? ref.read(sessionRecorderProvider).currentLapNumber > 0
                      ? strings.stopwatchEndConfirmBody
                      : strings.stopwatchEndNoLapsBody
                : strings.stopwatchEndDriveBody
          : strings.stopwatchEndParkedBody,
      children: <Widget>[
        RlButton(
          label: strings.stopwatchEndConfirmAction,
          variant: RlButtonVariant.danger,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          // Not "Cancel": the driver is still driving, and the button that
          // dismisses this should name what they are about to go on doing.
          label: strings.stopwatchEndConfirmCancel,
          variant: RlButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  static String _left(DateTime endsAt) {
    final int seconds = math.max(
      0,
      (endsAt.difference(DateTime.now()).inMilliseconds / 1000).ceil(),
    );
    return '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
  }
}

/// Which way the lap is going, and with it the colour of the screen.
///
/// Independent of which readout the driver has chosen: the colour answers
/// "am I up or down", the digits answer "by how much" — swapping the second
/// question must not silence the first.
enum _TimerTone {
  ahead,
  behind,

  /// A lap that has just become the session's best, for the few seconds that
  /// is news. Outranks the comparison underneath it: the driver has beaten
  /// the thing they were chasing, and for a moment that is the only fact on
  /// the screen worth having.
  best,

  /// Level, or nothing to compare against yet.
  neutral;

  /// How close to the reference still counts as level. Below this the gap is
  /// smaller than the GPS can honestly resolve, and a readout that flicked
  /// red/green either side of a dead heat would be worse than one that said
  /// nothing.
  static const Duration band = Duration(milliseconds: 50);

  /// How long a finished lap holds the screen. Long enough to register in
  /// peripheral vision on the straight after the line, short enough to be gone
  /// before the next corner needs the delta back.
  static const Duration flash = Duration(seconds: 3);

  /// [liveDelta] is whichever reference is currently on screen — session best
  /// or all-time — so the colour never disagrees with the number beside it.
  /// The "just beat it" flash only applies to the session-best view: beating
  /// today's best is not the same news as beating the all-time one, and
  /// flashing purple for the former while the latter is what's on screen
  /// would be a false claim.
  static _TimerTone of(
    LapTimerState state,
    Duration? liveDelta, {
    required bool lapJustFinished,
    required bool useAllTimeBest,
  }) {
    // The crossing that set the best is the one that began this lap.
    if (lapJustFinished &&
        !useAllTimeBest &&
        state.sessionBestSetAt != null &&
        state.sessionBestSetAt == state.currentLapStartedAt) {
      return best;
    }

    final Duration? delta = liveDelta;
    if (state.phase != LapTimerPhase.running || delta == null) return neutral;
    if (delta.abs() < band) return neutral;
    return delta.isNegative ? ahead : behind;
  }

  /// The fill of the whole screen. Deeper than the delta hues, which are
  /// calibrated as type on a surface rather than as a ground for white digits.
  Color fill(AppPalette palette) => switch (this) {
    ahead => palette.timerAhead,
    behind => palette.timerBehind,
    best => palette.timerBest,
    neutral => palette.timerNeutral,
  };
}

/// The whole lap screen, in whichever direction the phone is being held.
///
/// Upright, the outline sits over the number. On its side there is no height
/// for that, so they stand next to each other and the button joins the row of
/// lap times.
class _TimerLayout extends StatelessWidget {
  const _TimerLayout({
    required this.verdictTheme,
    required this.progress,
    required this.state,
    required this.now,
    required this.liveDelta,
    required this.finishedLap,
    required this.personalBest,
    required this.showDelta,
    required this.showPersonalBest,
    required this.onToggleView,
    required this.onToggleBest,
    required this.onEnd,
  });

  /// Worn on green, red and purple, which want white type in either theme.
  final ThemeData verdictTheme;
  final LapProgress? progress;
  final LapTimerState state;
  final DateTime now;

  /// The delta against whichever reference [showPersonalBest] names,
  /// projected forward from the last fix — see `SessionRecorder.projectedDelta`.
  final Duration? liveDelta;

  /// The lap just completed, for the few seconds it holds the screen.
  final LapTime? finishedLap;
  final LapTime? personalBest;
  final bool showDelta;
  final bool showPersonalBest;
  final VoidCallback onToggleView;

  /// Null until there is an all-time best here to swap in.
  final VoidCallback? onToggleBest;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final EdgeInsets insets = MediaQuery.paddingOf(context);
    final Size size = MediaQuery.sizeOf(context);
    final bool wide = size.width > size.height;

    final LapTime? best = showPersonalBest ? personalBest : state.bestLap;
    final LapTime? finished = finishedLap;
    final bool isTiming = state.phase == LapTimerPhase.running;

    // While a finished lap is on screen the colour judges that lap, not the
    // first metres of the next one.
    final _TimerTone tone = _TimerTone.of(
      state,
      finished != null && best != null
          ? Duration(milliseconds: finished.differenceTo(best))
          : liveDelta,
      lapJustFinished: finished != null,
      useAllTimeBest: showPersonalBest,
    );
    final ThemeData theme = tone == _TimerTone.neutral
        ? Theme.of(context)
        : verdictTheme;
    final AppPalette palette = theme.extension<AppPalette>()!;
    final Color fill = tone.fill(palette);

    final Widget? outline = progress == null
        ? null
        : LapOutline(
            progress: progress!,
            ink: palette.ink,
            ground: fill,
            isTiming: isTiming,
          );
    final Widget readout = _Readouts(
      state: state,
      now: now,
      liveDelta: liveDelta,
      finishedLap: finished,
      tone: tone,
      showDelta: showDelta,
      showPersonalBest: showPersonalBest,
      maxSize: wide
          ? math.min(size.height * 0.36, 148)
          : math.min(math.max(56, size.height * 0.17), 148),
    );
    // The lap times appear with the first lap. On the out lap they would be
    // three dashes under the one thing the driver has to do. Their room is
    // kept, so nothing moves as the car crosses the line.
    final Widget times = Visibility.maintain(
      visible: isTiming,
      child: _LapTimes(
        cells: <_TimeCell>[
          _TimeCell(
            label: strings.stopwatchPredictedLap,
            // Nothing new is known once the receiver goes quiet.
            value: state.gpsLink == GpsLinkState.lost
                ? _dash
                : state.predictedLap?.tenthsLabel ?? _dash,
          ),
          _TimeCell(
            label: strings.stopwatchLastLap,
            value: state.lastLap?.shortLabel ?? _dash,
          ),
          _TimeCell(
            label: showPersonalBest
                ? strings.stopwatchPersonalBest
                : strings.stopwatchBestLap,
            value: best?.shortLabel ?? _dash,
            onTap: onToggleBest,
          ),
        ],
      ),
    );
    final Widget end = _EndButton(
      label: strings.stopwatchEndSession,
      onPressed: onEnd,
    );

    final Widget column = Padding(
      padding: EdgeInsets.fromLTRB(
        math.max(AppSpacing.page, insets.left + AppSpacing.sm),
        insets.top + AppSpacing.md,
        math.max(AppSpacing.page, insets.right + AppSpacing.sm),
        math.max(AppSpacing.lg, insets.bottom),
      ),
      child: Column(
        children: <Widget>[
          _TopLine(
            label: isTiming
                // The lap being driven, or the one whose time is on screen.
                ? strings.sessionSummaryLapNumber(
                    finished == null
                        ? state.currentLapNumber
                        : state.currentLapNumber - 1,
                  )
                : strings.stopwatchOutLapTitle,
            clock: _sessionClock(state, now),
          ),
          if (state.failure != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            RlNotice(message: state.failure!.describe(strings)),
          ],
          Expanded(
            child: Semantics(
              button: isTiming,
              label: !isTiming
                  ? null
                  : !showDelta
                  ? strings.stopwatchCurrentLap
                  : showPersonalBest
                  ? strings.stopwatchGapToBest
                  : strings.stopwatchGapToSessionBest,
              child: GestureDetector(
                onTap: isTiming ? onToggleView : null,
                behavior: HitTestBehavior.opaque,
                child: outline == null
                    ? Center(child: readout)
                    : wide
                    ? Row(
                        children: <Widget>[
                          Expanded(flex: 4, child: outline),
                          const SizedBox(width: AppSpacing.xl),
                          Expanded(flex: 5, child: Center(child: readout)),
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          const Spacer(),
                          Expanded(flex: 6, child: outline),
                          const SizedBox(height: AppSpacing.md),
                          Expanded(
                            flex: 8,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: readout,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (wide)
            Row(
              children: <Widget>[
                Expanded(child: times),
                const SizedBox(width: AppSpacing.xl),
                SizedBox(width: _wideEnd, child: end),
              ],
            )
          else ...<Widget>[times, const SizedBox(height: AppSpacing.xl), end],
        ],
      ),
    );

    final Widget screen = AnimatedContainer(
      // Ahead-to-behind is a change of judgment, not a strobe. Crossfading the
      // fill over a beat keeps a delta hovering around zero from flickering
      // red/green at the edge of the driver's vision.
      duration: AppDurations.standard,
      curve: AppCurves.standard,
      color: fill,
      child: !kDebugMode
          ? column
          // Laid over the screen rather than above it: the panel is
          // scaffolding for whoever is debugging the crossing detector, and it
          // must not move the layout it is being used to judge.
          : Stack(
              children: <Widget>[
                column,
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: _CrossingDebugPanel(state: state),
                  ),
                ),
              ],
            ),
    );
    return Theme(
      data: theme,
      child: _StatusBarInk(child: screen),
    );
  }

  /// The button's width on its side, where it shares a row.
  static const double _wideEnd = 200;
}

/// Status bar icons that show up on the theme they are over. With no app bar,
/// nothing else asks for them.
class _StatusBarInk extends StatelessWidget {
  const _StatusBarInk({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.palette.isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarBrightness: Brightness.dark,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarBrightness: Brightness.light,
            ),
      child: child,
    );
  }
}

/// Stands in for a number that doesn't exist yet — an em dash, not a zero,
/// because "no lap yet" and "a lap of nothing" are different facts.
const String _dash = '—';

/// How long the session has been going.
String _sessionClock(LapTimerState state, DateTime now) {
  final DateTime? start = state.sessionStartedAt;
  if (start == null) return _dash;
  return LapTime.fromMilliseconds(
    math.max(0, now.difference(start).inMilliseconds),
  ).clockLabel;
}

/// Which lap this is, and how long the driver has been out.
class _TopLine extends StatelessWidget {
  const _TopLine({required this.label, required this.clock});

  final String label;
  final String clock;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.titleLarge?.copyWith(color: palette.ink),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Semantics(
          label: context.strings.stopwatchSessionClock,
          child: Text(
            clock,
            style: AppTypography.numeric(
              size: 20,
              color: palette.ink,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// The big number, and one line over it for whatever else needs saying.
class _Readouts extends StatelessWidget {
  const _Readouts({
    required this.state,
    required this.now,
    required this.liveDelta,
    required this.finishedLap,
    required this.tone,
    required this.showDelta,
    required this.showPersonalBest,
    required this.maxSize,
  });

  final LapTimerState state;
  final DateTime now;
  final Duration? liveDelta;
  final LapTime? finishedLap;
  final _TimerTone tone;
  final bool showDelta;
  final bool showPersonalBest;
  final double maxSize;

  /// Always there, so the number doesn't move when something appears in it.
  static const double _slot = 32;

  static const double _messageWidth = 250;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final GpsLinkState link = state.gpsLink;
    final bool isTiming = state.phase == LapTimerPhase.running;
    final ({_Readout number, String label})? timing = isTiming
        ? _readout(strings)
        : null;

    // The out-lap is what the driver is genuinely doing once fixes arrive;
    // before that the honest thing to say is that the receiver is not there.
    final bool waiting =
        state.phase == LapTimerPhase.idle ||
        (state.phase == LapTimerPhase.awaitingFix && link != GpsLinkState.live);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _slot),
          child: Center(
            heightFactor: 1,
            // One fact at a time: the receiver is down, or a lap has just been
            // finished, or been the best.
            child: link == GpsLinkState.lost
                ? _StatusLine(text: strings.stopwatchGpsSignalLost)
                : isTiming && link == GpsLinkState.acquiring
                ? _StatusLine(text: strings.stopwatchGpsAcquiringLong)
                : tone == _TimerTone.best
                ? _BestBadge(label: strings.stopwatchSessionBest)
                // Blue and orange fills are alike in brightness, so the
                // verdict is also spelled out.
                : palette.colorSafe && tone == _TimerTone.ahead
                ? _Verdict(text: strings.stopwatchFaster)
                : palette.colorSafe && tone == _TimerTone.behind
                ? _Verdict(text: strings.stopwatchSlower)
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Flexible(
          child: timing != null
              ? _GiantNumber(
                  readout: timing.number,
                  color: palette.ink,
                  maxSize: maxSize,
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  // Two even lines, not one long one and a leftover word.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _messageWidth),
                    child: Text(
                      waiting
                          ? strings.stopwatchWaitingForGps
                          : strings.stopwatchOutLapHint,
                      textAlign: TextAlign.center,
                      style: context.typography.displaySmall?.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
        ),
        // The whole area is the button, and already says so to a screen reader.
        if (timing != null)
          ExcludeSemantics(
            child: _TapLabel(
              text: timing.label,
              // Without a lap to compare against, a tap changes nothing.
              canSwitch: finishedLap == null && liveDelta != null,
              style: context.typography.titleMedium,
            ),
          ),
      ],
    );
  }

  /// The number, and what it is. The two are chosen together, because what is
  /// shown is not always what was asked for.
  ({_Readout number, String label}) _readout(AppStrings strings) {
    if (finishedLap case final LapTime finished) {
      return (number: _lapReadout(finished), label: strings.stopwatchLastLap);
    }

    final String gapLabel = showPersonalBest
        ? strings.stopwatchGapToBest
        : strings.stopwatchGapToSessionBest;

    final DateTime? lapStart = state.currentLapStartedAt;
    // A receiver that has gone quiet leaves a delta projected from a stale
    // fix, which would be a number with nothing behind it.
    final bool lost = state.gpsLink == GpsLinkState.lost;
    final Duration? delta = lost ? null : liveDelta;

    if (showDelta && delta != null) {
      // Rounded before the sign is chosen, so a hair ahead isn't "−0.00".
      final int hundredths = (delta.inMilliseconds / 10).round();
      final String sign = hundredths < 0 ? '−' : '+';
      return (
        number: _Readout(
          value: '$sign${(hundredths.abs() / 100).toStringAsFixed(2)}',
          // The widest delta of this magnitude, so the digits keep one size as
          // the gap breathes either side of zero.
          template: '+0.00',
        ),
        label: gapLabel,
      );
    }

    // With nothing to compare against there is no gap, and the first lap's own
    // time says more than a dash would.
    final bool hasNoGap = showDelta && lost && state.bestLap != null;
    if (lapStart == null || hasNoGap) {
      return (
        number: const _Readout(value: _dash, template: '+0.00'),
        label: hasNoGap ? gapLabel : strings.stopwatchCurrentLap,
      );
    }
    return (
      number: _lapReadout(
        LapTime.fromMilliseconds(
          math.max(0, now.difference(lapStart).inMilliseconds),
        ),
      ),
      label: strings.stopwatchCurrentLap,
    );
  }

  /// Under a minute a kart lap gets the width back that "0:" would have cost
  /// it; over one, the size settles again for the rest of the lap.
  static _Readout _lapReadout(LapTime lap) => _Readout(
    value: lap.shortLabel,
    template: lap.isUnderMinute ? '00.00' : '0:00.00',
  );
}

/// A session with no laps: where the car has been, how long and how far.
///
/// There is no verdict here and so no colour for one. The map takes what the
/// numbers leave.
class _DriveLayout extends ConsumerWidget {
  const _DriveLayout({
    required this.state,
    required this.now,
    required this.map,
    required this.onEnd,
  });

  final LapTimerState state;
  final DateTime now;
  final Widget map;
  final VoidCallback onEnd;

  /// Lets a hint of the roads through without touching the digits.
  static const double _panelOpacity = 0.9;

  /// Whether the panel is at the side, and how much of the screen it covers.
  /// Big enough for the numbers, small enough to leave a map.
  static ({bool wide, double extent}) panelOf(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool wide = size.width > size.height;
    return (
      wide: wide,
      extent: wide
          ? size.width * 0.5
          : (size.height * 0.36).clamp(250, 340) +
                MediaQuery.paddingOf(context).bottom,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final EdgeInsets insets = MediaQuery.paddingOf(context);
    final (:bool wide, extent: double panel) = panelOf(context);

    // The clock runs from Start whether or not anything is being recorded, so
    // without this a drive with no fixes looks exactly like a good one.
    final String? status = switch (state.gpsLink) {
      GpsLinkState.live => null,
      GpsLinkState.lost => strings.stopwatchGpsSignalLost,
      GpsLinkState.acquiring => strings.stopwatchWaitingForGps,
    };
    final Speed? speed = state.speed;

    const Radius corner = Radius.circular(AppRadii.sheet);

    return Stack(
      children: <Widget>[
        // All of the screen, because the panel lets it show through.
        Positioned.fill(child: map),
        Positioned(
          right: 0,
          bottom: 0,
          left: wide ? null : 0,
          top: wide ? 0 : null,
          width: wide ? panel : null,
          height: wide ? null : panel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surfaceRaised.withValues(alpha: _panelOpacity),
              borderRadius: wide
                  ? const BorderRadius.horizontal(left: corner)
                  : const BorderRadius.vertical(top: corner),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                wide ? AppSpacing.xxl : AppSpacing.page,
                AppSpacing.xl,
                math.max(AppSpacing.page, wide ? insets.right : 0),
                math.max(AppSpacing.lg, insets.bottom),
              ),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: _GiantNumber(
                      readout: _Readout(
                        value: _sessionClock(state, now),
                        // The hour costs a third of the width, so the digits
                        // step down once, when it arrives, and not before.
                        template:
                            now.difference(state.sessionStartedAt ?? now) >=
                                const Duration(hours: 1)
                            ? '0:00:00'
                            : '00:00',
                      ),
                      color: palette.ink,
                      maxSize: 112,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (status != null)
                    _StatusLine(text: status)
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: <Widget>[
                          _Figure(
                            value:
                                (units == UnitSystem.metric
                                        ? state.distance.kilometres
                                        : state.distance.miles)
                                    .toStringAsFixed(1),
                            unit: units == UnitSystem.metric
                                ? strings.unitKilometresShort
                                : strings.unitMilesShort,
                          ),
                          const SizedBox(width: AppSpacing.xxxl),
                          _Figure(
                            value: speed == null
                                ? _dash
                                : '${units == UnitSystem.metric ? speed.wholeKph : speed.wholeMph}',
                            unit: units == UnitSystem.metric
                                ? strings.unitKphShort
                                : strings.unitMphShort,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xl),
                  _EndButton(
                    label: strings.stopwatchEndSession,
                    onPressed: onEnd,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (state.failure case final AppFailure failure)
          Positioned(
            left: math.max(AppSpacing.md, insets.left),
            right: wide ? panel : AppSpacing.md,
            top: insets.top + AppSpacing.md,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surfaceRaised,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.lg),
                ),
              ),
              child: RlNotice(message: failure.describe(strings)),
            ),
          ),
      ],
    );
  }
}

/// The drive so far, on the roads it was driven on.
class _DriveMap extends ConsumerWidget {
  const _DriveMap();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The distance moves with each new piece of the route, which is all there
    // is to redraw. A RaceBox reports twenty-five times a second.
    ref.watch(
      sessionRecorderProvider.select(
        (LapTimerState state) => (state.distance, state.position != null),
      ),
    );
    final GeoPoint? live = ref.read(sessionRecorderProvider).position;
    final (:bool wide, :double extent) = _DriveLayout.panelOf(context);
    final Size size = MediaQuery.sizeOf(context);
    return RoadMap(
      position:
          live ??
          ref.watch(currentPositionProvider).valueOrNull ??
          ref.watch(lastKnownPositionProvider).valueOrNull,
      isLastKnown: live == null,
      route: ref.read(sessionRecorderProvider.notifier).route,
      zoom: RoadMap.drivingZoom,
      explorable: true,
      // The middle of what the panel leaves uncovered.
      focus: wide
          ? Alignment(-extent / size.width, 0)
          : Alignment(0, -extent / size.height),
      creditsInset: EdgeInsets.only(
        left: MediaQuery.paddingOf(context).left,
        right: wide ? extent : 0,
        bottom: wide ? 0 : extent,
      ),
    );
  }
}

/// A number and its unit.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.unit});

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(value, style: AppTypography.numeric(size: 34, color: palette.ink)),
        const SizedBox(width: AppSpacing.xs),
        Text(unit, style: context.typography.bodyLarge),
      ],
    );
  }
}

/// A warning in the one slot above the number.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlGlyph(RlGlyphs.warning, size: 18, color: palette.ink),
        const SizedBox(width: AppSpacing.sm),
        Text(
          text,
          style: context.typography.titleMedium?.copyWith(color: palette.ink),
        ),
      ],
    );
  }
}

/// Which way the lap is going, in words, for colorblind-friendly colors.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: context.typography.headlineMedium?.copyWith(
        color: context.palette.ink,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

/// "Session best", for the few seconds that is news.
class _BestBadge extends StatelessWidget {
  const _BestBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        // The lifted purple from the palette — a best written in the fill's own
        // hue would vanish on the very screen that flashes it.
        color: palette.timerBestInk.withValues(alpha: 0.9),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (palette.colorSafe) ...<Widget>[
              Icon(Icons.star_rounded, size: 16, color: palette.timerBest),
              const SizedBox(width: AppSpacing.xs),
            ],
            Text(
              label,
              style: context.typography.labelMedium?.copyWith(
                color: palette.timerBest,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _TimeCell {
  const _TimeCell({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// Predicted, last and best: read on a straight or in the pits, so they sit
/// down by the button and leave the middle to the number.
class _LapTimes extends StatelessWidget {
  const _LapTimes({required this.cells});

  final List<_TimeCell> cells;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final _TimeCell cell in cells)
          Expanded(child: _LapTimeTile(cell: cell)),
      ],
    );
  }
}

class _LapTimeTile extends StatelessWidget {
  const _LapTimeTile({required this.cell});

  final _TimeCell cell;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Scales down rather than ellipsing: a lap time with its last digit
          // cut off is worse than one set a point smaller.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              cell.value,
              maxLines: 1,
              style: AppTypography.numeric(size: 28, color: palette.ink),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _TapLabel(text: cell.label, canSwitch: cell.onTap != null),
        ],
      ),
    );
    final VoidCallback? tap = cell.onTap;
    if (tap == null) return content;
    return RlPressable(
      onPressed: tap,
      semanticLabel: '${cell.label} ${cell.value}',
      // Bare type, which the shade's rounded corners would cut into.
      darkenOnPress: false,
      // As wide as its neighbours, which are given their width.
      child: SizedBox(width: double.infinity, child: content),
    );
  }
}

/// What a number is, marked when tapping the number shows another one.
class _TapLabel extends StatelessWidget {
  const _TapLabel({required this.text, required this.canSwitch, this.style});

  final String text;
  final bool canSwitch;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final Color color = context.palette.ink.withValues(alpha: 0.75);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (style ?? context.typography.bodySmall)?.copyWith(
              color: color,
            ),
          ),
        ),
        if (canSwitch) ...<Widget>[
          const SizedBox(width: AppSpacing.xxs),
          Icon(Icons.swap_horiz_rounded, size: 16, color: color),
        ],
      ],
    );
  }
}

/// The one way out. A pale pill rather than a red button: solid red at the
/// bottom of the screen competes with the readout for the glance it exists to
/// catch, and the driver is not looking for this until they have decided.
class _EndButton extends StatelessWidget {
  const _EndButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onPressed,
      feedback: RlPressFeedback.action,
      semanticLabel: label,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // Dark ink on a pale ground needs less to be seen.
          color: palette.ink.withValues(alpha: palette.isDark ? 0.2 : 0.09),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        child: Text(
          label,
          style: context.typography.titleMedium?.copyWith(color: palette.ink),
        ),
      ),
    );
  }
}

/// A value and the widest string it may become, so the two can be sized
/// independently of each other.
@immutable
class _Readout {
  const _Readout({required this.value, required this.template});

  final String value;

  /// What to measure. Never narrower than [value].
  final String template;
}

/// The readout, set as large as the space it is given allows.
///
/// Sized from the template rather than from the value on screen: a number that
/// resized itself as its digits changed would be unreadable at speed, and
/// [AppTypography.numeric]'s tabular figures already hold each digit's width
/// steady. Measured rather than guessed at, because the platform UI font is
/// whatever the phone happens to ship and a hard-coded advance width would
/// overflow on the first one that disagreed.
class _GiantNumber extends StatelessWidget {
  const _GiantNumber({
    required this.readout,
    required this.color,
    required this.maxSize,
  });

  /// Leaves room for the ascenders and descenders that a line height of 1.0
  /// lets paint outside the text box.
  static const double _heightAllowance = 0.88;

  final _Readout readout;
  final Color color;

  /// The ceiling from [_Metrics]. Past about here the number stops reading as
  /// a number and starts reading as a texture.
  final double maxSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double size = _sizeFor(
          context,
          template: readout.template,
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight,
        );
        // Scaled down as a backstop: the template is the widest expected
        // value, and a +12.345 gap is still a number worth showing whole.
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(readout.value, maxLines: 1, style: _style(size, color)),
        );
      },
    );
  }

  static TextStyle _style(double size, Color color) =>
      AppTypography.numeric(size: size, color: color, weight: FontWeight.w800);

  double _sizeFor(
    BuildContext context, {
    required String template,
    required double maxWidth,
    required double maxHeight,
  }) {
    const double probe = 100;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: template,
        // Merged onto the ambient style so the probe is set in the font the
        // Text will be, not the platform default's — whose advance widths are
        // not the theme font's, and the whole point is to measure the real one.
        style: DefaultTextStyle.of(
          context,
        ).style.merge(_style(probe, const Color(0xFF000000))),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double byWidth = painter.width <= 0
        ? maxSize
        : probe * maxWidth * 0.92 / painter.width;
    return math.min(math.min(byWidth, maxHeight * _heightAllowance), maxSize);
  }
}

/// What the crossing detector thinks, in plain sight.
///
/// **Debug builds only** — the caller checks [kDebugMode], and the state it
/// reads is null in release anyway. A driver on a track day never sees this;
/// it exists so that "I went past the line and the clock didn't move" has an
/// answer while the car is still moving, which a log read afterwards does not
/// give you.
class _CrossingDebugPanel extends StatelessWidget {
  const _CrossingDebugPanel({required this.state});

  final LapTimerState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final LapCrossingReport? report = state.crossingReport;
    final bool crossed = report?.outcome == LapCrossingOutcome.crossed;

    final String distance = report == null
        ? strings.stopwatchDebugAwaitingFix
        : strings.stopwatchDebugDistance(
            report.distanceToLine.metres.toStringAsFixed(1),
          );

    final LapCrossingReport? accepted = state.lastAcceptedCrossing;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        // Opaque, not translucent: it floats over the top row now, and a wash
        // that let the last lap show through would leave both unreadable.
        color: Color.alphaBlend(
          palette.ink.withValues(alpha: crossed ? 0.24 : 0.10),
          palette.canvas,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            distance,
            style: AppTypography.numeric(size: 18, color: palette.ink),
          ),
          if (report != null) ...<Widget>[
            _DebugLine(text: _outcomeLabel(strings, report.outcome)),
            _DebugLine(
              text: strings.stopwatchDebugFix(
                report.speedMph?.toStringAsFixed(0) ?? '?',
                report.accuracyM?.toStringAsFixed(0) ?? '?',
              ),
            ),
            // How far the car moves between fixes, which is the resolution
            // limit on where a crossing can be placed at all. At 1 Hz this is
            // tens of metres, and no amount of interpolation invents detail
            // the receiver never sent.
            if (report.stride case final Distance stride)
              _DebugLine(
                text: strings.stopwatchDebugStride(
                  stride.metres.toStringAsFixed(0),
                  ((report.interval?.inMilliseconds ?? 0) / 1000)
                      .toStringAsFixed(2),
                ),
              ),
          ],
          _DebugLine(
            text: strings.stopwatchDebugCounts(
              state.crossingCount,
              state.currentLapNumber,
            ),
          ),
          if (accepted != null) ...<Widget>[
            _DebugLine(
              // The interpolated instant, not the fix that revealed it — the
              // fix is up to a sample interval late, and showing it here would
              // misreport the very thing this panel exists to measure.
              text: strings.stopwatchDebugLastCrossing(
                _clockLabel((accepted.crossedAt ?? accepted.at).toLocal()),
              ),
            ),
            if (accepted.crossingPoint case final GeoPoint point)
              _DebugLine(
                text: strings.stopwatchDebugCrossedAt(
                  point.latitude.toStringAsFixed(6),
                  point.longitude.toStringAsFixed(6),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _outcomeLabel(AppStrings strings, LapCrossingOutcome outcome) {
    return switch (outcome) {
      LapCrossingOutcome.crossed => strings.stopwatchDebugCrossed,
      LapCrossingOutcome.firstFix => strings.stopwatchDebugFirstFix,
      LapCrossingOutcome.outOfOrder => strings.stopwatchDebugOutOfOrder,
      LapCrossingOutcome.inaccurate => strings.stopwatchDebugInaccurate,
      LapCrossingOutcome.tooSlow => strings.stopwatchDebugTooSlow,
      LapCrossingOutcome.noIntersection => strings.stopwatchDebugNoIntersection,
      LapCrossingOutcome.tooSoon => strings.stopwatchDebugTooSoon,
      LapCrossingOutcome.wrongWay => strings.stopwatchDebugWrongWay,
    };
  }

  /// Wall clock to the millisecond. Hand-rolled rather than run through
  /// `DateFormat`: the crossing instant is interpolated between fixes, and no
  /// locale pattern here carries the sub-second part that makes it worth
  /// looking at.
  static String _clockLabel(DateTime at) {
    String pad(int value, int width) => value.toString().padLeft(width, '0');
    return '${pad(at.hour, 2)}:${pad(at.minute, 2)}:${pad(at.second, 2)}'
        '.${pad(at.millisecond, 3)}';
  }
}

class _DebugLine extends StatelessWidget {
  const _DebugLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.typography.labelSmall?.copyWith(
        color: context.palette.inkMuted,
      ),
    );
  }
}
