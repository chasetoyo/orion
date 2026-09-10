import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_haptics.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/screen/screen_providers.dart';
import '../../../services/screen/screen_wake_service.dart';
import '../../../widgets/rl_backdrop.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_sheet.dart';
import '../../shell/application/upload_scheduler.dart';
import '../application/lap_crossing_detector.dart';
import '../application/lap_timer_state.dart';
import '../application/personal_best.dart';
import '../application/session_recorder.dart';
import 'widgets/session_type_display.dart';

/// The running session, full screen.
///
/// No app bar, no tab bar, no back gesture — the only way out is Stop,
/// confirmed. Carbon in either theme, because this screen is read through a
/// windscreen at speed and a light page is a mirror; the only colour on it is
/// the verdict behind the number.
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

  /// Recomputed from wall time on every tick, so this doesn't hold — and
  /// can't drift from — anything the recorder itself owns.
  late final Ticker _ticker;

  /// Tapping the big readout swaps it between the live delta and the
  /// current lap's own elapsed time.
  bool _showDelta = true;

  /// Tapping the best tile swaps the session's best for the all-time best
  /// here. Display only: the delta is measured against the lap just driven,
  /// which is the only reference the recorder holds a trace for.
  bool _showPersonalBest = false;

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
    _ticker.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    _screenWake.disable();
    super.dispose();
  }

  /// Guards against a second teardown once one is already under way —
  /// whether that is a second tap of Stop, or [_handleAutoEnd] racing it.
  ///
  /// Ending is not instantaneous — it flushes buffered samples and closes the
  /// recording — and the button stays on screen throughout. Two taps used to
  /// mean two teardowns and two pops, the second of which had no route left to
  /// take and brought the app down with it.
  bool _ending = false;

  /// Leaves the screen when the recorder stops itself — the car left the
  /// track's bounds for good — rather than from the driver pressing Stop.
  ///
  /// Without this, [LapTimerPhase.finished] had no listener at all: the
  /// readout went blank (`SizedBox.shrink()`) and the driver was stranded on
  /// a screen `PopScope` had already told not to accept a back gesture,
  /// nothing was ever reset, and nothing tried to upload. Stop already
  /// happened by the time this runs — [SessionRecorder._onFix] called it
  /// before setting the phase — so this only does what [_confirmEnd] does
  /// after its own `stop()` completes: reset, try an upload, leave.
  void _handleAutoEnd() {
    if (_ending) return;
    _ending = true;

    ref.read(sessionRecorderProvider.notifier).reset();
    unawaited(ref.read(uploadSchedulerProvider.notifier).uploadNow());

    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  Future<void> _confirmEnd() async {
    if (_ending) return;
    final AppStrings strings = context.strings;
    // Captured before any await: after the teardown this element may be on its
    // way out, and `Navigator.of(context)` would be looking up a dead tree.
    final NavigatorState navigator = Navigator.of(context);
    final bool? confirmed = await showRlSheet<bool>(
      context: context,
      // The sheet is a page of its own and inherits nothing from this screen,
      // so it is dressed in carbon here too rather than opening a white panel
      // over a black screen at 90 mph.
      builder: (BuildContext sheetContext) => Theme(
        data: _carbon,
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
    if (confirmed != true) return;

    // Set after the sheet, not before: a driver who cancels must be able to
    // press Stop again.
    _ending = true;

    await ref.read(sessionRecorderProvider.notifier).stop();
    ref.read(sessionRecorderProvider.notifier).reset();

    // Try immediately rather than waiting for a scheduled trigger. Plenty of
    // tracks have signal in the paddock, and a session that uploads before the
    // driver has taken their helmet off never needs explaining. Unawaited: the
    // upload is minutes of work and nothing here should block on it.
    unawaited(ref.read(uploadSchedulerProvider.notifier).uploadNow());

    // `canPop` as well as `mounted`: the stopwatch is normally a pushed route,
    // but it must not take the whole app down with it if it ever isn't.
    if (mounted && navigator.canPop()) navigator.pop();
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
      }
      if (previous.phase.isRecording && next.phase == LapTimerPhase.finished) {
        _handleAutoEnd();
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
    final EdgeInsets systemInsets = MediaQuery.paddingOf(context);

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
        data: _carbon,
        // Carbon is near-black in either theme, so the status bar always wants
        // light icons — the app bar theme that would normally say so doesn't
        // apply to a screen with no app bar.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarBrightness: Brightness.dark,
          ),
          child: RlBackdrop(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              // Near edge to edge: the page margin every other screen keeps
              // was costing the number the width it is read at, so all that is
              // left is a hair's breadth all round — enough that a rounded
              // corner takes it off the border rather than off a digit.
              //
              // The status bar is dodged in full. The sides are not: a
              // landscape phone reports the whole notch there, forty-odd
              // points of it, and surrendering that much of the width on both
              // edges is what a driver reads as a fat border. It is capped
              // instead — see [_sideInset]. The bottom stays unpadded, because
              // the home indicator is a thin strip over the Stop button's own
              // padding and it swallows swipes rather than taps.
              body: SafeArea(
                left: false,
                right: false,
                bottom: false,
                child: Padding(
                  // Bottom heavier than top: the foot row is lifted clear
                  // of the home indicator's strip so the four supporting
                  // numbers sit as a group around the readout rather than one
                  // pair of them being pushed onto the screen's edge.
                  padding: const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.lg,
                  ),
                  child: _TimerLayout(
                    setup: widget.setup,
                    // Carried down rather than applied here, because the
                    // readout's wash is the one thing on this screen that must
                    // reach the glass: a colour that says "you are up" stops
                    // reading as the screen's state the moment it is a panel
                    // with a border. Everything else on the column takes the
                    // inset; the wash takes none and pads its own text back in.
                    sides: EdgeInsets.only(
                      left: _sideInset(systemInsets.left),
                      right: _sideInset(systemInsets.right),
                    ),
                    state: state,
                    now: now,
                    liveDelta: liveDelta,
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
          ),
        ),
      ),
    );
  }
}

