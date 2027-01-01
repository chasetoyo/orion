import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_haptics.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_sheet.dart';
import '../../devices/application/device_connection_controller.dart';
import '../../obd/presentation/obd_screen.dart';
import '../../settings/application/units_controller.dart';
import '../../settings/presentation/gps_source_settings_screen.dart';
import '../../shell/presentation/widgets/tab_header.dart';
import '../../shell/shell_tab.dart';
import '../../tracks/application/location_access_controller.dart';
import '../application/gps_preview.dart';
import '../application/nearest_track.dart';
import '../application/personal_best.dart';
import '../application/selected_track_controller.dart';
import '../application/session_readiness.dart';
import '../application/session_recorder.dart';
import '../application/session_type_controller.dart';
import 'preflight_screen.dart';
import 'widgets/ready_tile.dart';
import 'widgets/road_map.dart';
import 'widgets/session_type_toggle.dart';
import 'widgets/timer_track_hero.dart';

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

    // A missed position is remembered until the next resume, so a launch with
    // no signal would sit without a nearest track. The first live fix is proof
    // that asking again can work.
    ref.listen<bool>(
      gpsPreviewProvider.select((AsyncValue<PositionFix> fix) => fix.hasValue),
      (_, bool hasFix) {
        if (hasFix && ref.read(currentPositionProvider).valueOrNull == null) {
          ref.invalidate(currentPositionProvider);
        }
      },
    );

    // No Scaffold of its own: the shell's owns the drawer the header opens, and
    // a nested one would swallow the request.
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppDurations.standard,
            child: circuit ? const SizedBox.shrink() : const _FreeDriveMap(),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              Expanded(
                child: RlPageWidth(
                  // Not a scroll view: the title and chooser are fixtures and
                  // the page is built to fit. Only the body can scroll, and
                  // only when a very small screen leaves it no other choice.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.page,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TabHeader(
                          title: context.strings.timerTitle,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                        ),
                        _Chooser(overMap: !circuit),
                        // Only the body travels. The chooser holds still
                        // because it is the thing being operated, and the
                        // footer holds still because Start must not move under
                        // a gloved thumb.
                        // A swipe left or right moves to the neighbouring
                        // discipline, the same as pressing it on the chooser.
                        Expanded(
                          child: _DisciplineSwipe(
                            onSwipe: (int direction) {
                              final List<SessionType> types =
                                  SessionType.selectable;
                              final int current = types.indexOf(sessionType);
                              final int next = (current + direction).clamp(
                                0,
                                types.length - 1,
                              );
                              if (next == current) return;
                              AppHaptics.selection();
                              ref
                                  .read(sessionTypeProvider.notifier)
                                  .select(types[next]);
                            },
                            child: _DisciplineSwap(
                              index: circuit ? 0 : 1,
                              child: circuit
                                  ? const _CircuitBody(key: ValueKey<int>(0))
                                  // A free drive needs nothing chosen, so
                                  // there is only the map behind.
                                  : const SizedBox.expand(
                                      key: ValueKey<int>(1),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const _Footer(),
            ],
          ),
        ),
      ],
    );
  }
}

/// The discipline chooser, on a solid ground where there is a map to be read
/// over.
class _Chooser extends StatelessWidget {
  const _Chooser({required this.overMap});

  final bool overMap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: overMap ? context.palette.surface : null,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: const SessionTypeToggle(),
    );
  }
}

/// The roads around the driver, behind the whole free drive tab.
class _FreeDriveMap extends ConsumerWidget {
  const _FreeDriveMap();

  /// Where the driver sits: the middle of what the tab leaves uncovered.
  static const Alignment _focus = Alignment(0, -0.22);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The live fix once there is one. Before that, where the phone last was. A
    // GPS device that isn't linked sends none, so the phone stands in for it.
    final bool isUnlinked = ref.watch(
      sessionReadinessProvider.select(
        (SessionReadiness ready) =>
            ready.gps.blocker == ReadyBlocker.deviceUnreachable,
      ),
    );
    final GeoPoint? here =
        ref.watch(
          (isUnlinked
                  ? gpsPreviewOfProvider(GpsSourcePreference.phone)
                  : gpsPreviewProvider)
              .select(
                (AsyncValue<PositionFix> fix) => fix.valueOrNull?.position,
              ),
        ) ??
        ref.watch(currentPositionProvider).valueOrNull;

