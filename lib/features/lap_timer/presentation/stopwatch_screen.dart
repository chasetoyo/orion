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
import '../../../services/obd/obd_collector.dart';
import '../../../services/screen/screen_providers.dart';
import '../../../services/screen/screen_wake_service.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_sheet.dart';
import '../../shell/application/upload_scheduler.dart';
import '../application/lap_crossing_detector.dart';
import '../application/lap_timer_state.dart';
import '../application/session_recorder.dart';

/// The running session, full screen.
///
/// No app bar, no tab bar, no back gesture — the only way out is [End],
/// confirmed. A glance at the colour is the whole interface: everything else
/// is secondary to "am I ahead or behind, right now".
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
  /// Recomputed from wall time on every tick, so this doesn't hold — and
  /// can't drift from — anything the recorder itself owns.
  late final Ticker _ticker;

  /// Tapping the big readout swaps it between the live delta and the
  /// current lap's own elapsed time.
  bool _showDelta = true;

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

  /// Guards against a second End while the first is still finishing.
  ///
  /// Ending is not instantaneous — it flushes buffered samples and closes the
  /// recording — and the button stays on screen throughout. Two taps used to
  /// mean two teardowns and two pops, the second of which had no route left to
  /// take and brought the app down with it.
  bool _ending = false;

  Future<void> _confirmEnd() async {
    if (_ending) return;
    final AppStrings strings = context.strings;
    // Captured before any await: after the teardown this element may be on its
    // way out, and `Navigator.of(context)` would be looking up a dead tree.
    final NavigatorState navigator = Navigator.of(context);
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.stopwatchEndConfirmTitle,
      message: strings.stopwatchEndConfirmBody,
      confirmLabel: strings.stopwatchEndConfirmAction,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true) return;

    // Set after the sheet, not before: a driver who cancels must be able to
    // press End again.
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
    final AppPalette palette = context.palette;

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
    });

    final LapTimerState state = ref.watch(sessionRecorderProvider);
    final DateTime now = DateTime.now().toUtc();

    final _TimerTone tone = _toneFor(state, now);
    final Color background = switch (tone) {
      _TimerTone.ahead => palette.timerAhead,
      _TimerTone.behind => palette.timerBehind,
      _TimerTone.best => palette.timerBest,
      _TimerTone.neutral => palette.timerNeutral,
    };

    return PopScope(
      // The only exit is the confirmed End button — an accidental system
      // back gesture must not silently drop a running session.
      canPop: false,
      child: AnimatedContainer(
        // Ahead-to-behind is a change of judgment, not a strobe. Crossfading
        // the full-bleed fill over a beat keeps a delta hovering around zero
        // from flickering red/green at the edge of the driver's vision.
        duration: AppDurations.standard,
        curve: AppCurves.standard,
        color: background,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
                vertical: AppSpacing.md,
              ),
              child: _TimerLayout(
                state: state,
                now: now,
                showDelta: _showDelta,
                onToggle: () => setState(() => _showDelta = !_showDelta),
                onEnd: _confirmEnd,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The fill, and with it the whole screen's verdict.
  ///
  /// Deliberately independent of which readout the driver has chosen. The
  /// colour answers "am I up or down", the digits answer "by how much" or
  /// "how long has this lap taken" — swapping the second question must not
  /// silence the first, which is the one they can read without looking.
  _TimerTone _toneFor(LapTimerState state, DateTime now) {
    // A best lap flashes for a few seconds after it's set, regardless of
    // what the ongoing comparison says — the moment is worth calling out on
    // its own.
    final DateTime? bestSetAt = state.sessionBestSetAt;
    if (bestSetAt != null && now.difference(bestSetAt) < _bestFlashDuration) {
      return _TimerTone.best;
    }

    final Duration? delta = state.liveDelta;
    if (state.phase != LapTimerPhase.running || delta == null) {
      return _TimerTone.neutral;
    }
    if (delta.isNegative) return _TimerTone.ahead;
    if (delta > Duration.zero) return _TimerTone.behind;
    return _TimerTone.neutral;
  }

  static const Duration _bestFlashDuration = Duration(seconds: 3);
}

enum _TimerTone { ahead, behind, best, neutral }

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
        AppSpacing.gutter,
        AppSpacing.sm,
        AppSpacing.gutter,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.onTimer.withValues(alpha: crossed ? 0.32 : 0.12),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            distance,
            style: AppTypography.numeric(size: 18, color: palette.onTimer),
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
        color: context.palette.onTimer.withValues(alpha: 0.8),
      ),
    );
  }
}

