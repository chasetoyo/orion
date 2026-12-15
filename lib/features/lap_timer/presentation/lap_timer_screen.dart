import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_haptics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/recorded_session.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_sheet.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../obd/presentation/obd_screen.dart';
import '../../settings/application/units_controller.dart';
import '../../settings/presentation/gps_source_settings_screen.dart';
import '../../shell/presentation/widgets/tab_header.dart';
import '../../shell/shell_tab.dart';
import '../application/nearest_track.dart';
import '../application/personal_best.dart';
import '../application/recording_upload_controller.dart';
import '../application/selected_track_controller.dart';
import '../application/session_readiness.dart';
import '../application/session_recorder.dart';
import '../application/session_type_controller.dart';
import 'stopwatch_screen.dart';
import 'widgets/phone_gps_sheet.dart';
import 'widgets/pre_start_sheet.dart';
import 'widgets/ready_tile.dart';
import 'widgets/session_type_toggle.dart';
import 'widgets/timer_track_card.dart';

/// Pick a track, check the hardware, drive.
///
/// Stateless, and it has to stay that way. Crash recovery and the first upload
/// attempt used to run from a post-frame callback here; they live in
/// `UploadScheduler` now, because the shell's `IndexedStack` builds this screen
/// eagerly, so a callback here fired once per launch rather than once per
/// visit. Anything with a lifetime belongs in a provider, not in this element.
class LapTimerScreen extends ConsumerWidget {
  const LapTimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionType sessionType = ref.watch(sessionTypeProvider);
    final bool circuit = sessionType.timesLaps;