    final GeoPoint? lastKnown = ref
        .watch(lastKnownPositionProvider)
        .valueOrNull;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RoadMap(
          position: here ?? lastKnown,
          isLastKnown: here == null,
          focus: _focus,
          creditsInset: EdgeInsets.only(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: _Footer.heightOf(context),
          ),
        ),
        const Align(alignment: Alignment.topCenter, child: _TitleBackdrop()),
      ],
    );
  }
}

/// Clears the roads from behind the status bar and the title, and lets them
/// back in under the chooser.
class _TitleBackdrop extends StatelessWidget {
  const _TitleBackdrop();

  /// The title's row, which stays covered, and the chooser's, where it fades.
  static const double _title = 72;
  static const double _fade = 72;

  @override
  Widget build(BuildContext context) {
    final Color land = context.palette.mapLand;
    final double covered = MediaQuery.paddingOf(context).top + _title;
    final double height = covered + _fade;
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                land.withValues(alpha: 0.94),
                land.withValues(alpha: 0.86),
                land.withValues(alpha: 0),
              ],
              stops: <double>[0, covered / height, 1],
            ),
          ),
        ),
      ),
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

  static const double _gap = AppSpacing.md;

  /// What it takes from the foot of the screen, tab bar included.
  static double heightOf(BuildContext context) =>
      ReadyTile.heightOf(context) +
      _gap +
      RlButton.height +
      AppSpacing.lg +
      MediaQuery.paddingOf(context).bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionType sessionType = ref.watch(sessionTypeProvider);

    final bool overMap = !sessionType.timesLaps;
    final TimerTrack? track = ref.watch(timerTrackProvider).valueOrNull;
    if (!overMap && track == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.lg,
        ),
        child: RlPageWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _ReadyRow(overMap: overMap),
              const SizedBox(height: _gap),
              if (overMap)
                const _UntimedStart()
              else
                _CircuitStart(timerTrack: track!),
            ],
          ),
        ),
      ),
    );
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
      AsyncData<TimerTrack?>() => const SingleChildScrollView(
        child: _NoTrack(),
      ),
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

    // With a position there is always a closest track, so a missing one is
    // worth another look: the request prompts, opens settings or just reads
    // again, whichever can help.
    final bool canAsk = ref.watch(currentPositionProvider).valueOrNull == null;

    // Offset by a share of the screen rather than centred: the page scrolls and
    // sits under the mode chooser, so true centring has nothing to centre in.
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.14),
      child: RlEmptyState(
        icon: Icons.timer_outlined,
        title: strings.lapTimerEmptyTitle,
        message: canAsk
            ? strings.lapTimerEmptyNoLocationBody
            : strings.lapTimerEmptyBody,
        actionLabel: strings.tabTracks,
        onAction: () =>
            ref.read(shellTabProvider.notifier).select(ShellTab.tracks),
        secondaryActionLabel: canAsk ? strings.lapTimerEmptyLocate : null,
        onSecondaryAction: canAsk
            ? ref.read(locationAccessControllerProvider.notifier).request
            : null,
      ),
    );
  }
}

/// Everything a circuit session is set up from, in the order it is checked.
class _TrackReady extends ConsumerWidget {
  const _TrackReady({required this.timerTrack});

  final TimerTrack timerTrack;

  static const double _roomyHeight = 320;
  static const double _tightOutline = 130;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SelectedTrack track = timerTrack.track;
    final NearbyTrack? nearby = ref.watch(trackSwitchSuggestionProvider);

    // Warms the all-time reference lap while the driver is still looking at
    // this screen, so it's already cached by the time Start is pressed.
    // The first time, that saves the best session's whole telemetry; after
    // that it needs no signal.
    ref
      ..watch(personalBestReferenceProvider(track.config.id))
      ..watch(personalBestDrivenLapProvider(track.config.id));

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Room for the outline to take what the words leave. Short of that it
        // gets a fixed height and the page scrolls.
        final bool roomy =
            constraints.maxHeight >=
            MediaQuery.textScalerOf(context).scale(_roomyHeight);
        final Widget column = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: AppSpacing.md),
            if (nearby != null) ...<Widget>[
              TrackSwitchNudge(nearby: nearby),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (roomy)
              Expanded(
                child: TimerTrackHero(
                  timerTrack: timerTrack,
                  outlineHeight: null,
                ),
              )
            else
              TimerTrackHero(
                timerTrack: timerTrack,
                outlineHeight: _tightOutline,
              ),
            if (!track.canTimeLaps) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              _InlineExplainer(
                title: strings.lapTimerNoStartLineTitle,
                body: strings.lapTimerNoStartLineBody,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
          ],
        );
        return roomy ? column : SingleChildScrollView(child: column);
      },
    );
  }
}