/// Which way the lap is going, and with it the colour of the readout.
///
/// Deliberately independent of which readout the driver has chosen. The
/// colour answers "am I up or down", the digits answer "by how much" or "how
/// long has this lap taken" — swapping the second question must not silence
/// the first, which is the one they can read without looking.
/// How far in from a side edge the layout starts.
///
/// The hairline border, widened toward the system's own inset but capped well
/// short of it. A landscape cutout is reported as the full forty-odd points,
/// which is more width than this screen can afford to lose — and it does not
/// need to: the notch sits against the middle of that edge, where the only
/// thing beside it is the readout, which is centred and nowhere near it. The
/// cap clears the rounded corners, which is what actually clips the tiles
/// above and below.
double _sideInset(double system) =>
    math.max(AppSpacing.sm, math.min(system, AppSpacing.lg));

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

  /// How long a new session best holds the screen. Long enough to register in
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
    DateTime now,
    Duration? liveDelta, {
    required bool useAllTimeBest,
  }) {
    final DateTime? bestSetAt = state.sessionBestSetAt;
    if (!useAllTimeBest &&
        bestSetAt != null &&
        now.difference(bestSetAt) < flash) {
      return best;
    }

    final Duration? delta = liveDelta;
    if (state.phase != LapTimerPhase.running || delta == null) return neutral;
    if (delta.abs() < band) return neutral;
    return delta.isNegative ? ahead : behind;
  }

  Color ink(AppPalette palette) => switch (this) {
    ahead => palette.success,
    behind => palette.danger,
    // The mini-sector purple, used here for the one thing it means: nothing
    // has been quicker.
    best => palette.best,
    neutral => palette.inkFaint,
  };

  /// The wash behind the readout. The same hue as the digits, at the strength
  /// where it registers in peripheral vision without competing with them.
  Color wash(AppPalette palette) => ink(palette).withValues(
    // The flash is the one tone that should arrive rather than tint.
    alpha: switch (this) {
      neutral => 0.08,
      best => 0.26,
      ahead || behind => 0.14,
    },
  );
}