    // No Scaffold of its own: the shell's owns the drawer the header opens, and
    // a nested one would swallow the request.
    return Column(
      children: <Widget>[
        Expanded(
          child: RlPageWidth(
            // One scroll view for the whole page, the chooser included. It
            // used to be pinned above its own `Expanded`, which made it a
            // fixture the content slid under; it is a control on the page
            // like everything else, and it scrolls away like everything else.
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                0,
                AppSpacing.page,
                AppSpacing.lg,
              ),
              children: <Widget>[
                TabHeader(
                  title: context.strings.timerTitle,
                  padding: const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.md,
                  ),
                ),
                const SessionTypeToggle(),
                const SizedBox(height: AppSpacing.xl),
                // Only the body travels. The chooser holds still because it
                // is the thing being operated, and the footer holds still
                // because Start must not move under a gloved thumb.
                // A swipe left or right moves to the neighbouring discipline,
                // the same as pressing it on the chooser.
                _DisciplineSwipe(
                  onSwipe: (int direction) {
                    final List<SessionType> types = SessionType.selectable;
                    final int current = types.indexOf(sessionType);
                    final int next = (current + direction).clamp(
                      0,
                      types.length - 1,
                    );
                    if (next == current) return;
                    AppHaptics.selection();
                    ref.read(sessionTypeProvider.notifier).select(types[next]);
                  },
                  child: _DisciplineSwap(
                    index: circuit ? 0 : 1,
                    child: circuit
                        ? const _CircuitBody(key: ValueKey<int>(0))
                        : const _UntimedBody(key: ValueKey<int>(1)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const _Footer(),
      ],
    );
  }
}

/// Slides one discipline's body out while the next one comes in behind it.
///
/// Direction follows the chooser: pick the segment on the right and the new
/// body arrives from the right, so the gesture and the motion agree. An
/// [AnimatedSwitcher] gets this for free — the outgoing child runs the same
/// transition in reverse, which sends it off the opposite edge.
class _DisciplineSwap extends StatefulWidget {
  const _DisciplineSwap({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_DisciplineSwap> createState() => _DisciplineSwapState();
}

class _DisciplineSwapState extends State<_DisciplineSwap> {
  /// +1 when the driver moved right along the chooser, -1 when they moved
  /// left. Held across the build that follows the change, because the switcher
  /// needs it for the whole transition and not just the frame that started it.
  double _direction = 1;

  @override
  void didUpdateWidget(_DisciplineSwap old) {
    super.didUpdateWidget(old);
    if (widget.index != old.index) {
      _direction = widget.index > old.index ? 1 : -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;

    return AnimatedSwitcher(
      duration: AppDurations.standard,
      switchInCurve: AppCurves.enter,
      switchOutCurve: AppCurves.exit,
      // Top-aligned: the two bodies are different heights, and centring them
      // would drag the shorter one up the page as the taller one leaves.
      layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
        alignment: Alignment.topCenter,
        children: <Widget>[...previous, ?current],
      ),
      transitionBuilder: (Widget child, Animation<double> animation) {
        final bool incoming = child.key == ValueKey<int>(widget.index);
        return SlideTransition(
          position: Tween<Offset>(
            begin: Offset(incoming ? _direction : -_direction, 0),
            end: Offset.zero,
          ).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Start, and whatever has to be said above it, for whichever discipline is in
/// force.
///
/// Pinned below the scroll view rather than sitting in it: this is the one
/// thing the screen exists to do, and it does not move when the page does.
/// Nothing at all while the circuit timer has no track — there is no session to
/// begin, and a dead button under an empty state is furniture.
class _Footer extends ConsumerWidget {
  const _Footer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionType sessionType = ref.watch(sessionTypeProvider);
    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);

    if (!sessionType.timesLaps) {
      return _UntimedStartFooter(
        sessionType: sessionType,
        readiness: readiness,
      );
    }

    final TimerTrack? track = ref.watch(timerTrackProvider).valueOrNull;
    if (track == null) return const SizedBox.shrink();
    return _StartFooter(timerTrack: track, readiness: readiness);
  }
}

/// The lap timer proper: a track, a start line, and laps to count.
class _CircuitBody extends ConsumerWidget {
  const _CircuitBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<TimerTrack?> timerTrack = ref.watch(timerTrackProvider);

    return switch (timerTrack) {
      AsyncData<TimerTrack?>(value: final TimerTrack track?) => _TrackReady(
        timerTrack: track,
      ),
      AsyncData<TimerTrack?>() => const _NoTrack(),
      _ => const _Settling(),
    };
  }
}

/// The wait for a first fix, or for the catalogue.
///
/// Deliberately not the empty state: the answer is on its way, and telling a
/// driver they have no track only to replace it a second later is worse than
/// saying nothing.
class _Settling extends StatelessWidget {
  const _Settling();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
      child: Center(child: RlActivityDots()),
    );
  }
}

/// Nothing picked, and nothing anywhere to pick for them.
///
/// Only reachable with an empty catalogue or a phone that will not say where it
/// is — anything else gets the closest track stood up instead. Two ways out,
/// because there are genuinely two situations: a driver at a circuit Orion
/// knows, who needs the catalog, and a driver at one it does not, who needs a
/// pen.
class _NoTrack extends ConsumerWidget {
  const _NoTrack();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    // Padded rather than centred in the viewport: it shares the page with the
    // chooser above it now, and an empty state that centres itself under a
    // control leaves a gap that reads as a missing section.
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: RlEmptyState(
        icon: Icons.timer_outlined,
        title: strings.lapTimerEmptyTitle,
        message: strings.lapTimerEmptyBody,
        actionLabel: strings.tabTracks,
        onAction: () =>
            ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
        secondaryActionLabel: strings.trackEditorAction,
        onSecondaryAction: () => createTrackForTimer(context, ref),
      ),
    );
  }
}

/// Everything a circuit session is set up from, in the order it is checked.
class _TrackReady extends ConsumerWidget {
  const _TrackReady({required this.timerTrack});

  final TimerTrack timerTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SelectedTrack track = timerTrack.track;
    final NearbyTrack? nearby = ref.watch(trackSwitchSuggestionProvider);
    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);
    final List<RecordedSession> pending =
        ref.watch(recordingsProvider).valueOrNull ?? const <RecordedSession>[];

    // Warms the all-time reference lap while the driver is still looking at
    // this screen, so it's already cached by the time Start is pressed. Only
    // one lap's samples are fetched, not a session's worth — see
    // `personalBestReferenceProvider`.
    ref.watch(personalBestReferenceProvider(track.config.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RlSectionHeader(
          label: strings.timerTrackSection,
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        TimerTrackCard(timerTrack: timerTrack),
        if (nearby != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          TrackSwitchNudge(nearby: nearby),
        ] else if (ref.watch(notAtAnyKnownTrackProvider)) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          const TrackCreateNudge(),
        ],
        const SizedBox(height: AppSpacing.lg),
        RlSectionHeader(label: strings.timerReadySection),
        _ReadyRow(readiness: readiness),
        if (!track.canTimeLaps) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          _InlineExplainer(
            title: strings.lapTimerNoStartLineTitle,
            body: strings.lapTimerNoStartLineBody,
          ),
        ],
        if (pending.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          RlSectionHeader(label: strings.lapTimerPendingSection),
          for (final RecordedSession recording in pending)
            _PendingRow(recording: recording),
        ],
      ],
    );
  }
}