/// Arranges the four things on this screen, in whichever direction the phone
/// is being held.
///
/// A cradled phone is as often landscape as portrait, and the portrait stack
/// squeezed into 390pt of height left the readout smaller than the stat strip
/// under it. Landscape gives the number the whole left of the screen and puts
/// everything the driver only reads in the pits down one narrow column.
class _TimerLayout extends StatelessWidget {
  const _TimerLayout({
    required this.state,
    required this.now,
    required this.showDelta,
    required this.onToggle,
    required this.onEnd,
  });

  /// Enough for two stacked readouts and the End button without wrapping,
  /// and no more — every point here comes off the number.
  static const double _sideColumn = 168;

  final LapTimerState state;
  final DateTime now;
  final bool showDelta;
  final VoidCallback onToggle;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final Widget readout = _ReadoutArea(
      state: state,
      now: now,
      showDelta: showDelta,
      onTap: onToggle,
    );
    final Widget header = _HeaderRow(state: state);
    final Widget end = _EndButton(
      label: strings.stopwatchEnd,
      onPressed: onEnd,
    );

    final Widget? notice = state.failure == null
        ? null
        : RlNotice(message: state.failure!.describe(strings));

    if (isLandscape) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Column(
              children: <Widget>[
                if (kDebugMode) _CrossingDebugPanel(state: state),
                if (notice != null) ...<Widget>[
                  notice,
                  const SizedBox(height: AppSpacing.sm),
                ],
                header,
                Expanded(child: readout),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(
            width: _sideColumn,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _Stats(state: state, now: now, stacked: true),
                ),
                end,
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: <Widget>[
        if (kDebugMode) _CrossingDebugPanel(state: state),
        if (notice != null) ...<Widget>[
          notice,
          const SizedBox(height: AppSpacing.sm),
        ],
        header,
        Expanded(child: readout),
        _Stats(state: state, now: now, stacked: false),
        const SizedBox(height: AppSpacing.lg),
        end,
      ],
    );
  }
}

/// The quiet strip above the number: which lap this is, and anything wrong
/// with the hardware.
///
/// Both are things the driver wants available without going looking, and
/// neither may compete with the readout — so the lap number is set at the
/// weight of a label rather than of a time, and the pills only appear when
/// they have bad news.
class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.state});

  final LapTimerState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Row(
      children: <Widget>[
        Text(
          strings.sessionSummaryLapNumber(state.currentLapNumber),
          style: context.typography.titleMedium?.copyWith(
            color: palette.onTimer.withValues(alpha: 0.75),
          ),
        ),
        const Spacer(),
        if (state.gpsLink != GpsLinkState.live) ...<Widget>[
          _GpsPill(state: state.gpsLink),
          const SizedBox(width: AppSpacing.sm),
        ],
        if (state.obdLink != ObdLinkState.off) _ObdPill(state: state.obdLink),
      ],
    );
  }
}

/// One enormous number, and nothing else.
class _ReadoutArea extends StatelessWidget {
  const _ReadoutArea({
    required this.state,
    required this.now,
    required this.showDelta,
    required this.onTap,
  });

  final LapTimerState state;
  final DateTime now;
  final bool showDelta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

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
      LapTimerPhase.running => _GiantNumber(readout: _readout()),
    };

    return GestureDetector(
      onTap: state.phase == LapTimerPhase.running ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Center(child: content),
    );
  }

  _Readout _readout() {
    final DateTime? lapStart = state.currentLapStartedAt;

    if (showDelta) {
      final Duration? delta = lapStart == null ? null : state.liveDelta;
      // The template is what the *widest* delta of this magnitude would be, so
      // the digits keep one size as the gap breathes either side of zero.
      if (delta == null) return const _Readout(value: '—', template: '+00.00');
      return _Readout(
        value: LapTime.fromMilliseconds(
          delta.inMilliseconds,
        ).deltaLabel(const LapTime.zero()),
        template: '+00.00',
      );
    }

    if (lapStart == null) {
      return const _Readout(value: '—', template: '0:00.00');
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
  const _GiantNumber({required this.readout});

  /// The largest this is ever allowed to get. Past about here a tablet stops
  /// reading as a number and starts reading as a texture.
  static const double _maxSize = 260;

  /// Leaves room for the ascenders and descenders that a line height of 1.0
  /// lets paint outside the text box.
  static const double _heightAllowance = 0.88;

  final _Readout readout;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double size = _sizeFor(
          template: readout.template,
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight,
        );
        return Text(
          readout.value,
          maxLines: 1,
          style: _style(size, palette.onTimer),
        );
      },
    );
  }

  static TextStyle _style(double size, Color color) =>
      AppTypography.numeric(size: size, color: color, weight: FontWeight.w800);

  static double _sizeFor({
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
        ? _maxSize
        : probe * maxWidth / painter.width;
    return math.min(math.min(byWidth, maxHeight * _heightAllowance), _maxSize);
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
          color: context.palette.onTimer,
        ),
      ),
    );
  }
}