/// Start, with only the hardware gates in front of it.
///
/// No distance check: there is no circuit to be far from. A free drive is
/// meant to begin wherever the driver happens to be, so the one question
/// [_CircuitStart] asks that this one does not is the one that would have no
/// answer.
class _UntimedStart extends ConsumerWidget {
  const _UntimedStart();

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final LapTimerSetup? setup = ref.read(untimedSetupProvider);
    if (setup == null) return;

    await Navigator.of(context).push(PreflightScreen.route(setup));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RlButton(
      label: context.strings.lapTimerStart,
      onPressed: () => _start(context, ref),
    );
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
class _ReadyRow extends ConsumerStatefulWidget {
  const _ReadyRow({required this.overMap});

  final bool overMap;

  @override
  ConsumerState<_ReadyRow> createState() => _ReadyRowState();
}

class _ReadyRowState extends ConsumerState<_ReadyRow> {
  static const Duration _carCheckEvery = Duration(seconds: 5);

  late final Timer _carCheck;
  bool _wasShown = false;

  @override
  void initState() {
    super.initState();
    _carCheck = Timer.periodic(_carCheckEvery, (_) => _checkCar());
  }

  @override
  void dispose() {
    _carCheck.cancel();
    super.dispose();
  }

  /// Asks the car again while it is silent, and once on coming back to the
  /// tab, since it may have been switched off. Never from out of sight.
  void _checkCar() {
    final AppLifecycleState? app = WidgetsBinding.instance.lifecycleState;
    final bool shown =
        (app == null || app == AppLifecycleState.resumed) &&
        ref.read(shellTabProvider) == ShellTab.lapTimer &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    final bool returned = shown && !_wasShown;
    _wasShown = shown;
    final ReadySlot vehicle = ref.read(sessionReadinessProvider).vehicle;
    final String? adapter = vehicle.hardwareId;
    if (!shown || adapter == null) return;
    if (returned || vehicle.state == ReadySlotState.acquiring) {
      unawaited(ref.read(bluetoothServiceProvider).checkCar(adapter));
    }
  }

  @override
  Widget build(BuildContext context) {
    // The adapter's launch sweep, kept alive for as long as the checklist is on
    // screen.
    ref.watch(deviceConnectionControllerProvider);

    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);

    return Row(
      children: <Widget>[
        for (final ReadySlot slot in readiness.slots) ...<Widget>[
          if (slot != readiness.slots.first)
            const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ReadyTile(
              slot: slot,
              overMap: widget.overMap,
              onTap: () => _openSlot(context, slot),
            ),
          ),
        ],
      ],
    );
  }
}

/// The one thing this screen exists to do, always in the same place.
class _CircuitStart extends ConsumerWidget {
  const _CircuitStart({required this.timerTrack});

  final TimerTrack timerTrack;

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
    );
    return go == true;
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    LapTimerSetup? setup = timerTrack.track.setup;
    if (setup == null) return;

    // Asked before anything else. Every other gate below is about hardware,
    // and there is no point settling a receiver for a session at a circuit
    // three hundred miles away.
    if (!await _confirmDistance(context, ref)) return;
    if (!context.mounted) return;

    // A suggestion becomes a choice the moment it is driven on. Until then it
    // is never written, so a phone that merely passes a circuit does not
    // rewrite what the driver picked last weekend.
    if (timerTrack.isSuggestion) {
      final StoredTrack track = timerTrack.track.track;
      final String? layout = await pickTimedLayout(
        context,
        track,
        fallback: timerTrack.track.config,
      );
      if (layout == null || !context.mounted) return;
      setup = SelectedTrack(
        track: track,
        config: track.configs.firstWhere(
          (StoredTrackConfig c) => c.id == layout,
        ),
      ).setup;
      if (setup == null) return;
      await ref.read(selectedTrackConfigIdProvider.notifier).select(layout);
      if (!context.mounted) return;
    }

    await Navigator.of(context).push(PreflightScreen.route(setup));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Grey rather than gone: a screen with no visible action reads as broken.
    // Hardware never greys it out. The getting-ready screen it opens waits for
    // GPS and the adapter, and is where a missing one is dealt with.
    return RlButton(
      label: context.strings.lapTimerStart,
      onPressed: timerTrack.track.canTimeLaps
          ? () => _start(context, ref)
          : null,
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
