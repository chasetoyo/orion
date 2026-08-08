import 'dart:async';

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
            child: Column(
              children: <Widget>[
                if (kDebugMode) _CrossingDebugPanel(state: state),
                Expanded(
                  flex: 2,
                  child: _ReadoutArea(
                    state: state,
                    now: now,
                    showDelta: _showDelta,
                    onTap: () => setState(() => _showDelta = !_showDelta),
                  ),
                ),
                Expanded(
                  child: _StatusArea(
                    state: state,
                    now: now,
                    onEnd: _confirmEnd,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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

/// The top two-thirds: one enormous number.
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
    final AppPalette palette = context.palette;

    final Widget content = switch (state.phase) {
      LapTimerPhase.idle || LapTimerPhase.finished => const SizedBox.shrink(),
      // No "waiting for GPS" here any more. The pre-flight check will not
      // release the start button until fixes are actually arriving, so a
      // session that has just opened is a session on a live receiver — and the
      // out-lap is what the driver is genuinely doing. If the source does drop,
      // the pill below says so, which is a fact about the hardware rather than
      // a screen that refuses to show the driver anything.
      LapTimerPhase.awaitingFix ||
      LapTimerPhase.armed => _Caption(text: strings.stopwatchOutLap),
      LapTimerPhase.running => Text(
        _readout(strings),
        style: AppTypography.numeric(
          size: 88,
          color: palette.onTimer,
        ).copyWith(fontWeight: FontWeight.w800),
      ),
    };

    return GestureDetector(
      onTap: state.phase == LapTimerPhase.running ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Center(child: content),
    );
  }

  String _readout(AppStrings strings) {
    final DateTime? lapStart = state.currentLapStartedAt;
    if (lapStart == null) return '—';

    if (showDelta) {
      final Duration? delta = state.liveDelta;
      if (delta == null) return '—';
      return LapTime.fromMilliseconds(
        delta.inMilliseconds,
      ).deltaLabel(const LapTime.zero());
    }

    final int elapsedMs = now.difference(lapStart).inMilliseconds;
    return LapTime.fromMilliseconds(elapsedMs < 0 ? 0 : elapsedMs).label;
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

/// The bottom third: lap number, last/best, session total, End.
class _StatusArea extends StatelessWidget {
  const _StatusArea({
    required this.state,
    required this.now,
    required this.onEnd,
  });

  final LapTimerState state;
  final DateTime now;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DateTime? sessionStart = state.sessionStartedAt;
    final String total = sessionStart == null
        ? '—'
        : LapTime.fromMilliseconds(
            now.difference(sessionStart).inMilliseconds,
          ).label;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          if (state.failure != null) ...<Widget>[
            RlNotice(message: state.failure!.describe(strings)),
            const SizedBox(height: AppSpacing.md),
          ],
          if (state.gpsLink != GpsLinkState.live ||
              state.obdLink != ObdLinkState.off) ...<Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  if (state.gpsLink != GpsLinkState.live)
                    _GpsPill(state: state.gpsLink),
                  if (state.obdLink != ObdLinkState.off)
                    _ObdPill(state: state.obdLink),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Readout(
                  label: strings.sessionSummaryLapNumber(
                    state.currentLapNumber,
                  ),
                  value: '',
                ),
                _Readout(
                  label: strings.stopwatchLastLap,
                  value: state.lastLap?.label ?? '—',
                ),
                _Readout(
                  label: strings.stopwatchBestLap,
                  value: state.bestLap?.label ?? '—',
                ),
                _Readout(label: strings.stopwatchSessionTotal, value: total),
              ],
            ),
          ),
          _EndButton(label: strings.stopwatchEnd, onPressed: onEnd),
        ],
      ),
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

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (value.isNotEmpty)
            Text(
              value,
              style: AppTypography.numeric(size: 20, color: palette.onTimer),
            ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.labelSmall?.copyWith(
              color: palette.onTimer.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// A hairline-outlined button rather than [RlButton]: the fill has to be the
/// screen's own colour, which changes underneath it, so a solid button
/// wouldn't read against every tone.
class _EndButton extends StatelessWidget {
  const _EndButton({required this.label, required this.onPressed});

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
        height: 54,
        decoration: BoxDecoration(
          border: Border.all(color: palette.onTimer.withValues(alpha: 0.5)),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: context.typography.labelLarge?.copyWith(
            color: palette.onTimer,
          ),
        ),
      ),
    );
  }
}