/// Last lap, best lap, session total — the three numbers worth having on the
/// screen but never worth looking away from the corner for.
class _Stats extends StatelessWidget {
  const _Stats({required this.state, required this.now, required this.stacked});

  final LapTimerState state;
  final DateTime now;

  /// Down the landscape side column rather than across the bottom.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DateTime? sessionStart = state.sessionStartedAt;

    final List<Widget> stats = <Widget>[
      _Stat(
        label: strings.stopwatchLastLap,
        value: state.lastLap?.shortLabel ?? '—',
      ),
      _Stat(
        label: strings.stopwatchBestLap,
        value: state.bestLap?.shortLabel ?? '—',
        // Purple, by the product spec — the session's best. Lifted off the
        // page purple so it still reads on the fill that celebrates it.
        tone: palette.timerBestInk,
      ),
      _Stat(
        label: strings.stopwatchSessionTotal,
        value: sessionStart == null
            ? '—'
            : LapTime.fromMilliseconds(
                now.difference(sessionStart).inMilliseconds,
              ).clockLabel,
      ),
    ];

    if (!stacked) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (final Widget stat in stats) Expanded(child: stat),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Widget stat in stats)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: stat,
          ),
      ],
    );
  }
}

/// Says the receiver has gone quiet, and only then.
///
/// Silent while fixes are arriving — which is nearly always, because the
/// pre-flight check would not have let the session start otherwise. A driver
/// glancing at this screen at 90 mph should never have to read a label that
/// says everything is fine.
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

/// Whether engine data is being logged, and nothing more.
///
/// A pill, not a gauge. The driver needs to know the adapter is answering;
/// a live RPM readout would compete with the delta for the one glance they
/// can spare.
class _ObdPill extends StatelessWidget {
  const _ObdPill({required this.state});

  final ObdLinkState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final (String label, Color tone, IconData icon) = switch (state) {
      ObdLinkState.live => (
        strings.stopwatchObdLive,
        palette.linkUp,
        Icons.speed_rounded,
      ),
      ObdLinkState.connecting => (
        strings.stopwatchObdConnecting,
        palette.linkPending,
        Icons.bluetooth_searching_rounded,
      ),
      // `off` never reaches here — the caller hides the pill entirely, since
      // a driver with no adapter should not be told about one.
      ObdLinkState.off || ObdLinkState.lost => (
        strings.stopwatchObdLost,
        palette.linkDown,
        Icons.bluetooth_disabled_rounded,
      ),
    };

    return RlChip.status(label: label, tone: tone, icon: icon);
  }
}

/// One supporting number: its name above it, small, and the value under it.
///
/// The label leads because these are read cold — a driver back in the pits
/// scanning for the best lap finds it by its name, not by its magnitude.
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.tone});

  final String label;
  final String value;

  /// Overrides the value's colour. Only the best lap sets it.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.labelSmall?.copyWith(
            color: palette.onTimer.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        // Scales down rather than ellipsing: a lap time with its last digit
        // cut off is worse than one set a point or two smaller, and a narrow
        // phone in portrait has three of these to fit across it.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: AppTypography.numeric(
              size: 26,
              color: tone ?? palette.onTimer,
            ),
          ),
        ),
      ],
    );
  }
}

/// The one way out, and sized to be found without looking for it.
///
/// A washed fill rather than [RlButton]: the screen's colour changes
/// underneath it, so no fixed brand fill reads against every tone. White at
/// low alpha over any of the four is the same button every time.
class _EndButton extends StatelessWidget {
  const _EndButton({required this.label, required this.onPressed});

  static const double _height = 60;

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Container(
        width: double.infinity,
        height: _height,
        decoration: BoxDecoration(
          color: palette.onTimer.withValues(alpha: 0.16),
          border: Border.all(color: palette.onTimer.withValues(alpha: 0.45)),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.stop_rounded, size: 22, color: palette.onTimer),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: context.typography.labelLarge?.copyWith(
                color: palette.onTimer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