/// The whole screen, in whichever direction the phone is being held.
///
/// One layout for both: every size on it is a fraction of the viewport height
/// with a floor and a ceiling, so a cradled phone turned on its side gives the
/// number the extra width and takes it off nothing.
class _TimerLayout extends StatelessWidget {
  const _TimerLayout({
    required this.setup,
    required this.sides,
    required this.state,
    required this.now,
    required this.liveDelta,
    required this.personalBest,
    required this.showDelta,
    required this.showPersonalBest,
    required this.onToggleView,
    required this.onToggleBest,
    required this.onEnd,
  });

  /// What is being driven, which decides how much of this screen there is.
  final LapTimerSetup setup;

  /// The screen's side border — see [_sideInset]. Applied per row, so the
  /// readout between them can run edge to edge.
  final EdgeInsets sides;

  final LapTimerState state;
  final DateTime now;

  /// The delta against whichever reference [showPersonalBest] names,
  /// projected forward from the last fix — see `_ReadoutArea.liveDelta`.
  final Duration? liveDelta;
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
    final _Metrics metrics = _Metrics.of(context);

    final Widget? notice = state.failure == null
        ? null
        : RlNotice(message: state.failure!.describe(strings));

    // The last lap turns green when it is the one to beat. That is the whole
    // celebration — a screen that flashed at the driver mid-corner is a screen
    // they look at instead of the corner.
    final bool lastIsBest =
        state.lastLap != null && state.lastLap == state.bestLap;

    final LapTime? best = showPersonalBest ? personalBest : state.bestLap;
    final Color bestTone = showPersonalBest ? palette.best : palette.success;

    final DateTime? sessionStart = state.sessionStartedAt;
    final bool timesLaps = setup.timesLaps;