/// A session with no laps in it: free drive, hill climb or drag.
///
/// The same page furniture as [_TrackReady] minus everything that only a
/// circuit has — no track card, no nearby-track nudge, no start-line warning,
/// and no way to reach a state where the button is dead because a layout has
/// no line. What is left is what these disciplines actually depend on: a
/// receiver that is answering, and somewhere to put the drive afterwards.
class _UntimedBody extends ConsumerWidget {
  const _UntimedBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);
    final List<RecordedSession> pending =
        ref.watch(recordingsProvider).valueOrNull ?? const <RecordedSession>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // One line, not a paragraph. The driver picked this a second ago and
        // knows what it is; all this has to do is confirm there is no track
        // and no lap list coming.
        Text(
          strings.timerUntimedBody,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        RlSectionHeader(label: strings.timerReadySection),
        _ReadyRow(readiness: readiness),
        if (pending.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          RlSectionHeader(label: strings.lapTimerPendingSection),
          for (final RecordedSession recording in pending)
            _PendingRow(recording: recording),
        ],
      ],
    );
  }
}

/// Start, with only the hardware gates in front of it.
///
/// No distance check: there is no circuit to be far from. A free drive is
/// meant to begin wherever the driver happens to be, so the one question
/// [_StartFooter] asks that this one does not is the one that would have no
/// answer.
class _UntimedStartFooter extends ConsumerWidget {
  const _UntimedStartFooter({
    required this.sessionType,
    required this.readiness,
  });

  final SessionType sessionType;
  final SessionReadiness readiness;

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    if (!await _clearHardwareGates(context, ref, readiness)) return;
    if (!context.mounted) return;

    final LapTimerSetup? setup = ref.read(untimedSetupProvider);
    if (setup == null) return;

    await Navigator.of(context).push(StopwatchScreen.route(setup));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _StartBar(
      showWaitingNote:
          !readiness.canStart &&
          !readiness.canFallBackToPhone &&
          readiness.isSettling,
      onPressed: readiness.canStart || readiness.canFallBackToPhone
          ? () => _start(context, ref)
          : null,
    );
  }
}

/// The hardware half of the pre-flight, shared by both start footers.
///
/// Returns false the moment the driver backs out of anything — dismissing a
/// warning is the clearest way they can say "wait", and that reading must not
/// depend on which discipline they picked.
Future<bool> _clearHardwareGates(
  BuildContext context,
  WidgetRef ref,
  SessionReadiness readiness,
) async {
  // The button is live and GPS is not covered, which leaves exactly one
  // reading: a paired logger that is not answering, and a driver who tapped
  // Start anyway. The sheet takes the decision and then holds them until the
  // handset actually has a fix, so nothing below this line has to care which
  // receiver got them here.
  if (!readiness.canStart) {
    final bool onPhone = await showPhoneGpsSheet(context: context);
    if (!onPhone || !context.mounted) return false;
  }

  // Re-read rather than trusting the value the footer was built with: the
  // sheet above changed the GPS source and waited out a fix, which is long
  // enough for the adapter to have come or gone as well.
  final SessionReadiness current = ref.read(sessionReadinessProvider);

  // Only ever about hardware the driver owns and we cannot reach. A slot with
  // nothing paired is not a disappointment, and GPS never gets here at all —
  // it is settled by the gate above.
  if (current.warnings.isEmpty) return true;

  final PreStartChoice? choice = await showPreStartSheet(
    context: context,
    readiness: current,
  );
  if (!context.mounted) return false;

  switch (choice) {
    // Dismissal is not consent.
    case null:
      return false;
    case PreStartChoice.fix:
      await _openSlot(context, current.warnings.first);
      return false;
    case PreStartChoice.start:
      return context.mounted;
  }
}

