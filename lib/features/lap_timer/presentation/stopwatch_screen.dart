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
import '../../../services/screen/screen_providers.dart';
import '../../../services/screen/screen_wake_service.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_sheet.dart';
import '../../shell/application/upload_scheduler.dart';
import '../application/lap_crossing_detector.dart';
import '../application/lap_timer_state.dart';
import '../application/personal_best.dart';
import '../application/session_recorder.dart';
import 'session_saved_screen.dart';
import 'widgets/session_type_display.dart';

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
  Future<void> _finish({required bool autoEnded}) async {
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
    final LapTimerState ended = ref.read(sessionRecorderProvider);
    recorder.reset();

    // `canPop` as well as `mounted`: the stopwatch is normally a pushed route,
    // but it must not take the whole app down with it if it ever isn't.
    if (!navigator.canPop()) {
      unawaited(uploads.uploadNow());
      return;
    }
    // The car can leave the track with the End sheet open, and it is the
    // stopwatch that has to go, not the sheet.
    if (route != null) {
      navigator.popUntil((Route<Object?> r) => r == route);
    }

    final String? recordingId = ended.recordingId;
    if (recordingId == null || !_wasKept(ended)) {
      unawaited(uploads.uploadNow());
      navigator.pop();
      return;
    }
    // The saved screen starts the upload itself, because it reports on it.
    unawaited(
      navigator.pushReplacement(
        SessionSavedScreen.route(
          recordingId: recordingId,
          setup: widget.setup,
          bestLap: ended.bestLap,
          lapCount: ended.completedLaps,
          autoEnded: autoEnded,
        ),
      ),
    );
  }

  /// Whether there is a session to call saved. The upload queue deletes a
  /// recording with no samples, and a circuit one that never crossed the line.
  bool _wasKept(LapTimerState ended) =>
      ended.failure is! StorageFailure &&
      ended.sampleCount > 0 &&
      (!widget.setup.timesLaps || ended.currentLapNumber > 0);

  Future<void> _confirmEnd() async {
    if (_ending) return;
    final AppStrings strings = context.strings;
    final bool? confirmed = await showRlSheet<bool>(
      context: context,
      // The sheet is a page of its own and inherits nothing from this screen,
      // so it is dressed in carbon here too rather than opening a white panel
      // over a black screen at 90 mph.
      builder: (BuildContext sheetContext) => Theme(
        data: ref.read(colorSafeProvider) ? _carbonSafe : _carbon,
        child: RlSheet(
          title: strings.stopwatchEndConfirmTitle,
          message: strings.stopwatchEndConfirmBody,
          children: <Widget>[
            RlButton(
              label: strings.stopwatchEndConfirmAction,
              variant: RlButtonVariant.danger,
              onPressed: () => Navigator.of(sheetContext).pop(true),
            ),
            const SizedBox(height: AppSpacing.md),
            RlButton(
              // Not "Cancel": the driver is still driving, and the button that
              // dismisses this should name what they are about to go on doing.
              label: strings.stopwatchEndConfirmCancel,
              variant: RlButtonVariant.secondary,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _finish(autoEnded: false);
  }

  @override
  Widget build(BuildContext context) {
    // Crossing the line is the one event on this screen the driver should not
    // have to look down to notice, so it gets a haptic of its own. Fired from
    // a listener rather than the build body: the ticker rebuilds this widget
    // every frame, and a naive comparison would buzz continuously.
    ref.listen<LapTimerState>(sessionRecorderProvider, (
      LapTimerState? previous,
      LapTimerState next,
    ) {
      if (previous == null) return;
      if (next.currentLapNumber > previous.currentLapNumber) {
        AppHaptics.event();
        // Crossing out of the out lap finishes nothing.
        if (previous.currentLapNumber > 0) {
          _lapHold?.cancel();
          _lapHold = Timer(_TimerTone.flash, () {});
        }
      }
      if (previous.phase.isRecording && next.phase == LapTimerPhase.finished) {
        unawaited(_finish(autoEnded: true));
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
        data: ref.watch(colorSafeProvider) ? _carbonSafe : _carbon,
        // Carbon is near-black in either theme, so the status bar always wants
        // light icons — the app bar theme that would normally say so doesn't
        // apply to a screen with no app bar.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarBrightness: Brightness.dark,
          ),
          // A Scaffold for the Material ancestor the digits' text style comes
          // from; the fill is the layout's own, so it paints nothing itself.
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: _TimerLayout(
              setup: widget.setup,
              state: state,
              now: now,
              liveDelta: liveDelta,
              finishedLap: (_lapHold?.isActive ?? false) ? state.lastLap : null,
              personalBest: personalBest,
              showDelta: _showDelta,
              showPersonalBest: _showPersonalBest && personalBest != null,
              onToggleView: () => setState(() => _showDelta = !_showDelta),
              onToggleBest: personalBest == null
                  ? null
                  : () =>
                        setState(() => _showPersonalBest = !_showPersonalBest),
              onEnd: _confirmEnd,
            ),
          ),
        ),
      ),
    );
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

/// The whole screen, in whichever direction the phone is being held.
///
/// One layout for both orientations: the readout is sized from the space it is
/// given, and the bottom strip is a fixed-height band, so a phone turned on its
/// side hands the number the extra width and takes it off nothing.
class _TimerLayout extends StatelessWidget {
  const _TimerLayout({
    required this.setup,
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

  /// What is being driven, which decides how much of this screen there is.
  final LapTimerSetup setup;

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
    final AppPalette palette = context.palette;
    final EdgeInsets insets = MediaQuery.paddingOf(context);
    final double height = MediaQuery.sizeOf(context).height;

    final LapTime? best = showPersonalBest ? personalBest : state.bestLap;
    final LapTime? finished = finishedLap;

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

    final DateTime? sessionStart = state.sessionStartedAt;
    final bool timesLaps = setup.timesLaps;

    final Widget column = Padding(
      padding: EdgeInsets.fromLTRB(
        math.max(AppSpacing.lg, insets.left),
        insets.top,
        math.max(AppSpacing.lg, insets.right),
        math.max(AppSpacing.lg, insets.bottom),
      ),
      child: Column(
        children: <Widget>[
          if (state.failure != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            RlNotice(message: state.failure!.describe(strings)),
          ],
          Expanded(
            child: _ReadoutArea(
              setup: setup,
              state: state,
              now: now,
              liveDelta: liveDelta,
              finishedLap: finished,
              tone: tone,
              showDelta: showDelta,
              showPersonalBest: showPersonalBest,
              maxSize: math.min(math.max(56, height * 0.17), 148),
              onTap: onToggleView,
            ),
          ),
          // **Gone entirely on an untimed session, not filled with dashes.**
          // A hill climb has no last lap and no best lap, and three cells
          // saying so would be a screen apologising for a discipline the
          // driver chose on purpose.
          if (timesLaps) ...<Widget>[
            _StatStrip(
              cells: <_StripCell>[
                _StripCell(
                  label: strings.stopwatchLastLap,
                  value: state.lastLap?.shortLabel ?? _dash,
                ),
                _StripCell(
                  label: showPersonalBest
                      ? strings.stopwatchPersonalBest
                      : strings.stopwatchBestLap,
                  value: best?.shortLabel ?? _dash,
                  onTap: onToggleBest,
                ),
                _StripCell(
                  label: strings.stopwatchSessionClock,
                  value: sessionStart == null
                      ? _dash
                      : LapTime.fromMilliseconds(
                          now.difference(sessionStart).inMilliseconds,
                        ).runningClockLabel,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _EndButton(label: strings.stopwatchEndSession, onPressed: onEnd),
        ],
      ),
    );

    return AnimatedContainer(
      // Ahead-to-behind is a change of judgment, not a strobe. Crossfading the
      // fill over a beat keeps a delta hovering around zero from flickering
      // red/green at the edge of the driver's vision.
      duration: AppDurations.standard,
      curve: AppCurves.standard,
      color: tone.fill(palette),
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
  }
}

/// Stands in for a number that doesn't exist yet — an em dash, not a zero,
/// because "no lap yet" and "a lap of nothing" are different facts.
const String _dash = '—';

/// The big number, with what it is above and below it.
class _ReadoutArea extends StatelessWidget {
  const _ReadoutArea({
    required this.setup,
    required this.state,
    required this.now,
    required this.liveDelta,
    required this.finishedLap,
    required this.tone,
    required this.showDelta,
    required this.showPersonalBest,
    required this.maxSize,
    required this.onTap,
  });

  final LapTimerSetup setup;
  final LapTimerState state;
  final DateTime now;
  final Duration? liveDelta;
  final LapTime? finishedLap;
  final _TimerTone tone;
  final bool showDelta;
  final bool showPersonalBest;
  final double maxSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? title = context.typography.headlineMedium;

    if (!setup.timesLaps) return _untimed(context);

    final LapTimerPhase phase = state.phase;
    if (phase != LapTimerPhase.running) {
      final bool waiting =
          phase == LapTimerPhase.idle ||
          (phase == LapTimerPhase.awaitingFix &&
              state.gpsLink != GpsLinkState.live);
      // The out-lap is what the driver is genuinely doing once fixes arrive;
      // before that the honest thing to say is that the receiver is not there.
      return _Centred(
        children: <Widget>[
          Text(
            waiting
                ? strings.stopwatchWaitingForGps
                : strings.stopwatchOutLapTitle,
            textAlign: TextAlign.center,
            style: title?.copyWith(color: palette.ink),
          ),
          if (!waiting) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              strings.stopwatchOutLapHint,
              textAlign: TextAlign.center,
              style: context.typography.bodyLarge?.copyWith(
                color: palette.ink.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      );
    }

    final LapTime? finished = finishedLap;
    final GpsLinkState link = state.gpsLink;
    final String? status = link == GpsLinkState.lost
        ? strings.stopwatchGpsSignalLost
        : link == GpsLinkState.acquiring
        ? strings.stopwatchGpsAcquiringLong
        : null;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: _Centred(
        children: <Widget>[
          // The lap being driven, or the one whose time is on screen.
          Text(
            strings.sessionSummaryLapNumber(
              finished == null
                  ? state.currentLapNumber
                  : state.currentLapNumber - 1,
            ),
            style: context.typography.titleMedium?.copyWith(
              color: palette.ink.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          // One slot above the number, for whichever single fact needs
          // saying: the receiver is down, or a lap has just been the best.
          if (status != null)
            _StatusLine(text: status)
          else if (tone == _TimerTone.best)
            _BestBadge(label: strings.stopwatchSessionBest)
          // Blue and orange fills are alike in brightness, so the verdict
          // is also spelled out.
          else if (palette.colorSafe && tone == _TimerTone.ahead)
            _Verdict(text: strings.stopwatchFaster)
          else if (palette.colorSafe && tone == _TimerTone.behind)
            _Verdict(text: strings.stopwatchSlower),
          const SizedBox(height: AppSpacing.md),
          _GiantNumber(
            // A receiver that has gone quiet leaves a delta projected from a
            // stale fix, which would be a number with nothing behind it.
            readout: finished == null
                ? _readout(suppress: link == GpsLinkState.lost)
                : _lapReadout(finished),
            color: palette.ink,
            maxSize: maxSize,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            finished != null
                ? strings.stopwatchLastLap
                : showDelta
                ? (showPersonalBest
                      ? strings.stopwatchGapToBest
                      : strings.stopwatchGapToSessionBest)
                : strings.stopwatchCurrentLap,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.ink.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _PredictedLap(
            // Nothing new is known once the receiver goes quiet.
            lap: link == GpsLinkState.lost ? null : state.predictedLap,
          ),
        ],
      ),
    );
  }

  /// With the one number an untimed session actually has.
  ///
  /// **Not a stopwatch with the interesting parts missing.** There is no
  /// delta, no reference and no verdict here, so there is no tone and nothing
  /// to tap through. What is left is the discipline the driver chose and how
  /// long they have been driving it, at the size the delta would have had.
  Widget _untimed(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DateTime? start = state.sessionStartedAt;
    final int elapsedMs = start == null
        ? 0
        : now.difference(start).inMilliseconds;
    final LapTime elapsed = LapTime.fromMilliseconds(
      elapsedMs < 0 ? 0 : elapsedMs,
    );

    // The clock runs from Start whether or not anything is being recorded, so
    // without this a drive with no fixes looks exactly like a good one.
    final String? status = switch (state.gpsLink) {
      GpsLinkState.live => null,
      GpsLinkState.lost => strings.stopwatchGpsSignalLost,
      GpsLinkState.acquiring => strings.stopwatchWaitingForGps,
    };

    return _Centred(
      children: <Widget>[
        if (status != null) ...<Widget>[
          _StatusLine(text: status),
          const SizedBox(height: AppSpacing.sm),
        ],
        Text(
          setup.sessionType.label(strings),
          style: context.typography.titleMedium?.copyWith(
            color: palette.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _GiantNumber(
          readout: _Readout(
            value: start == null ? _dash : elapsed.runningClockLabel,
            // The clock only grows, so the template is the widest it will
            // plausibly reach in a session rather than what it reads now —
            // otherwise the digits would shrink a step on every hour.
            template: '0:00:00',
          ),
          color: palette.ink,
          maxSize: maxSize,
        ),
      ],
    );
  }

  _Readout _readout({required bool suppress}) {
    final DateTime? lapStart = state.currentLapStartedAt;

    if (showDelta) {
      final Duration? delta = (lapStart == null || suppress) ? null : liveDelta;
      // The template is the widest delta of this magnitude, so the digits
      // keep one size as the gap breathes either side of zero.
      if (delta == null) {
        return const _Readout(value: _dash, template: '+0.00');
      }
      // Rounded before the sign is chosen, so a hair ahead isn't "−0.00".
      final int hundredths = (delta.inMilliseconds / 10).round();
      final String sign = hundredths < 0 ? '−' : '+';
      return _Readout(
        value: '$sign${(hundredths.abs() / 100).toStringAsFixed(2)}',
        template: '+0.00',
      );
    }

    if (lapStart == null) {
      return const _Readout(value: _dash, template: '0:00.00');
    }

    final int elapsedMs = now.difference(lapStart).inMilliseconds;
    return _lapReadout(LapTime.fromMilliseconds(elapsedMs < 0 ? 0 : elapsedMs));
  }

  /// Under a minute a kart lap gets the width back that "0:" would have cost
  /// it; over one, the size settles again for the rest of the lap.
  static _Readout _lapReadout(LapTime lap) => _Readout(
    value: lap.shortLabel,
    template: lap.isUnderMinute ? '00.00' : '0:00.00',
  );
}

class _Centred extends StatelessWidget {
  const _Centred({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Sits above the middle: the thumb-reach strip below is heavy, and a number
    // centred on the free space reads as sagging toward it.
    return Align(
      alignment: const Alignment(0, -0.2),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// The time this lap is on course for, under whichever readout is up.
///
/// Always there while a lap is running, with a dash until there is something to
/// predict from, so the number above it never moves.
class _PredictedLap extends StatelessWidget {
  const _PredictedLap({required this.lap});

  final LapTime? lap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          context.strings.stopwatchPredictedLap,
          style: context.typography.titleMedium?.copyWith(
            color: palette.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          lap?.tenthsLabel ?? _dash,
          style: AppTypography.numeric(size: 34, color: palette.ink),
        ),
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
class _StripCell {
  const _StripCell({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// Last lap, best lap, session clock: three numbers read in the pits, on a
/// band darker than the fill so they sit on it rather than compete with it.
class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.cells});

  final List<_StripCell> cells;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<Widget> row = <Widget>[];
    for (int i = 0; i < cells.length; i++) {
      if (i > 0) {
        row.add(
          ColoredBox(
            color: palette.ink.withValues(alpha: 0.12),
            child: const SizedBox(width: 1, height: double.infinity),
          ),
        );
      }
      row.add(Expanded(child: _StripTile(cell: cells[i])));
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas.withValues(alpha: 0.2),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
        child: SizedBox(height: 76, child: Row(children: row)),
      ),
    );
  }
}

class _StripTile extends StatelessWidget {
  const _StripTile({required this.cell});

  final _StripCell cell;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        // Scales down rather than ellipsing: a lap time with its last digit cut
        // off is worse than one set a point smaller.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            cell.value,
            maxLines: 1,
            style: AppTypography.numeric(size: 22, color: palette.ink),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          cell.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodySmall?.copyWith(
            color: palette.ink.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
    final VoidCallback? tap = cell.onTap;
    if (tap == null) return content;
    return RlPressable(
      onPressed: tap,
      semanticLabel: '${cell.label} ${cell.value}',
      child: content,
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
          color: palette.ink.withValues(alpha: 0.2),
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