    final Widget column = Column(
      children: <Widget>[
        // Both of these are exception traffic: in a session where the hardware
        // behaves, neither is on screen and the layout is exactly the three
        // rows it was designed as.
        if (notice != null) ...<Widget>[
          // The page has no gutter of its own any more, so anything that isn't
          // a tile brings its own.
          Padding(
            padding:
                sides + const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: notice,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Padding(
          padding: sides,
          child: _GpsRow(state: state),
        ),
        // **Gone entirely on an untimed session, not filled with dashes.**
        // A hill climb has no last lap and no best lap, and two tiles saying
        // so would be a screen apologising for a discipline the driver chose
        // on purpose. The readout takes the height instead.
        if (timesLaps)
          Padding(
            padding: sides,
            child: SizedBox(
              height: metrics.rowHeight,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _StatTile(
                      label: strings.stopwatchLastLap,
                      value: state.lastLap?.shortLabel ?? _dash,
                      valueSize: metrics.statSize,
                      tone: lastIsBest ? palette.success : palette.ink,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(
                      label: showPersonalBest
                          ? strings.stopwatchPersonalBest
                          : strings.stopwatchSessionBest,
                      value: best?.shortLabel ?? _dash,
                      // Against the right edge, like the total below it. The four
                      // supporting numbers then sit on two margins rather than
                      // four, and the eye running down the screen finds the pair
                      // on each side without hunting across the middle.
                      alignEnd: true,
                      valueSize: metrics.statSize,
                      tone: bestTone,
                      labelTone: bestTone,
                      onTap: onToggleBest,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: _ReadoutArea(
            setup: setup,
            sides: sides,
            state: state,
            now: now,
            liveDelta: liveDelta,
            useAllTimeBest: showPersonalBest,
            showDelta: showDelta,
            metrics: metrics,
            onTap: onToggleView,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: sides,
          child: SizedBox(
            height: metrics.rowHeight,
            child: Row(
              children: <Widget>[
                // **Nothing flanks Stop on an untimed session.** A lap counter
                // reads 0 all afternoon, and the elapsed clock is already the
                // readout above, so both tiles would be saying something the
                // driver either knows or doesn't need. The space is held
                // rather than reclaimed: Stop stays in the middle of the row,
                // where a hand already knows to find it.
                if (!timesLaps) ...<Widget>[
                  const Expanded(child: SizedBox.shrink()),
                  _StopButton(
                    label: strings.stopwatchStop,
                    width: metrics.stopWidth,
                    onPressed: onEnd,
                  ),
                  const Expanded(child: SizedBox.shrink()),
                ] else ...<Widget>[
                  Expanded(
                    child: _StatTile(
                      label: strings.stopwatchLap,
                      value: state.currentLapNumber.toString(),
                      valueSize: metrics.footSize,
                      labelSize: _Metrics.footLabelSize,
                      tone: palette.ink,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _StopButton(
                    label: strings.stopwatchStop,
                    width: metrics.stopWidth,
                    onPressed: onEnd,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(
                      label: strings.stopwatchTotal,
                      // Anchored to the right edge, so the pair of numbers
                      // either side of Stop reads as a pair rather than as two
                      // things that happen to be on the same row.
                      alignEnd: true,
                      value: sessionStart == null
                          ? _dash
                          : LapTime.fromMilliseconds(
                              now.difference(sessionStart).inMilliseconds,
                            ).runningClockLabel,
                      valueSize: metrics.footSize,
                      labelSize: _Metrics.footLabelSize,
                      tone: palette.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    if (!kDebugMode) return column;
    // Laid over the screen rather than above it: the panel is scaffolding for
    // whoever is debugging the crossing detector, and it must not move the
    // layout it is being used to judge.
    return Stack(
      children: <Widget>[
        column,
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: IgnorePointer(child: _CrossingDebugPanel(state: state)),
        ),
      ],
    );
  }
}

/// Stands in for a number that doesn't exist yet — an em dash, not a zero,
/// because "no lap yet" and "a lap of nothing" are different facts.
const String _dash = '—';

/// The sizes the screen is built from, resolved once against the viewport.
///
/// The design is specified in viewport-height fractions with a floor and a
/// ceiling on each — the same number reads as a heading on a small phone and
/// as a caption on a tablet otherwise.
@immutable
class _Metrics {
  const _Metrics({
    required this.rowHeight,
    required this.statSize,
    required this.footSize,
    required this.readoutLabelSize,
    required this.readoutMax,
    required this.stopWidth,
  });

  factory _Metrics.of(BuildContext context) {
    final double height = MediaQuery.sizeOf(context).height;
    double band(double min, double fraction, double max) =>
        math.min(math.max(min, height * fraction), max);

    return _Metrics(
      rowHeight: band(62, 0.095, 88),
      statSize: band(27, 0.056, 40),
      footSize: band(25, 0.047, 34),
      readoutLabelSize: band(12, 0.022, 15),
      readoutMax: band(56, 0.17, 148),
      stopWidth: band(80, 0.13, 110),
    );
  }

  /// The two bottom tiles sit a point under the top ones — they are read in
  /// the pits, not at speed.
  static const double footLabelSize = 11;

  final double rowHeight;
  final double statSize;
  final double footSize;
  final double readoutLabelSize;
  final double readoutMax;
  final double stopWidth;
}

/// Says the receiver has gone quiet, and only then.
///
/// Silent while fixes are arriving — which is nearly always, because the
/// pre-flight check would not have let the session start otherwise. A driver
/// glancing at this screen at 90 mph should never have to read a label that
/// says everything is fine, so a healthy link collapses this to nothing and
/// the design's top row is the top row.
///
/// The OBD adapter deliberately gets no pill of its own here. Engine data
/// rides along with a lap timer and never affects one; an adapter that has
/// dropped is worth knowing about in the pits, not worth a chip on the screen
/// the driver is reading at speed. The session records the gap either way.
class _GpsRow extends StatelessWidget {
  const _GpsRow({required this.state});

  final LapTimerState state;

  @override
  Widget build(BuildContext context) {
    if (state.gpsLink == GpsLinkState.live) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(children: <Widget>[_GpsPill(state: state.gpsLink)]),
    );
  }
}

/// One supporting number: its name above it, small, and the value under it.
///
/// The label leads because these are read cold — a driver back in the pits
/// scanning for the best lap finds it by its name, not by its magnitude.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.valueSize,
    required this.tone,
    this.labelSize,
    this.labelTone,
    this.alignEnd = false,
    this.onTap,
  });

  final String label;
  final String value;
  final double valueSize;

  /// The value's colour. Always passed: on this screen it is a verdict, never
  /// a default.
  final Color tone;

  final double? labelSize;

  /// Tints the label too, where the pair is one statement — the best lap,
  /// green for the session's or purple for the driver's own.
  final Color? labelTone;

  /// Sets the tile against the right edge instead of the left.
  final bool alignEnd;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(
      // Wider than the rhythm elsewhere: the page itself is down to a
      // hairline so the readout can have the width, which leaves this padding
      // as the only thing between a supporting number and the glass.
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.labelSmall?.copyWith(
              fontSize: labelSize,
              color: labelTone,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          // Scales down rather than ellipsing: a lap time with its last digit
          // cut off is worse than one set a point or two smaller. Flexible as
          // well as fitted, so a short row on a small phone takes the size off
          // the number instead of overflowing the tile.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignEnd
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: AppTypography.numeric(
                  size: valueSize,
                  color: tone,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final VoidCallback? tap = onTap;
    if (tap == null) return content;
    return RlPressable(
      onPressed: tap,
      semanticLabel: '$label $value',
      child: content,
    );
  }
}

/// The one way out, and sized to be found without looking for it.
///
/// A neutral fill with red type rather than a red button: solid red at the
/// bottom of the screen competes with the readout for exactly the glance the
/// readout exists to catch, and the driver is not looking for this control
/// until they have already decided to use it.
class _StopButton extends StatelessWidget {
  const _StopButton({
    required this.label,
    required this.width,
    required this.onPressed,
  });

  final String label;
  final double width;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onPressed,
      feedback: RlPressFeedback.action,
      semanticLabel: label,
      child: Container(
        width: width,
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.stop_rounded, size: 64, color: palette.danger),
          ],
        ),
      ),
    );
  }
}

/// One enormous number, on the wash that says which way it is going.
class _ReadoutArea extends StatelessWidget {
  const _ReadoutArea({
    required this.setup,
    required this.sides,
    required this.state,
    required this.now,
    required this.liveDelta,
    required this.useAllTimeBest,
    required this.showDelta,
    required this.metrics,
    required this.onTap,
  });

  final LapTimerSetup setup;

  /// The border the rest of the column keeps. The wash ignores it and reaches
  /// the glass; the digits inside take it, so the number is no closer to the
  /// edge than the numbers above and below it.
  final EdgeInsets sides;

  final LapTimerState state;
  final DateTime now;

  /// The delta against whichever reference [useAllTimeBest] names, projected
  /// forward from the last fix by [SessionRecorder.projectedDelta] so it
  /// moves every frame rather than once a second.
  final Duration? liveDelta;
  final bool useAllTimeBest;
  final bool showDelta;
  final _Metrics metrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!setup.timesLaps) return _untimed(context);

    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final _TimerTone tone = _TimerTone.of(
      state,
      now,
      liveDelta,
      useAllTimeBest: useAllTimeBest,
    );
    final Color ink = tone.ink(palette);

    final bool running = state.phase == LapTimerPhase.running;

    final Widget content = switch (state.phase) {
      LapTimerPhase.idle || LapTimerPhase.finished => const SizedBox.shrink(),
      // No "waiting for GPS" here any more. The pre-flight check will not
      // release the start button until fixes are actually arriving, so a
      // session that has just opened is a session on a live receiver — and the
      // out-lap is what the driver is genuinely doing. If the source does drop,
      // the pill above says so, which is a fact about the hardware rather than
      // a screen that refuses to show the driver anything.
      LapTimerPhase.awaitingFix ||
      LapTimerPhase.armed => _Caption(text: strings.stopwatchOutLap),
      LapTimerPhase.running => _GiantNumber(
        readout: _readout(),
        color: ink,
        maxSize: metrics.readoutMax,
      ),
    };

    return GestureDetector(
      onTap: running ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        // Ahead-to-behind is a change of judgment, not a strobe. Crossfading
        // the wash over a beat keeps a delta hovering around zero from
        // flickering red/green at the edge of the driver's vision.
        duration: AppDurations.standard,
        curve: AppCurves.standard,
        color: tone.wash(palette),
        alignment: Alignment.center,
        padding: sides,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (running) ...<Widget>[
              Text(
                (showDelta
                        ? strings.stopwatchDelta
                        : strings.stopwatchCurrentLap)
                    .toUpperCase(),
                style: context.typography.labelSmall?.copyWith(
                  fontSize: metrics.readoutLabelSize,
                  // Most of the way to the tone, but not all: the label is not
                  // the verdict, it names which verdict is being shown.
                  color: Color.lerp(palette.inkFaint, ink, 0.8),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Flexible(child: content),
          ],
        ),
      ),
    );
  }

  /// The same area, with the one number an untimed session actually has.
  ///
  /// **Not a stopwatch with the interesting parts missing.** There is no
  /// delta, no reference and no verdict here, so there is no wash and nothing
  /// to tap through — the tone would be claiming a judgment nothing made. What
  /// is left is the discipline the driver chose and how long they have been
  /// driving it, at the size the delta would have had, because on this screen
  /// the big number is the whole point and a free drive still has one.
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

    return Container(
      alignment: Alignment.center,
      padding: sides,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            setup.sessionType.label(strings).toUpperCase(),
            style: context.typography.labelSmall?.copyWith(
              fontSize: metrics.readoutLabelSize,
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Flexible(
            child: _GiantNumber(
              readout: _Readout(
                value: start == null ? _dash : elapsed.runningClockLabel,
                // The clock only grows, so the template is the widest it will
                // plausibly reach in a session rather than what it reads now —
                // otherwise the digits would shrink a step on every hour.
                template: '0:00:00',
              ),
              color: palette.ink,
              maxSize: metrics.readoutMax,
            ),
          ),
        ],
      ),
    );
  }

  _Readout _readout() {
    final DateTime? lapStart = state.currentLapStartedAt;

    if (showDelta) {
      final Duration? delta = lapStart == null ? null : liveDelta;
      // The template is what the *widest* delta of this magnitude would be, so
      // the digits keep one size as the gap breathes either side of zero.
      if (delta == null) {
        return const _Readout(value: _dash, template: '+00.00');
      }
      return _Readout(
        value: LapTime.fromMilliseconds(
          delta.inMilliseconds,
        ).deltaLabel(const LapTime.zero()),
        template: '+00.00',
      );
    }

    if (lapStart == null) {
      return const _Readout(value: _dash, template: '0:00.00');
    }

    final int elapsedMs = now.difference(lapStart).inMilliseconds;
    final LapTime elapsed = LapTime.fromMilliseconds(
      elapsedMs < 0 ? 0 : elapsedMs,
    );
    // Under a minute a kart lap gets the width back that "0:" would have
    // cost it; over one, the size settles again for the rest of the lap.
    return _Readout(
      value: elapsed.shortLabel,
      template: elapsed.isUnderMinute ? '00.00' : '0:00.00',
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
          template: readout.template,
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight,
        );
        return Text(readout.value, maxLines: 1, style: _style(size, color));
      },
    );
  }

  static TextStyle _style(double size, Color color) =>
      AppTypography.numeric(size: size, color: color, weight: FontWeight.w800);

  double _sizeFor({
    required String template,
    required double maxWidth,
    required double maxHeight,
  }) {
    const double probe = 100;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: template,
        style: _style(probe, const Color(0xFF000000)),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double byWidth = painter.width <= 0
        ? maxSize
        : probe * maxWidth / painter.width;
    return math.min(math.min(byWidth, maxHeight * _heightAllowance), maxSize);
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.typography.titleLarge?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );
  }
}

/// Says the receiver has gone quiet, and only then.
class _GpsPill extends StatelessWidget {
  const _GpsPill({required this.state});

  final GpsLinkState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final (String label, Color tone, IconData icon) = switch (state) {
      GpsLinkState.acquiring => (
        strings.stopwatchGpsAcquiring,
        palette.linkPending,
        Icons.satellite_alt_rounded,
      ),
      // Never rendered — the caller hides the pill when the link is live.
      GpsLinkState.live || GpsLinkState.lost => (
        strings.stopwatchGpsLost,
        palette.linkDown,
        Icons.satellite_alt_outlined,
      ),
    };

    return RlChip.status(label: label, tone: tone, icon: icon);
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