/// Where a pre-flight slot leads.
///
/// Straight to the settings screen for that input, and no further. A tile that
/// says "GPS" opens GPS; a tile that says "Vehicle" opens OBD-II. Each of those
/// screens owns the source, its live readings *and* the device behind it, so
/// there is no longer a case where a tap has to guess whether the driver meant
/// to change a setting, read a figure or go and prod some hardware — all three
/// are one screen down, together.
Future<void> _openSlot(BuildContext context, ReadySlot slot) async {
  await Navigator.of(context).push(switch (slot.kind) {
    ReadySlotKind.gps => GpsSourceSettingsScreen.route(),
    ReadySlotKind.vehicle => ObdScreen.route(),
  });
}

/// The two things a session records from, side by side.
class _ReadyRow extends ConsumerWidget {
  const _ReadyRow({required this.readiness});

  final SessionReadiness readiness;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The reconnect sweep, kept alive for as long as the checklist is on
    // screen. Without it a pre-flight check reports "not answering" about a
    // RaceBox nobody has tried to reach, which is a checklist that fails
    // itself.
    ref.watch(deviceConnectionControllerProvider);

    return RlGroup(
      children: <Widget>[
        ReadyTile(
          slot: readiness.gps,
          onTap: () => _openSlot(context, readiness.gps),
        ),
        ReadyTile(
          slot: readiness.vehicle,
          onTap: () => _openSlot(context, readiness.vehicle),
        ),
      ],
    );
  }
}

/// The one thing this screen exists to do, always in the same place.
class _StartFooter extends ConsumerWidget {
  const _StartFooter({required this.timerTrack, required this.readiness});

  final TimerTrack timerTrack;
  final SessionReadiness readiness;

  /// The track is somewhere else entirely — say how far, and let them decide.
  ///
  /// The timer stands the closest catalogue track up by default, and "closest"
  /// is not "close": from home that is whichever circuit happens to be least
  /// far away. Timing against it produces a session on a start line the car
  /// never crossed. Still a sheet rather than a dead button, because the driver
  /// is the one who knows whether they are about to set off, and a distance we
  /// cannot measure is never an objection.
  Future<bool> _confirmDistance(BuildContext context, WidgetRef ref) async {
    final Distance? away = ref.read(timerTrackDistanceProvider);
    if (away == null || away.metres <= kTrackProximityRadius.metres) {
      return true;
    }

    final AppStrings strings = context.strings;
    final bool? go = await RlSheet.confirm(
      context: context,
      title: strings.timerFarTitle,
      message: strings.timerFarBody(
        timerTrack.track.track.name,
        away.awayLabel(ref.read(unitsProvider), strings),
      ),
      confirmLabel: strings.timerFarStart,
      cancelLabel: strings.actionCancel,
      icon: Icons.place_outlined,
    );
    return go == true;
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final LapTimerSetup? setup = timerTrack.track.setup;
    if (setup == null) return;

    // Asked before anything else. Every other gate below is about hardware,
    // and there is no point settling a receiver for a session at a circuit
    // three hundred miles away.
    if (!await _confirmDistance(context, ref)) return;
    if (!context.mounted) return;

    if (!await _clearHardwareGates(context, ref, readiness)) return;
    if (!context.mounted) return;

    // A suggestion becomes a choice the moment it is driven on. Until then it
    // is never written, so a phone that merely passes a circuit does not
    // rewrite what the driver picked last weekend.
    if (timerTrack.isSuggestion) {
      await ref
          .read(selectedTrackConfigIdProvider.notifier)
          .select(timerTrack.track.config.id);
      if (!context.mounted) return;
    }

    await Navigator.of(context).push(StopwatchScreen.route(setup));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // **The pre-flight gate.** Grey rather than gone: a screen with no visible
    // action reads as broken, and a dead button with the reason printed above
    // it reads as blocked.
    //
    // The gate is why the stopwatch no longer opens on "Waiting for GPS…". A
    // driver who has committed to a session can do nothing about a receiver
    // with no fix; a driver still looking at this screen can move the car,
    // wake the logger, or fall back to the handset.
    //
    // **Falling back is one of the ways through the gate, not a way around
    // it.** A paired logger that will not answer used to grey the button out
    // and leave the driver there — the phone in their hand has a receiver, and
    // the only thing missing was somewhere to say so. Tapping Start with a
    // quiet logger opens that conversation; it still does not open a stopwatch
    // without a fix.
    final bool canTime = timerTrack.track.canTimeLaps;
    final bool canStart = canTime && readiness.canStart;
    final bool canAsk = canTime && readiness.canFallBackToPhone;

    return _StartBar(
      showWaitingNote: !canStart && !canAsk && readiness.isSettling,
      onPressed: canStart || canAsk ? () => _start(context, ref) : null,
    );
  }
}

/// The one action, pinned below whichever body is on screen.
///
/// Shared so both disciplines' footers put Start in the same place at the same
/// size — the button a driver reaches for in a helmet should not move because
/// they picked a different thing to drive.
class _StartBar extends StatelessWidget {
  const _StartBar({required this.showWaitingNote, required this.onPressed});

  /// Only ever true while the button is genuinely dead. Printed above a live
  /// one it would read as an instruction to wait, when the whole point is that
  /// the driver no longer has to.
  final bool showWaitingNote;

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Container(
      color: palette.canvas,
      child: SafeArea(
        top: false,
        child: Padding(
          // A touch more room above the tab bar than the page's own margin.
          padding: EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.lg,
          ),
          child: RlPageWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showWaitingNote) ...<Widget>[
                  Text(
                    strings.timerStartWaitingFix,
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                RlButton(label: strings.lapTimerStart, onPressed: onPressed),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineExplainer extends StatelessWidget {
  const _InlineExplainer({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: context.typography.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          body,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _PendingRow extends ConsumerWidget {
  const _PendingRow({required this.recording});

  final RecordedSession recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      DateFormatting.mediumDate(
                        recording.startedAt,
                        strings.localeName,
                      ),
                      style: context.typography.bodyLarge,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      // Same reasoning as the sessions list: a hill climb's
                      // lap count is always zero, and printing it makes a
                      // healthy recording look like an empty one.
                      recording.sessionType.timesLaps
                          ? strings.lapTimerPendingSubtitle(
                              recording.lapCount,
                              recording.sampleCount,
                            )
                          : strings.lapTimerPendingSubtitleUntimed(
                              recording.sampleCount,
                            ),
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              if (recording.uploadState == RecordingUploadState.uploading)
                Text(
                  strings.lapTimerUploading,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
            ],
          ),
          if (recording.uploadState == RecordingUploadState.failed) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            RlNotice(
              message: strings.lapTimerUploadFailed(
                recording.failureMessage ?? strings.errorUnknown,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: RlButton(
                    label: strings.lapTimerRetry,
                    variant: RlButtonVariant.secondary,
                    size: RlButtonSize.compact,
                    onPressed: () => ref
                        .read(recordingUploadControllerProvider.notifier)
                        .retry(recording.id, strings: strings),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: RlButton(
                    label: strings.lapTimerDiscardConfirm,
                    variant: RlButtonVariant.danger,
                    size: RlButtonSize.compact,
                    onPressed: () => _confirmDiscard(context, ref),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.lapTimerDiscardTitle,
      message: strings.lapTimerDiscardBody,
      confirmLabel: strings.lapTimerDiscardConfirm,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true) return;
    await ref
        .read(recordingUploadControllerProvider.notifier)
        .discard(recording.id);
  }
}

/// Reports a horizontal swipe as -1 (left-to-right, the previous discipline) or
/// +1 (right-to-left, the next).
///
/// A raw [Listener], not a [GestureDetector]: the body holds a scroll view and
/// its own gestures, and a detector inside that arena never wins a horizontal
/// drag. A listener sees the pointer without entering the arena at all.
class _DisciplineSwipe extends StatefulWidget {
  const _DisciplineSwipe({required this.onSwipe, required this.child});

  final ValueChanged<int> onSwipe;
  final Widget child;

  @override
  State<_DisciplineSwipe> createState() => _DisciplineSwipeState();
}

class _DisciplineSwipeState extends State<_DisciplineSwipe> {
  Offset? _start;

  /// Long enough to be deliberate, and clearly more horizontal than vertical
  /// so a scroll that drifts sideways is not taken for a switch.
  static const double _minDistance = 60;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (PointerDownEvent event) => _start = event.position,
      onPointerUp: (PointerUpEvent event) {
        final Offset? start = _start;
        _start = null;
        if (start == null) return;
        final Offset delta = event.position - start;
        if (delta.dx.abs() < _minDistance) return;
        if (delta.dx.abs() < delta.dy.abs() * 1.5) return;
        // Dragged left reveals the next discipline, right the previous one.
        widget.onSwipe(delta.dx < 0 ? 1 : -1);
      },
      child: widget.child,
    );
  }
}
